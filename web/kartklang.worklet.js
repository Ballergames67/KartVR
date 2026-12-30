// Sprache über den Server, wenn keine direkte Leitung steht: Aufnahme und Wiedergabe in 16 kHz, siehe kartstimme.js.

const RATE = 16000;
const FRAME = 320; // 20 ms

/** Mikrofon -> Stücke zu 20 ms */
class Recorder extends AudioWorkletProcessor {
	constructor() {
		super();
		this.step = sampleRate / RATE;
		this.sum = 0;
		this.count = 0;
		this.phase = 0;
		this.frame = new Int16Array(FRAME);
		this.at = 0;
	}
	process([input]) {
		const samples = input[0];
		if (!samples) return true;
		for (const sample of samples) {
			this.sum += sample;
			this.count++;
			if (++this.phase < this.step) continue;
			this.phase -= this.step;
			this.frame[this.at++] = Math.max(-1, Math.min(1, this.sum / this.count)) * 32767;
			this.sum = this.count = 0;
			if (this.at === FRAME) {
				this.port.postMessage(this.frame);
				this.frame = new Int16Array(FRAME);
				this.at = 0;
			}
		}
		return true;
	}
}

/** Stücke -> Ton, mit kleinem Vorrat gegen Schwankungen im Netz */
class Player extends AudioWorkletProcessor {
	constructor() {
		super();
		this.ring = new Float32Array(RATE); // eine Sekunde
		this.write = 0;
		this.read = 0;
		this.running = false;
		this.port.onmessage = ({ data }) => {
			for (const sample of data) this.ring[this.write++ % RATE] = sample / 32768;
			// Zu viel Vorrat heißt Verzögerung: nach vorn springen.
			if (this.write - this.read > RATE * 0.3) this.read = this.write - RATE * 0.08;
		};
	}
	process(_inputs, [output]) {
		const out = output[0];
		if (!this.running && this.write - this.read >= RATE * 0.06) this.running = true;
		for (let i = 0; i < out.length; i++) {
			if (this.running && this.write - this.read < 2) { this.running = false; }
			if (!this.running) { out[i] = 0; continue; }
			const at = Math.floor(this.read);
			const part = this.read - at;
			out[i] = this.ring[at % RATE] * (1 - part) + this.ring[(at + 1) % RATE] * part;
			this.read += RATE / sampleRate;
		}
		return true;
	}
}

registerProcessor("kart-aufnahme", Recorder);
registerProcessor("kart-wiedergabe", Player);
