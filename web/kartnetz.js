// Verbindung zu den Mitspielern. Alle sind untereinander direkt verbunden (WebRTC, wie UDP). Bis eine Leitung steht,
// oder wenn ein Router sie nicht zulässt, laufen dieselben Pakete über den Server. Der Wechsel geht mitten im Rennen.
// Gegenseite im Spiel: scripts/web_peer.gd
(() => {
	"use strict";

	const RELIABLE = 0, ACK = 1, FAST = 2, VOICE = 3; // erstes Byte jedes Pakets; der Server darf alles außer 0 wegwerfen
	const RESEND = 1200; // ms, bis ein unbestätigtes Paket noch einmal geht
	const RESUME_FOR = 18000; // so lange hält der Server den Platz frei
	const clock = () => performance.now();

	/** Leitung zu einem Mitspieler */
	class Link {
		constructor(net, id, offers) {
			this.net = net;
			this.id = id;
			this.offers = offers; // Wer neu dazukommt, ruft an.
			this.direct = false;
			this.next = 0; // Nummer des nächsten sicheren Pakets, das hinausgeht
			this.open = []; // noch nicht bestätigt: {seq, frame, at}
			this.wanted = 0; // Nummer, die als Nächstes ankommen muss
			this.early = new Map();
			this.fastOut = 0;
			this.fastIn = -1;
			this.waiting = []; // ICE-Kandidaten vor der Beschreibung
			this.chain = Promise.resolve();
			this.broken = 0;
			this.restartAt = 0;
			this.connect();
		}

		connect() {
			if (typeof RTCPeerConnection !== "function" || this.net.relayOnly) return;
			const pc = this.pc = new RTCPeerConnection({ iceServers: this.net.ice, bundlePolicy: "max-bundle" });
			this.safe = pc.createDataChannel("sicher", { negotiated: true, id: 0 });
			this.quick = pc.createDataChannel("schnell", { negotiated: true, id: 1, ordered: false, maxRetransmits: 0 });
			for (const channel of [this.safe, this.quick]) {
				channel.binaryType = "arraybuffer";
				channel.onmessage = (event) => this.take(new Uint8Array(event.data));
				channel.onopen = channel.onclose = () => this.check();
			}
			pc.onicecandidate = (event) => { if (event.candidate) this.signal({ ice: event.candidate }); };
			pc.onconnectionstatechange = () => this.check();
			pc.ontrack = (event) => window.KartStimme?.addTrack(this.id, event.track);
			if (this.offers) {
				const audio = pc.addTransceiver("audio", { direction: "sendrecv" });
				this.sender = audio.sender;
				window.KartStimme?.useSender(this.id, this.sender);
				this.offer(false);
			}
		}

		signal(data) { this.net.tell({ t: "signal", to: this.id, data }); }

		offer(restart) {
			this.chain = this.chain.then(async () => {
				if (!this.pc || this.pc.signalingState !== "stable") return;
				await this.pc.setLocalDescription(await this.pc.createOffer({ iceRestart: restart }));
				this.signal({ sdp: this.pc.localDescription });
			}).catch((error) => console.warn("Verbindungsangebot", error));
		}

		onSignal(data) {
			this.chain = this.chain.then(async () => {
				const pc = this.pc;
				if (!pc) return;
				if (data.ice) {
					if (pc.remoteDescription) await pc.addIceCandidate(data.ice); else this.waiting.push(data.ice);
					return;
				}
				if (!data.sdp) return;
				await pc.setRemoteDescription(data.sdp);
				for (const ice of this.waiting.splice(0)) await pc.addIceCandidate(ice);
				if (data.sdp.type !== "offer") return;
				if (!this.sender) {
					const audio = pc.getTransceivers().find((one) => one.receiver.track.kind === "audio");
					if (audio) {
						audio.direction = "sendrecv";
						this.sender = audio.sender;
						window.KartStimme?.useSender(this.id, this.sender);
					}
				}
				await pc.setLocalDescription(await pc.createAnswer());
				this.signal({ sdp: pc.localDescription });
			}).catch((error) => console.warn("Verbindungsaufbau", error));
		}

		/** Steht die direkte Leitung noch? */
		check() {
			const now = !!this.pc && this.pc.connectionState === "connected" && this.safe.readyState === "open" && this.quick.readyState === "open";
			if (now === this.direct) return;
			this.direct = now;
			this.broken = now ? 0 : clock();
			// Was auf der alten Leitung hing, sofort noch einmal schicken. Doppeltes sortiert der Empfänger aus.
			for (const one of this.open) one.at = 0;
			this.tick();
		}

		raw(frame) {
			if (this.direct) {
				const channel = frame[0] === RELIABLE ? this.safe : this.quick;
				if (frame[0] !== RELIABLE && channel.bufferedAmount > 65536) return;
				try { channel.send(frame); return; } catch { /* dann über den Server */ }
			}
			this.net.relay(this.id, frame);
		}

		sendSafe(bytes) {
			const frame = new Uint8Array(5 + bytes.length);
			frame[0] = RELIABLE;
			new DataView(frame.buffer).setUint32(1, this.next, true);
			frame.set(bytes, 5);
			this.open.push({ seq: this.next++, frame, at: clock() });
			this.raw(frame);
		}

		sendFast(bytes, ordered) {
			const frame = new Uint8Array(4 + bytes.length);
			frame[0] = FAST;
			frame[1] = ordered ? 1 : 0;
			new DataView(frame.buffer).setUint16(2, this.fastOut = (this.fastOut + 1) & 0xffff, true);
			frame.set(bytes, 4);
			this.raw(frame);
		}

		take(frame) {
			if (frame.length < 1) return;
			const view = new DataView(frame.buffer, frame.byteOffset, frame.length);
			if (frame[0] === RELIABLE && frame.length >= 5) {
				const seq = view.getUint32(1, true);
				if (seq >= this.wanted && this.early.size < 4000) this.early.set(seq, frame.subarray(5));
				while (this.early.has(this.wanted)) {
					this.net.deliver(this.id, 2, this.early.get(this.wanted));
					this.early.delete(this.wanted++);
				}
				const ack = new Uint8Array(5);
				ack[0] = ACK;
				new DataView(ack.buffer).setUint32(1, this.wanted, true);
				this.raw(ack);
			} else if (frame[0] === ACK && frame.length >= 5) {
				const next = view.getUint32(1, true);
				while (this.open.length && this.open[0].seq < next) this.open.shift();
			} else if (frame[0] === FAST && frame.length >= 4) {
				const seq = view.getUint16(2, true);
				const ahead = this.fastIn < 0 ? 1 : (seq - this.fastIn) & 0xffff;
				const late = ahead === 0 || ahead > 0x8000;
				if (!late) this.fastIn = seq;
				if (late && frame[1]) return; // eine neuere Lage ist schon da
				this.net.deliver(this.id, frame[1] ? 1 : 0, frame.subarray(4));
			} else if (frame[0] === VOICE) {
				window.KartStimme?.takeFrame(this.id, frame);
			}
		}

		tick() {
			const now = clock();
			for (const one of this.open) {
				if (now - one.at < RESEND) continue;
				one.at = now;
				this.raw(one.frame);
			}
			// Reißt die Leitung ab, etwa beim Wechsel vom WLAN ins Mobilnetz, sucht der Anrufer einen neuen Weg.
			if (this.pc && this.offers && !this.direct && now > this.restartAt && (this.pc.connectionState === "failed" || (this.broken && now - this.broken > 3000))) {
				this.restartAt = now + 8000;
				this.offer(true);
			}
		}

		close() {
			if (this.pc) {
				this.pc.onconnectionstatechange = this.pc.ontrack = this.pc.onicecandidate = null;
				this.pc.close();
			}
			this.pc = null;
			this.direct = false;
			window.KartStimme?.removePeer(this.id);
		}
	}

	class Net {
		constructor() {
			this.links = new Map();
			this.events = [];
			this.inbox = [];
			this.size = 0;
			this.id = 0;
			this.code = "";
			this.ice = [];
			this.relayOnly = new URLSearchParams(location.search).has("relais"); // zum Prüfen: alles über den Server
			this.watching = null;
			this.lost = 0;
			setInterval(() => this.links.forEach((link) => link.tick()), 200);
			addEventListener("pagehide", () => this.leave());
		}

		url() {
			const set = window.KARTVR?.server;
			return set || `${location.protocol === "https:" ? "wss" : "ws"}://${location.host}/ws`;
		}

		/** Verbindung zum Server, first geht als Erstes hinaus. */
		dial(first) {
			this.hangUp();
			let socket;
			try { socket = new WebSocket(this.url()); } catch { return this.fail("Der Server ist nicht zu erreichen"); }
			this.socket = socket;
			socket.binaryType = "arraybuffer";
			socket.onopen = () => {
				if (first) this.tell(first);
				if (this.watching) this.tell({ t: "watch", ...this.watching });
			};
			socket.onmessage = (event) => { if (socket === this.socket) this.hear(event.data); };
			socket.onclose = () => { if (socket === this.socket) this.onLost(); };
		}

		hangUp() {
			const old = this.socket;
			this.socket = null;
			if (old) { old.onclose = old.onmessage = null; old.close(); }
		}

		tell(message) { if (this.socket?.readyState === 1) this.socket.send(JSON.stringify(message)); }

		relay(id, frame) {
			if (this.socket?.readyState !== 1) return;
			if (frame[0] !== RELIABLE && this.socket.bufferedAmount > 131072) return;
			const data = new Uint8Array(4 + frame.length);
			new DataView(data.buffer).setUint32(0, id, true);
			data.set(frame, 4);
			this.socket.send(data);
		}

		onLost() {
			this.socket = null;
			if (!this.id) {
				if (this.dialing) return this.fail("Der Server ist nicht zu erreichen");
				if (this.watching) setTimeout(() => { if (!this.socket && this.watching) this.dial(); }, 3000);
				return;
			}
			this.lost = this.lost || clock();
			if (clock() - this.lost > RESUME_FOR) return this.shut("closed");
			setTimeout(() => { if (this.id && !this.socket) this.dial({ t: "resume", code: this.code, id: this.id, key: this.key }); }, 700);
		}

		fail(why) {
			this.dialing = false;
			this.events.push({ t: "error", why });
			this.hangUp();
		}

		hear(data) {
			if (typeof data !== "string") {
				if (data.byteLength < 5) return;
				this.links.get(new DataView(data).getUint32(0, true))?.take(new Uint8Array(data, 4));
				return;
			}
			const m = JSON.parse(data);
			switch (m.t) {
				case "joined":
					this.dialing = false;
					this.id = m.id;
					this.code = m.code;
					this.key = m.key;
					this.ice = m.ice || [];
					this.events.push({ t: "joined", id: m.id, code: m.code, peers: m.peers });
					for (const id of m.peers) this.links.set(id, new Link(this, id, true));
					window.KartStimme?.enter();
					break;
				case "peer":
					this.links.set(m.id, new Link(this, m.id, false));
					this.events.push({ t: "peer", id: m.id });
					break;
				case "left":
					this.dropLink(m.id);
					break;
				case "resumed":
					this.lost = 0;
					for (const id of [...this.links.keys()]) if (!m.peers.includes(id)) this.dropLink(id);
					for (const link of this.links.values()) for (const one of link.open) one.at = 0;
					break;
				case "signal": this.links.get(m.from)?.onSignal(m.data); break;
				case "lobbies": this.events.push(m); break;
				case "error": this.fail(m.why); break;
				case "closed": this.shut("closed"); break;
			}
		}

		dropLink(id) {
			this.links.get(id)?.close();
			if (this.links.delete(id)) this.events.push({ t: "left", id });
		}

		shut(why) {
			for (const link of this.links.values()) link.close();
			this.links.clear();
			this.inbox = [];
			this.size = 0;
			if (this.id && why) this.events.push({ t: why });
			this.id = 0;
			this.code = "";
			this.lost = 0;
			this.dialing = false;
			this.hangUp();
			window.KartStimme?.leave();
		}

		deliver(from, mode, bytes) {
			if (this.size > 8_000_000) return;
			this.inbox.push({ from, mode, bytes });
			this.size += bytes.length + 9;
		}

		// --- Aufrufe aus dem Spiel ---

		host(version, hidden) {
			this.shut("");
			this.watching = null;
			this.dialing = true;
			this.dial({ t: "host", version, hidden: !!hidden });
		}

		join(code, version) {
			this.shut("");
			this.watching = null;
			this.dialing = true;
			this.dial({ t: "join", code, version });
		}

		leave() {
			this.tell({ t: "leave" });
			this.shut("");
			this.events = [];
		}

		watch(on, version) {
			const had = this.watching;
			this.watching = on ? { on: true, version } : null;
			if (this.id || this.dialing) return;
			if (on && !this.socket) this.dial();
			else if (on) this.tell({ t: "watch", on: true, version });
			else if (had) this.hangUp();
		}

		info(count, open) { this.tell({ t: "info", count, open }); }

		/** target wie in Godot: 0 alle, negativ alle außer einem. mode: 0 schnell, 1 schnell und nur das Neueste, 2 sicher */
		send(target, mode, text) {
			const packed = atob(text);
			const bytes = new Uint8Array(packed.length);
			for (let i = 0; i < packed.length; i++) bytes[i] = packed.charCodeAt(i);
			for (const link of this.links.values()) {
				if (target > 0 ? link.id !== target : link.id === -target) continue;
				if (mode === 2) link.sendSafe(bytes); else link.sendFast(bytes, mode === 1);
			}
		}

		takeEvents() {
			return this.events.length ? JSON.stringify(this.events.splice(0)) : "";
		}

		/** Alles Angekommene hintereinander: Absender i32, Art u8, Länge u32, Inhalt */
		takePackets() {
			if (!this.inbox.length) return null;
			const all = new Uint8Array(this.size);
			const view = new DataView(all.buffer);
			let at = 0;
			for (const { from, mode, bytes } of this.inbox) {
				view.setInt32(at, from, true);
				all[at + 4] = mode;
				view.setUint32(at + 5, bytes.length, true);
				all.set(bytes, at + 9);
				at += 9 + bytes.length;
			}
			this.inbox = [];
			this.size = 0;
			return all.buffer;
		}

		/** Sprache für alle, zu denen keine direkte Leitung steht. */
		sendVoice(frame) {
			for (const link of this.links.values()) if (!link.direct) link.raw(frame);
		}

		needsVoiceFrames() {
			for (const link of this.links.values()) if (!link.direct) return true;
			return false;
		}

		/** Zum Nachsehen in der Konsole und für die Prüfungen */
		report() {
			return [...this.links.values()].map((l) => ({ id: l.id, direct: l.direct, state: l.pc?.connectionState || "kein WebRTC", open: l.open.length }));
		}
	}

	window.KartNetz = new Net();
})();
