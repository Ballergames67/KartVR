// KartVR im Browser: liefert die Spieldateien aus, verwaltet Lobbys und vermittelt die direkten Verbindungen
// zwischen den Browsern (WebRTC). Schaffen zwei Browser keine direkte Verbindung, leitet er ihre Pakete weiter.
//
//   PORT          Port, sonst 8080
//   SPIEL         Ordner mit dem gebauten Spiel, sonst ../build/web
//   ICE_SERVERS   JSON-Liste für RTCPeerConnection, etwa mit eigenem TURN-Server

import http from "node:http";
import { randomBytes, randomInt } from "node:crypto";
import { createReadStream } from "node:fs";
import { stat } from "node:fs/promises";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { WebSocketServer } from "ws";

const MAX_MEMBERS = 15; // 12 Fahrer und ein paar, denen der Host noch absagen kann
const KEEP = 20_000; // So lange bleibt der Platz bei einem Verbindungsabbruch frei.
const MAX_LOBBIES = 2000;
const DEFAULT_ICE = [{ urls: ["stun:stun.l.google.com:19302", "stun:stun.cloudflare.com:3478"] }];

const TYPES = {
	".html": "text/html; charset=utf-8", ".js": "text/javascript; charset=utf-8", ".css": "text/css; charset=utf-8", ".json": "application/json",
	".wasm": "application/wasm", ".png": "image/png", ".webp": "image/webp", ".svg": "image/svg+xml", ".ico": "image/x-icon",
	".pck": "application/octet-stream", ".res": "application/octet-stream",
};

// --- Dateien ---

function fileHandler(root) {
	root = path.resolve(root);
	return async (req, res) => {
		const headers = {
			// Ohne diese beiden erlaubt der Browser keine Threads.
			"Cross-Origin-Opener-Policy": "same-origin", "Cross-Origin-Embedder-Policy": "require-corp",
			"Cross-Origin-Resource-Policy": "same-origin", "X-Content-Type-Options": "nosniff",
			"Permissions-Policy": "microphone=(self), xr-spatial-tracking=(self), fullscreen=(self)",
		};
		const fail = (code) => { res.writeHead(code, headers); res.end(http.STATUS_CODES[code]); };
		if (req.method !== "GET" && req.method !== "HEAD") return fail(405);
		let name;
		let query;
		try {
			const url = new URL(req.url, "http://x");
			name = decodeURIComponent(url.pathname);
			query = url.search;
		} catch {
			return fail(400);
		}
		if (name === "/gesund") { res.writeHead(200, headers); return res.end("ok"); }
		if (name.endsWith("/")) name += "index.html";
		const file = path.resolve(root, "." + name);
		if (!file.startsWith(root + path.sep) || name.includes("\0")) return fail(404);
		let info;
		try { info = await stat(file); } catch { return fail(404); }
		if (!info.isFile()) return fail(404);
		// Neben jeder großen Datei liegt eine gepackte Fassung, siehe bauen.sh.
		let from = file;
		const accepts = String(req.headers["accept-encoding"] || "");
		for (const [coding, end] of [["br", ".br"], ["gzip", ".gz"]]) {
			if (!accepts.includes(coding)) continue;
			try {
				const packed = await stat(file + end);
				if (packed.isFile()) { from = file + end; headers["Content-Encoding"] = coding; headers["X-Volle-Groesse"] = info.size; info = packed; break; }
			} catch { /* gibt es nicht */ }
		}
		const tag = `"${info.size.toString(36)}-${Math.round(info.mtimeMs).toString(36)}"`;
		headers.ETag = tag;
		headers.Vary = "Accept-Encoding";
		// Dateien mit ?v=... ändern sich nie, der Rest wird jedes Mal nachgefragt.
		headers["Cache-Control"] = query.startsWith("?v=") ? "public, max-age=31536000, immutable" : "no-cache";
		if (req.headers["if-none-match"] === tag) { res.writeHead(304, headers); return res.end(); }
		headers["Content-Type"] = TYPES[path.extname(file)] || "application/octet-stream";
		headers["Content-Length"] = info.size;
		res.writeHead(200, headers);
		if (req.method === "HEAD") return res.end();
		createReadStream(from).on("error", () => res.destroy()).pipe(res);
	};
}

