// Teilt die Modelle und Lieder auf: Was fast jede Strecke braucht, bleibt im Grundpaket, der Rest wird mit der Strecke geladen.
//
//   node pakete.mjs preset          trägt in export_presets.cfg ein, was nicht ins Grundpaket kommt
//   node pakete.mjs kopieren ZIEL   legt diese Dateien in ZIEL/dateien und schreibt ZIEL/dateien.json
//   node pakete.mjs packen ZIEL     legt neben Programm und Skripte eine gepackte Fassung (.br und .gz)
//
// Welche Strecke was braucht, steht in pakete.json, siehe tools/web_pakete.gd.

import { createHash } from "node:crypto";
import fs from "node:fs";
import path from "node:path";
import zlib from "node:zlib";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));
const game = path.join(here, "..");
const COMMON = 30; // ab so vielen Strecken gehört ein Modell ins Grundpaket
const ALWAYS = /^(driver|kart|bike|mirror)_/; // Mitspieler können jede Figur fahren
const FIRST_SONGS = ["menue", "sonnenwiese"];

const tracks = JSON.parse(fs.readFileSync(path.join(here, "pakete.json")));
const first = Object.values(tracks)[0]; // Die erste Strecke steht beim Start hinter dem Menü.
const count = {};
for (const packs of Object.values(tracks)) for (const pack of packs) count[pack] = (count[pack] || 0) + 1;
const inBase = (pack) => count[pack] >= COMMON || ALWAYS.test(pack) || first.includes(pack);
const lazy = Object.keys(count).filter((pack) => !inBase(pack)).sort().map((pack) => `models/${pack}.res`);
const songs = fs.readdirSync(path.join(game, "music")).filter((name) => name.endsWith(".res") && !FIRST_SONGS.includes(name.slice(0, -4))).map((name) => `music/${name}`);
const outside = [...lazy, ...songs];

if (process.argv[2] === "preset") {
	const file = path.join(game, "export_presets.cfg");
	const text = fs.readFileSync(file, "utf8");
	const [before, web] = text.split('name="Web"');
	const rest = ["addons/*", "tools/*", "music/*.noten", "music/bilder/*", "fertig/*", ...outside].join(", ");
	fs.writeFileSync(file, before + 'name="Web"' + web.replace(/exclude_filter=".*"/, `exclude_filter="${rest}"`));
	console.log(`${outside.length} Dateien werden erst bei Bedarf geladen`);
} else if (process.argv[2] === "kopieren" && process.argv[3]) {
	const target = path.resolve(process.argv[3]);
	const files = {};
	fs.rmSync(path.join(target, "dateien"), { recursive: true, force: true });
	for (const name of outside) {
		const data = fs.readFileSync(path.join(game, name));
		files[name] = [createHash("sha256").update(data).digest("hex").slice(0, 10), data.length];
		const to = path.join(target, "dateien", name);
		fs.mkdirSync(path.dirname(to), { recursive: true });
		fs.writeFileSync(to, data);
	}
	const needs = {};
	for (const [track, packs] of Object.entries(tracks)) needs[track] = packs.map((pack) => `models/${pack}.res`).filter((name) => files[name]);
	fs.writeFileSync(path.join(target, "dateien.json"), JSON.stringify({ tracks: needs, files }));
	console.log(`${outside.length} Dateien, je Strecke im Mittel ${(Object.values(needs).flat().reduce((sum, name) => sum + files[name][1], 0) / Object.keys(needs).length / 1e6).toFixed(1)} MB`);
} else if (process.argv[2] === "packen" && process.argv[3]) {
	const target = path.resolve(process.argv[3]);
	for (const name of fs.readdirSync(target).filter((one) => /\.(wasm|js|json|html)$/.test(one))) {
		const data = fs.readFileSync(path.join(target, name));
		const br = zlib.brotliCompressSync(data, { params: { [zlib.constants.BROTLI_PARAM_QUALITY]: 9, [zlib.constants.BROTLI_PARAM_SIZE_HINT]: data.length } });
		fs.writeFileSync(path.join(target, name + ".br"), br);
		fs.writeFileSync(path.join(target, name + ".gz"), zlib.gzipSync(data, { level: 9 }));
		if (data.length > 1e6) console.log(`${name}: ${(data.length / 1e6).toFixed(1)} MB, gepackt ${(br.length / 1e6).toFixed(1)} MB`);
	}
} else {
	console.error("Aufruf: node pakete.mjs preset | kopieren ZIEL | packen ZIEL");
	process.exit(1);
}
