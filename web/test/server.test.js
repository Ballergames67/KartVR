// Prüft Dateien, Lobbys und das Weiterleiten der Pakete: npm test
import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import { after, before, test } from "node:test";
import WebSocket from "ws";
import { createServer } from "../server.js";

const root = fs.mkdtempSync(path.join(os.tmpdir(), "kartvr-"));
let server;
let port;

before(async () => {
	fs.writeFileSync(path.join(root, "index.html"), "hallo");
	fs.writeFileSync(path.join(root, "index.wasm"), "lang".repeat(100));
	fs.writeFileSync(path.join(root, "index.wasm.br"), "kurz");
	server = createServer({ root, keep: 300 });
	await new Promise((done) => server.listen(0, done));
	port = server.address().port;
});
after(() => { for (const socket of server.wss.clients) socket.terminate(); server.close(); fs.rmSync(root, { recursive: true }); });

/** Verbindung, bei der man auf die nächste Nachricht einer Art warten kann */
async function client() {
	const socket = new WebSocket(`ws://localhost:${port}/ws`);
	const queue = [];
	const waiting = [];
	socket.on("message", (data, binary) => {
		const m = binary ? { t: "paket", data } : JSON.parse(data);
		const at = waiting.findIndex((one) => one.t === m.t);
		if (at >= 0) waiting.splice(at, 1)[0].done(m); else queue.push(m);
	});
	await new Promise((done, fail) => { socket.on("open", done); socket.on("error", fail); });
	return {
		socket, queue,
		send: (m) => socket.send(JSON.stringify(m)),
		packet(to, ...bytes) { const data = Buffer.alloc(4 + bytes.length); data.writeUInt32LE(to); Buffer.from(bytes).copy(data, 4); socket.send(data); },
		next(t) {
			const at = queue.findIndex((m) => m.t === t);
			if (at >= 0) return Promise.resolve(queue.splice(at, 1)[0]);
			return new Promise((done, fail) => {
				const late = setTimeout(() => fail(new Error(`keine Nachricht „${t}“`)), 2000);
				waiting.push({ t, done: (m) => { clearTimeout(late); done(m); } });
			});
		},
	};
}

async function lobby(guests = 1) {
	const host = await client();
	host.send({ t: "host", version: 9 });
	const { code } = await host.next("joined");
	const others = [];
	for (let i = 0; i < guests; i++) {
		const guest = await client();
		guest.send({ t: "join", code, version: 9 });
		guest.in = await guest.next("joined");
		others.push(guest);
	}
	return { host, code, others };
}

test("Dateien kommen mit den Kopfzeilen für Threads, gepackt nur auf Wunsch", async () => {
	const page = await fetch(`http://localhost:${port}/`);
	assert.equal(await page.text(), "hallo");
	assert.equal(page.headers.get("cross-origin-opener-policy"), "same-origin");
	assert.equal(page.headers.get("cross-origin-embedder-policy"), "require-corp");
	const plain = await fetch(`http://localhost:${port}/index.wasm`, { headers: { "Accept-Encoding": "identity" } });
	assert.equal((await plain.arrayBuffer()).byteLength, 400);
	assert.equal(plain.headers.get("content-type"), "application/wasm");
	const again = await fetch(`http://localhost:${port}/`, { headers: { "If-None-Match": page.headers.get("etag") } });
	assert.equal(again.status, 304);
});

test("Aus dem Ordner kommt niemand heraus", async () => {
	for (const name of ["/..%2f..%2fetc/passwd", "/%2e%2e/%2e%2e/etc/passwd", "/fehlt.js", "/%00"]) assert.equal((await fetch(`http://localhost:${port}${name}`)).status, 404);
	assert.equal((await fetch(`http://localhost:${port}/%`)).status, 400);
});

test("Beitreten: Nummern, Bekanntgabe, falscher Code, falsche Version", async () => {
	const { host, code, others: [guest] } = await lobby();
	assert.match(code, /^\d{5}$/);
	assert.deepEqual(guest.in.peers, [1]);
	assert.ok(guest.in.id > 1);
	assert.equal((await host.next("peer")).id, guest.in.id);
	const wrong = await client();
	wrong.send({ t: "join", code, version: 8 });
	assert.match((await wrong.next("error")).why, /Spielversionen/);
	wrong.send({ t: "join", code: "00000", version: 9 });
	assert.match((await wrong.next("error")).why, /gibt es nicht/);
});

test("Liste zeigt nur die eigene Version, mit Stand vom Host", async () => {
	const { host, code } = await lobby(0);
	host.send({ t: "info", count: 5, open: false });
	const watcher = await client();
	watcher.send({ t: "watch", on: true, version: 9 });
	assert.deepEqual((await watcher.next("lobbies")).list.find((one) => one.code === code), { code, count: 5, open: false });
	watcher.send({ t: "watch", on: true, version: 7 });
	assert.deepEqual((await watcher.next("lobbies")).list, []);
});

test("Pakete tragen den echten Absender und bleiben in der Lobby", async () => {
	const a = await lobby(2);
	const b = await lobby(1);
	a.others[0].packet(1, 0, 42);
	const got = (await a.host.next("paket")).data;
	assert.equal(got.readUInt32LE(0), a.others[0].in.id);
	assert.deepEqual([...got.subarray(4)], [0, 42]);
	b.others[0].packet(a.others[1].in.id, 0, 1);
	b.others[0].send({ t: "signal", to: a.others[1].in.id, data: {} });
	await new Promise((done) => setTimeout(done, 100));
	assert.equal(a.others[1].queue.filter((m) => m.t === "paket" || m.t === "signal").length, 0);
});

test("Kurzer Abbruch: gleicher Platz, sichere Pakete kommen nach, schnelle nicht", async () => {
	const { host, code, others: [guest] } = await lobby();
	guest.socket.terminate();
	await new Promise((done) => setTimeout(done, 50));
	host.packet(guest.in.id, 0, 7);
	host.packet(guest.in.id, 2, 8);
	const back = await client();
	back.send({ t: "resume", code, id: guest.in.id, key: guest.in.key });
	assert.deepEqual((await back.next("resumed")).peers, [1]);
	assert.deepEqual([...(await back.next("paket")).data.subarray(4)], [0, 7]);
	assert.equal(back.queue.length, 0);
	const thief = await client();
	thief.send({ t: "resume", code, id: guest.in.id, key: "geraten" });
	await thief.next("closed");
});

test("Wer zu lange weg ist, fliegt raus. Geht der Host, ist die Lobby zu", async () => {
	const { host, code, others: [first, second] } = await lobby(2);
	first.socket.terminate();
	assert.equal((await host.next("left")).id, first.in.id);
	host.send({ t: "leave" });
	await second.next("closed");
	second.send({ t: "join", code, version: 9 });
	assert.match((await second.next("error")).why, /gibt es nicht/);
});

test("Unsinn stört den Server nicht", async () => {
	const odd = await client();
	for (const text of ["", "{", "null", "[]", '{"t":"constructor"}', '{"t":"join"}', '{"t":"signal","to":1}', '{"t":"info"}']) odd.socket.send(text);
	odd.packet(1, 0);
	odd.socket.send(Buffer.alloc(2));
	odd.send({ t: "ping", at: 5 });
	assert.equal((await odd.next("pong")).at, 5);
});