// --- Lobbys ---

class Lobby {
	constructor(code, version) {
		this.code = code;
		this.version = version;
		this.members = new Map(); // ID -> Member, der Host hat die 1
		this.open = true; // false, solange ein Rennen läuft
		this.hidden = false;
		this.count = 1;
	}
	tell(message, except = 0) {
		for (const member of this.members.values()) if (member.id !== except) member.send(message);
	}
}

class Member {
	constructor(lobby, id, socket) {
		this.lobby = lobby;
		this.id = id;
		this.socket = socket;
		this.key = randomBytes(16).toString("hex");
		this.timer = null;
		this.missed = [];
	}
	/** Text und Pakete warten kurz, wenn die Leitung gerade weg ist. */
	send(message) {
		const data = Buffer.isBuffer(message) ? message : JSON.stringify(message);
		if (this.socket?.readyState === 1) this.socket.send(data);
		else if (this.missed.length < 2000) this.missed.push(data);
	}
}

export function createServer({ root, ice = DEFAULT_ICE, keep = KEEP } = {}) {
	const lobbies = new Map();
	const watchers = new Set();
	const server = http.createServer(fileHandler(root));
	const wss = new WebSocketServer({ server, path: "/ws", maxPayload: 256 * 1024 });

	const newCode = () => {
		for (;;) {
			const code = String(randomInt(10000, 100000));
			if (!lobbies.has(code)) return code;
		}
	};
	const listed = (version) => [...lobbies.values()].filter((l) => !l.hidden && l.version === version)
		.map((l) => ({ code: l.code, count: l.count, open: l.open })).slice(0, 20);
	const show = (socket) => socket.send(JSON.stringify({ t: "lobbies", list: listed(socket.watching) }));

	function drop(member) {
		const { lobby, id } = member;
		clearTimeout(member.timer);
		if (lobby.members.get(id) !== member) return;
		lobby.members.delete(id);
		if (id === 1) {
			lobby.tell({ t: "closed" });
			for (const other of lobby.members.values()) { clearTimeout(other.timer); if (other.socket) other.socket.member = null; }
			lobbies.delete(lobby.code);
		} else {
			lobby.tell({ t: "left", id });
		}
	}

	function enter(socket, lobby, id) {
		if (socket.member) drop(socket.member);
		const peers = [...lobby.members.keys()];
		const member = new Member(lobby, id, socket);
		lobby.members.set(id, member);
		socket.member = member;
		member.send({ t: "joined", code: lobby.code, id, key: member.key, peers, ice });
		lobby.tell({ t: "peer", id }, id);
	}

	const actions = {
		host(socket, m) {
			if (lobbies.size >= MAX_LOBBIES) return socket.send(JSON.stringify({ t: "error", why: "Der Server ist voll" }));
			const lobby = new Lobby(newCode(), Number(m.version) || 0);
			lobby.hidden = m.hidden === true;
			lobbies.set(lobby.code, lobby);
			enter(socket, lobby, 1);
		},
		join(socket, m) {
			const lobby = lobbies.get(String(m.code));
			let why = "";
			if (!lobby) why = "Diese Lobby gibt es nicht";
			else if (lobby.version !== Number(m.version)) why = "Ihr habt verschiedene Spielversionen";
			else if (lobby.members.size >= MAX_MEMBERS) why = "Die Lobby ist voll";
			if (why) return socket.send(JSON.stringify({ t: "error", why }));
			let id;
			do id = randomInt(2, 2 ** 31 - 1); while (lobby.members.has(id));
			enter(socket, lobby, id);
		},
		// Nach einem kurzen Abbruch auf denselben Platz zurück
		resume(socket, m) {
			const member = lobbies.get(String(m.code))?.members.get(Number(m.id));
			if (!member || member.key !== m.key) return socket.send(JSON.stringify({ t: "closed" }));
			clearTimeout(member.timer);
			if (member.socket && member.socket !== socket) { member.socket.member = null; member.socket.close(); }
			member.socket = socket;
			socket.member = member;
			member.send({ t: "resumed", peers: [...member.lobby.members.keys()].filter((id) => id !== member.id) });
			for (const data of member.missed.splice(0)) socket.send(data);
		},
		leave(socket) {
			if (socket.member) drop(socket.member);
			socket.member = null;
		},
		signal(socket, m) {
			const from = socket.member;
			from?.lobby.members.get(Number(m.to))?.send({ t: "signal", from: from.id, data: m.data });
		},
		// Der Host sagt, wie voll es ist und ob man noch dazukommen kann.
		info(socket, m) {
			if (socket.member?.id !== 1) return;
			const lobby = socket.member.lobby;
			lobby.count = Math.max(1, Math.min(12, Number(m.count) || 1));
			lobby.open = m.open !== false;
		},
		watch(socket, m) {
			socket.watching = Number(m.version) || 0;
			if (m.on) { watchers.add(socket); show(socket); } else watchers.delete(socket);
		},
		ping(socket, m) { socket.send(JSON.stringify({ t: "pong", at: m.at })); },
	};

	wss.on("connection", (socket) => {
		socket.alive = true;
		socket.member = null;
		socket.budget = 0;
		socket.on("pong", () => { socket.alive = true; });
		socket.on("error", () => {});
		socket.on("message", (data, binary) => {
			socket.alive = true;
			// Großzügige Grenze gegen Flut: Ein volles Rennen mit Sprache ganz über den Server braucht rund 700 kB/s.
			socket.budget += data.length + 60;
			if (socket.budget > 16_000_000) return socket.terminate();
			if (binary) {
				// [Empfänger u32][Inhalt] -> [Absender u32][Inhalt]
				const from = socket.member;
				if (!from || data.length < 5) return;
				const to = from.lobby.members.get(data.readUInt32LE(0));
				if (!to || to === from) return;
				// Staut es sich beim Empfänger, sind alte Lagen und Sprache wertlos.
				if (data[4] !== 0 && to.socket && to.socket.bufferedAmount > 256 * 1024) return;
				if (data[4] !== 0 && to.socket?.readyState !== 1) return;
				data.writeUInt32LE(from.id, 0);
				return to.send(data);
			}
			let m;
			try { m = JSON.parse(data.toString()); } catch { return; }
			if (m && typeof m.t === "string" && Object.hasOwn(actions, m.t)) actions[m.t](socket, m);
		});
		socket.on("close", () => {
			watchers.delete(socket);
			const member = socket.member;
			if (!member || member.socket !== socket) return;
			member.socket = null;
			member.timer = setTimeout(() => drop(member), keep);
		});
	});

	const timers = [
		setInterval(() => { for (const socket of watchers) if (socket.readyState === 1) show(socket); }, 2000),
		setInterval(() => { for (const socket of wss.clients) socket.budget = 0; }, 5000),
		setInterval(() => {
			for (const socket of wss.clients) {
				if (!socket.alive) { socket.terminate(); continue; }
				socket.alive = false;
				socket.ping();
			}
		}, 15_000),
	];
	server.on("close", () => timers.forEach(clearInterval));
	server.lobbies = lobbies;
	server.wss = wss;
	return server;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
	const here = path.dirname(fileURLToPath(import.meta.url));
	const root = process.env.SPIEL || path.join(here, "../build/web");
	const port = Number(process.env.PORT) || 8080;
	const ice = process.env.ICE_SERVERS ? JSON.parse(process.env.ICE_SERVERS) : undefined;
	createServer({ root, ice }).listen(port, () => console.log(`KartVR läuft auf http://localhost:${port}`));
}
