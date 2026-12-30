// Sprachchat: Wer nah ist, ist laut, wer weit weg ist, leise, und jeder klingt aus seiner Richtung.
// Die Stimme läuft als eigene Tonspur auf der direkten Leitung (kartnetz.js). Wo sie nicht steht, gehen kleine
// Tonpakete über den Server. Alles hier läuft unabhängig vom Bild des Spiels. Gegenstück: scripts/voice.gd
(() => {
	"use strict";

	const NEAR = 8; // m, bis dahin volle Lautstärke
	const FAR = 70; // m, ab da nichts mehr
	const VOLUME = [0, 0.6, 1.2, 2.2];
	const OFF = 0, OPEN = 1, PUSH = 2;
	const TALK_LEVEL = 0.012; // ab diesem Pegel gilt man als sprechend
	const HANG = 350; // ms, die das Mikrofon nach dem letzten lauten Ton offen bleibt

	const STEPS = [7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25, 28, 31, 34, 37, 41, 45, 50, 55, 60, 66, 73, 80, 88, 97, 107, 118, 130, 143, 157, 173, 190, 209, 230, 253, 279, 307, 337, 371, 408, 449, 494, 544, 598, 658, 724, 796, 876, 963, 1060, 1166, 1282, 1411, 1552, 1707, 1878, 2066, 2272, 2499, 2749, 3024, 3327, 3660, 4026, 4428, 4871, 5358, 5894, 6484, 7132, 7845, 8630, 9493, 10442, 11487, 12635, 13899, 15289, 16818, 18500, 20350, 22385, 24623, 27086, 29794, 32767];
	const TURNS = [-1, -1, -1, -1, 2, 4, 6, 8];
	const between = (value, low, high) => Math.max(low, Math.min(high, value));

	/** Ein Schritt ADPCM: aus vier Bit wird der nächste Wert. */
	function advance(state, code) {
		const step = STEPS[state.index];
		let change = step >> 3;
		if (code & 1) change += step >> 2;
		if (code & 2) change += step >> 1;
		if (code & 4) change += step;
		state.value = between(state.value + (code & 8 ? -change : change), -32768, 32767);
		state.index = between(state.index + TURNS[code & 7], 0, 88);
		return state.value;
	}

	/** 20 ms Ton in 164 Bytes: [3][frei][Wert i16][Index u8] und je Abtastwert vier Bit. Jedes Paket steht für sich. */
	function pack(samples, state) {
		const frame = new Uint8Array(5 + samples.length / 2);
		frame[0] = 3;
		new DataView(frame.buffer).setInt16(2, state.value, true);
		frame[4] = state.index;
		for (let i = 0; i < samples.length; i++) {
			const off = samples[i] - state.value;
			let rest = Math.abs(off);
			let step = STEPS[state.index];
			let code = off < 0 ? 8 : 0;
			for (const bit of [4, 2, 1]) { if (rest >= step) { code |= bit; rest -= step; } step >>= 1; }
			advance(state, code);
			frame[5 + (i >> 1)] |= i & 1 ? code << 4 : code;
		}
		return frame;
	}

	function unpack(frame) {
		const state = { value: new DataView(frame.buffer, frame.byteOffset).getInt16(2, true), index: between(frame[4], 0, 88) };
		const samples = new Int16Array((frame.length - 5) * 2);
		for (let i = 0; i < samples.length; i++) samples[i] = advance(state, i & 1 ? frame[5 + (i >> 1)] >> 4 : frame[5 + (i >> 1)] & 15);
		return samples;
	}

	function level(meter, buffer) {
		meter.getFloatTimeDomainData(buffer);
		let sum = 0;
		for (const sample of buffer) sum += sample * sample;
		return Math.sqrt(sum / buffer.length);
	}

	class Voice {
		constructor() {
			this.mode = OPEN;
			this.volume = VOLUME[2];
			this.quiet = false; // mit M oder dem Knopf stumm
			this.held = false; // Sprechtaste
			this.inVr = false;
			this.inside = false;
			this.state = "aus"; // aus, fragt, an, verboten, fehlt
			this.peers = new Map();
			this.senders = new Map();
			this.muted = new Set();
			this.loudAt = 0;
			this.buffer = new Float32Array(1024);
			this.code = { value: 0, index: 0 };
			for (const event of ["pointerdown", "keydown", "touchend"]) addEventListener(event, () => this.wake(), true);
			addEventListener("keydown", (event) => {
				if (event.repeat) return;
				if (event.code === "KeyV") this.hold(true);
				if (event.code === "KeyM" && this.inside) this.toggle();
			}, true);
			addEventListener("keyup", (event) => { if (event.code === "KeyV") this.hold(false); }, true);
			addEventListener("blur", () => this.hold(false));
			setInterval(() => this.listen(), 50);
		}

		/** Der Browser erlaubt Ton erst nach einem Klick. */
		wake() {
			if (!this.ctx) {
				this.ctx = new AudioContext({ latencyHint: "interactive" });
				this.out = this.ctx.createGain();
				this.out.gain.value = this.volume;
				const limit = this.ctx.createDynamicsCompressor();
				limit.threshold.value = -12;
				limit.ratio.value = 8;
				limit.attack.value = 0.004;
				this.out.connect(limit).connect(this.ctx.destination);
				this.worklet = this.ctx.audioWorklet ? this.ctx.audioWorklet.addModule("kartklang.worklet.js").then(() => true, (error) => (console.warn("Tonpakete", error), false)) : Promise.resolve(false);
			}
			if (this.ctx.state !== "running") this.ctx.resume().catch(() => {});
		}

		setup(mode, volume) {
			this.mode = mode;
			this.volume = VOLUME[volume];
			this.out?.gain.setTargetAtTime(this.volume, this.ctx.currentTime, 0.05);
			this.refresh();
		}

		enter() { this.inside = true; this.wake(); this.refresh(); }

		leave() {
			this.inside = false;
			for (const id of [...this.peers.keys()]) this.removePeer(id);
			this.senders.clear();
			this.muted.clear();
			this.refresh();
		}

		hold(on) { this.held = on; this.gate(); }

		toggle() {
			if (this.state === "verboten" || this.state === "fehlt") { this.state = "aus"; this.quiet = false; } else this.quiet = !this.quiet;
			this.refresh();
		}

		mute(id, on) {
			if (on) this.muted.add(id); else this.muted.delete(id);
			const peer = this.peers.get(id);
			if (peer) this.position(peer);
		}

		/** Mikrofon holen oder loslassen, je nachdem, was gerade gilt */
		async refresh() {
			const wanted = this.inside && this.mode !== OFF;
			if (!wanted) {
				this.mic?.getTracks().forEach((track) => track.stop());
				this.mic = this.track = null;
				this.input?.disconnect();
				this.input = null;
				if (this.state !== "verboten") this.state = "aus";
				for (const sender of this.senders.values()) sender.replaceTrack(null).catch(() => {});
			} else if (!this.mic && this.state === "aus") {
				await this.openMic();
			}
			this.gate();
			this.show();
		}

		async openMic() {
			if (!navigator.mediaDevices?.getUserMedia) { this.state = "fehlt"; return; }
			this.state = "fragt";
			this.show();
			try {
				const mic = await navigator.mediaDevices.getUserMedia({ audio: { echoCancellation: true, noiseSuppression: true, autoGainControl: true, channelCount: 1 } });
				if (!this.inside || this.mode === OFF) { mic.getTracks().forEach((track) => track.stop()); this.state = "aus"; return; }
				this.mic = mic;
			} catch (error) {
				this.state = error.name === "NotFoundError" ? "fehlt" : "verboten";
				return;
			}
			this.state = "an";
			this.track = this.mic.getAudioTracks()[0];
			// Kopfhörer abgezogen oder gewechselt: das nächste Mikrofon nehmen.
			this.track.onended = () => { this.mic = this.track = null; this.state = "aus"; this.refresh(); };
			for (const sender of this.senders.values()) sender.replaceTrack(this.track).catch(() => {});
			this.input = this.ctx.createMediaStreamSource(this.mic);
			this.meter = this.ctx.createAnalyser();
			this.meter.fftSize = 1024;
			this.input.connect(this.meter);
			if (!await this.worklet || !this.input) return;
			const soften = this.ctx.createBiquadFilter();
			soften.frequency.value = 7000;
			this.recorder ||= new AudioWorkletNode(this.ctx, "kart-aufnahme", { numberOfOutputs: 1, channelCount: 1, channelCountMode: "explicit" });
			this.recorder.port.onmessage = ({ data }) => this.sendFrame(data);
			this.input.connect(soften).connect(this.recorder).connect(this.ctx.destination); // gibt selbst nichts aus, muss aber angeschlossen sein
		}

		/** Hört man mich gerade? In der Brille gibt es keine Sprechtaste, dort bleibt das Mikrofon offen. */
		isOpen() { return this.state === "an" && !this.quiet && (this.mode === OPEN || this.held || this.inVr); }

		gate() {
			if (this.track) this.track.enabled = this.isOpen();
			this.show();
		}

		sendFrame(samples) {
			const net = window.KartNetz;
			if (!this.isOpen() || !net.needsVoiceFrames()) return;
			let sum = 0;
			for (const sample of samples) sum += sample * sample;
			if (Math.sqrt(sum / samples.length) / 32768 > TALK_LEVEL * 0.6) this.sendUntil = performance.now() + HANG;
			if (performance.now() < (this.sendUntil || 0)) net.sendVoice(pack(samples, this.code));
		}

		useSender(id, sender) {
			this.senders.set(id, sender);
			if (this.track) sender.replaceTrack(this.track).catch(() => {});
		}

		peer(id) {
			let peer = this.peers.get(id);
			if (peer) return peer;
			this.wake();
			const ctx = this.ctx;
			peer = { id, place: null, loudAt: 0 };
			peer.meter = ctx.createAnalyser();
			peer.meter.fftSize = 1024;
			peer.dull = ctx.createBiquadFilter();
			peer.dull.frequency.value = 16000;
			peer.gain = ctx.createGain();
			peer.gain.gain.value = 0;
			// Der Panner macht nur die Richtung, die Lautstärke regelt gain.
			peer.panner = new PannerNode(ctx, { panningModel: "HRTF", rolloffFactor: 0, positionZ: -1 });
			// Ohne Richtung (Lobby) geht die Stimme am Panner vorbei.
			peer.plain = ctx.createGain();
			peer.around = ctx.createGain();
			peer.around.gain.value = 0;
			peer.meter.connect(peer.dull).connect(peer.gain);
			peer.gain.connect(peer.plain).connect(this.out);
			peer.gain.connect(peer.around).connect(peer.panner).connect(this.out);
			this.peers.set(id, peer);
			this.position(peer);
			return peer;
		}

		addTrack(id, track) {
			const peer = this.peer(id);
			peer.source?.disconnect();
			const stream = new MediaStream([track]);
			// Chrome liefert den Ton einer Leitung erst, wenn ihn auch ein Audio-Element abspielt.
			peer.element = new Audio();
			peer.element.muted = true;
			peer.element.srcObject = stream;
			peer.element.play().catch(() => {});
			peer.source = this.ctx.createMediaStreamSource(stream);
			peer.source.connect(peer.meter);
		}

		async takeFrame(id, frame) {
			if (frame.length !== 165) return;
			const samples = unpack(frame);
			const peer = this.peer(id);
			if (!peer.player) {
				if (peer.waits || !await (peer.waits = this.worklet) || !this.peers.has(id)) return;
				peer.player = new AudioWorkletNode(this.ctx, "kart-wiedergabe", { numberOfInputs: 0, outputChannelCount: [1] });
				peer.player.connect(peer.meter);
			}
			peer.player.port.postMessage(samples, [samples.buffer]);
		}

		removePeer(id) {
			const peer = this.peers.get(id);
			this.senders.delete(id);
			if (!peer) return;
			for (const part of [peer.source, peer.player, peer.meter, peer.dull, peer.gain, peer.plain, peer.around, peer.panner]) part?.disconnect();
			if (peer.element) peer.element.srcObject = null;
			this.peers.delete(id);
		}

		/** „ID:x,y,z ID:x,y,z“ aus Sicht der eigenen Ohren. Wer fehlt, ist überall gleich laut zu hören. */
		place(text, inVr) {
			if (this.inVr !== inVr) { this.inVr = inVr; this.gate(); }
			const places = new Map(text ? text.split(" ").map((word) => {
				const [id, where] = word.split(":");
				return [Number(id), where.split(",").map(Number)];
			}) : []);
			for (const peer of this.peers.values()) {
				peer.place = places.get(peer.id) || null;
				this.position(peer);
			}
		}

		position(peer) {
			const now = this.ctx.currentTime;
			const soft = (param, value, time = 0.06) => param.setTargetAtTime(value, now, time);
			let loud = 1;
			let tone = 16000;
			if (peer.place) {
				const [x, y, z] = peer.place;
				const far = Math.hypot(x, y, z);
				const part = between((far - NEAR) / (FAR - NEAR), 0, 1);
				loud = (1 - part) ** 2;
				tone = 16000 * (1 - part * 0.8);
				// Ganz nah springt die Richtung sonst bei jeder kleinen Bewegung von einem Ohr zum anderen.
				const wide = Math.max(far, 2.5);
				soft(peer.panner.positionX, x / wide);
				soft(peer.panner.positionY, y / wide);
				soft(peer.panner.positionZ, z / wide - (far < 2.5 ? 0.3 : 0));
			}
			peer.loud = this.muted.has(peer.id) ? 0 : loud;
			soft(peer.gain.gain, peer.loud);
			soft(peer.dull.frequency, tone);
			soft(peer.around.gain, peer.place ? 1 : 0);
			soft(peer.plain.gain, peer.place ? 0 : 1);
		}

		/** Wer spricht gerade? */
		listen() {
			const now = performance.now();
			if (this.input && level(this.meter, this.buffer) > TALK_LEVEL && this.isOpen()) this.loudAt = now;
			for (const peer of this.peers.values()) if (level(peer.meter, this.buffer) > TALK_LEVEL) peer.loudAt = now;
			const mine = now - this.loudAt < HANG;
			if (mine !== this.mine) { this.mine = mine; this.show(); }
		}

		talking() {
			const now = performance.now();
			const ids = [...this.peers.values()].filter((peer) => now - peer.loudAt < HANG).map((peer) => peer.id);
			if (this.mine) ids.push(0);
			return ids.sort((a, b) => a - b).join(" ");
		}

		heard() {
			const now = performance.now();
			return [...this.peers.values()].some((peer) => now - peer.loudAt < HANG && peer.loud * this.volume > 0.15);
		}

		show() {
			const text = this.state === "fragt" ? "Mikrofon erlauben ..." : this.state === "verboten" ? "Mikrofon ist gesperrt" : this.state === "fehlt" ? (window.isSecureContext ? "Kein Mikrofon gefunden" : "Mikrofon braucht https")
				: this.state === "aus" ? "Mikrofon aus" : this.quiet ? "Stumm (M)" : this.mode === PUSH && !this.inVr ? (this.held ? "Du sprichst" : "V halten zum Sprechen") : "Mikrofon an (M)";
			window.KartSeite?.showMic({ visible: this.inside && this.mode !== OFF, text, on: this.isOpen(), talks: !!this.mine });
		}
	}

	window.KartStimme = new Voice();
	window.KartStimme.pack = pack;
	window.KartStimme.unpack = unpack;
})();
