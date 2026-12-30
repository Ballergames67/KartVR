// Lädt Modelle und Musik erst, wenn eine Strecke sie braucht. Gegenstück im Spiel: scripts/web.gd
// Was wohin gehört, steht in dateien.json, das pakete.mjs beim Bauen schreibt.
(() => {
	"use strict";

	const PARALLEL = 6;

	class Loader {
		constructor() {
			this.list = { tracks: {}, files: {} };
			this.job = null;
			this.ahead = 0;
		}

		url(name) { return `dateien/${name}?v=${this.list.files[name][0]}`; }

		/** Dateien, die eine Strecke zusätzlich zum Grundpaket braucht, mit Komma getrennt */
		needs(track) { return (this.list.tracks[track] || []).join(","); }

		has(name) { return !!this.list.files[name]; }

		start(names) {
			const wanted = names.split(",").filter((name) => name && this.has(name));
			const job = this.job = { total: 0, loaded: 0, left: wanted.length, ready: [], failed: false };
			for (const name of wanted) job.total += this.list.files[name][1];
			const next = async () => {
				while (wanted.length && !job.failed) {
					const name = wanted.shift();
					const data = await this.get(name, job);
					if (data) job.ready.push({ name, data }); else job.failed = true;
				}
			};
			for (let i = 0; i < PARALLEL; i++) next();
		}

		async get(name, job) {
			for (let attempt = 0; attempt < 5; attempt++) {
				let got = 0;
				try {
					if (attempt) await new Promise((done) => setTimeout(done, 500 * 2 ** attempt));
					const answer = await fetch(this.url(name));
					if (!answer.ok) throw new Error(answer.status);
					const size = this.list.files[name][1];
					const all = new Uint8Array(size);
					const reader = answer.body.getReader();
					for (;;) {
						const { done, value } = await reader.read();
						if (done) break;
						all.set(value, got);
						got += value.length;
						job.loaded += value.length;
					}
					if (got !== size) throw new Error("unvollständig");
					return all.buffer;
				} catch (error) {
					job.loaded -= got;
					console.warn("Laden", name, error);
				}
			}
			return null;
		}

		progress() { return this.job?.total ? this.job.loaded / this.job.total : 1; }
		failed() { return !!this.job?.failed; }

		/** Name der nächsten fertigen Datei, danach holt data() ihren Inhalt. "" heißt: noch keine, "." heißt: alle da */
		next() {
			this.taken = this.job.ready.shift();
			if (this.taken) { this.job.left--; return this.taken.name; }
			return this.job.left > 0 ? "" : ".";
		}
		data() { return this.taken.data; }

		/** Steht die Strecke eine Weile in der Lobby, kommt sie schon einmal in den Zwischenspeicher. */
		lookAhead(track) {
			clearTimeout(this.ahead);
			this.ahead = setTimeout(async () => {
				for (const name of this.list.tracks[track] || []) {
					if (this.ahead === 0) return;
					try { await (await fetch(this.url(name), { priority: "low" })).arrayBuffer(); } catch { return; }
				}
			}, 2500);
		}

		/** Notweg für ein Modell, das in keiner Liste steht: lädt sofort und hält dabei kurz an. */
		now(name) {
			if (!this.has(name)) return null;
			console.warn("Fehlt in web/pakete.json:", name);
			const request = new XMLHttpRequest();
			request.open("GET", this.url(name), false);
			request.overrideMimeType("text/plain; charset=x-user-defined");
			request.send();
			if (request.status !== 200) return null;
			const text = request.responseText;
			const all = new Uint8Array(text.length);
			for (let i = 0; i < text.length; i++) all[i] = text.charCodeAt(i);
			return all.buffer;
		}
	}

	window.KartLader = new Loader();
})();
