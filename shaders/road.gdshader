shader_type spatial;
// Ganze Fahrbahn samt Randstreifen und Curbs in einem Material.
// UV.x = Meter rechts der Mitte, UV.y = Meter seit dem Start. Muster gerechnet, Struktur aus shaders/flaechen.png.
render_mode specular_disabled;

#include "res://shaders/boden.gdshaderinc"

uniform float half_road = 6.0;
uniform int style = 0;
uniform vec3 road_a : source_color;
uniform vec3 road_b : source_color;
uniform vec3 line : source_color;
uniform vec3 curb_a : source_color;
uniform vec3 curb_b : source_color;
uniform vec3 verge_a : source_color;
uniform vec3 verge_b : source_color;
uniform float glow = 0.0;
// Weg in Metern, über den bei der aktuellen Fahrt weichgezeichnet wird (setzt Kart)
global uniform float road_blur;

float stripe(float x, float width, float aa) {
	return 1.0 - smoothstep(width - aa, width + aa, abs(x));
}

// Abstand zur nächsten ganzen Zahl
float near_int(float x) {
	return abs(fract(x + 0.5) - 0.5);
}

float hash(vec2 c) {
	return fract(sin(dot(c, vec2(12.9898, 78.233))) * 43.7585);
}

// Weiches Rauschen
global uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;

// Weiches Rauschen aus shaders/noise.res. Die Verkleinerungsstufen glätten es in der Ferne von selbst.
float soft(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	return texture(noise_map, (i + f * f * (3.0 - 2.0 * f) + 0.5) / 256.0).r;
}

varying vec3 across;
varying vec3 along;

void vertex() {
	// Fahrbahnachsen im Blickraum: rechts und voraus.
	across = normalize((MODELVIEW_MATRIX * vec4(TANGENT, 0.0)).xyz);
	along = normalize((MODELVIEW_MATRIX * vec4(cross(NORMAL, TANGENT), 0.0)).xyz);
}

void fragment() {
	vec2 m = UV;
	vec2 fw = fwidth(m) + 0.0001;
	fw.y = max(fw.y, road_blur);
	float ax = abs(m.x);
	float detail = 1.0 - smoothstep(0.15, 0.6, max(fw.x, fw.y));
	// Kleine Steine verschwimmen früher, sonst flimmern ihre Fugen in der Brille.
	float fine = 1.0 - smoothstep(0.07, 0.34, max(fw.x, fw.y));
	vec3 road = farbe_ein(road_a);
	float light = 0.0;
	vec2 bevel = vec2(0.0);

	if (style == 0) { // Asphalt mit Mittellinie
		road = mix(farbe_ein(road_a), farbe_ein(road_b), smoothstep(0.4, 0.62, soft(m * vec2(0.5, 0.18)) * 0.7 + soft(m * 1.4) * 0.3) * 0.75);
		road *= 1.0 - 0.1 * stripe(ax - 1.75, 0.55, 0.45);
		road *= 1.0 + (hash(floor(m * 14.0)) - 0.5) * 0.09 * detail;
		float dash = step(fract(m.y / 8.0), 0.5);
		road = mix(road, farbe_ein(line), stripe(m.x, 0.14, fw.x) * dash);
		road = mix(road, farbe_ein(line), stripe(ax - half_road + 0.7, 0.09, fw.x));
	} else if (style == 1) { // Holzplanken
		float row = floor(m.y / 0.8);
		float tone = fract(sin(row * 12.9898) * 43.758);
		road = mix(farbe_ein(road_a), farbe_ein(road_b), tone * detail + 0.5 * (1.0 - detail));
		road *= 1.0 + 0.07 * sin(m.x * 3.0 + tone * 40.0 + sin(m.y * 9.0) * 0.8) * detail;
		float gap = near_int(m.y / 0.8) * 0.8;
		road *= 1.0 - 0.45 * detail * (1.0 - smoothstep(0.02, 0.05 + fw.y, gap));
		road *= 1.0 - 0.5 * detail * stripe(ax - half_road + 0.9, 0.06, fw.x);
	} else if (style == 2) { // festgefahrener Schnee mit Spuren
		float ruts = stripe(ax - 2.4 + sin(m.y * 0.06) * 0.7, 0.35, 0.25);
		float shine = smoothstep(0.3, 0.6, sin(m.y * 0.35 + sin(m.x * 0.7) * 2.0));
		road = mix(farbe_ein(road_a), farbe_ein(road_b), max(ruts * (0.65 + 0.25 * step(0.5, fract(m.y * 2.5)) * detail), shine * 0.35));
	} else if (style == 3) { // Basalt, die Glut in den Rissen kommt unten aus der Struktur
		road = mix(farbe_ein(road_a), farbe_ein(road_b), smoothstep(0.3, 0.7, soft(m * 0.5)));
	} else if (style == 4) { // Neonstraße
		float grid = max(1.0 - smoothstep(0.0, 0.05 + fw.y, near_int(m.y / 6.0) * 6.0), 0.0) * 0.25;
		float lane = stripe(ax - half_road / 3.0, 0.08, fw.x) * step(fract(m.y / 5.0), 0.55);
		float side = stripe(ax - half_road + 0.6, 0.12, fw.x);
		road = mix(farbe_ein(road_a), farbe_ein(road_b), grid);
		float run = smoothstep(0.86, 1.0, fract(m.y / 60.0 - TIME * 0.7));
		light = max(max(lane * 0.8, side), stripe(ax - half_road + 0.6, 0.3, 0.2) * run);
		road = mix(road, farbe_ein(line), light);
	} else if (style == 5) { // Steinplatten: versetzt, ausgetreten, mit erdigen und bemoosten Fugen
		float row = floor(m.y / 1.6);
		float wide = 1.7 + hash(vec2(row, 3.0)) * 0.9;
		vec2 c = vec2(m.x / wide + hash(vec2(row, 1.0)), m.y / 1.6);
		vec2 id = vec2(floor(c.x), row);
		float tone = hash(id);
		vec2 f = fract(c) - 0.5;
		vec2 rim = (0.5 - abs(f)) * vec2(wide, 1.6); // Meter bis zur Fuge
		float wear = (soft(m * 1.6) - 0.5) * 0.12;
		float gap = min(rim.x, rim.y) + wear - 0.03 * hash(id + 5.0);
		vec3 slab = mix(farbe_ein(road_a), farbe_ein(road_b), tone) * (0.88 + 0.24 * hash(id + 9.0));
		slab = mix(slab, farbe_ein(line), 0.22 * smoothstep(0.3, 0.1, gap)); // helle, abgestoßene Kante
		float moss = smoothstep(0.42, 0.62, soft(m * 0.35 + 7.0) + 0.12 * smoothstep(half_road * 0.4, half_road, ax));
		vec3 joint = mix(farbe_ein(road_a) * 0.42, mix(farbe_ein(verge_a), farbe_ein(road_a), 0.35) * 0.6, moss);
		float stone = smoothstep(0.035, 0.085 + fw.y * 0.6, gap - 0.03 * moss);
		road = mix(mix(farbe_ein(road_a), farbe_ein(road_b), 0.5) * 0.92, mix(joint, slab, stone), max(detail, 0.35 * (1.0 - smoothstep(0.6, 1.6, fw.y))));
		bevel = vec2(sign(f.x) * step(rim.x, rim.y), sign(f.y) * step(rim.y, rim.x)) * (1.0 - smoothstep(0.06, 0.2, gap)) * 0.55 * detail;
		bevel += (vec2(hash(id + 2.0), hash(id + 4.0)) - 0.5) * 0.16 * detail; // keine liegt ganz eben
	} else if (style == 6) { // Zuckerguss mit Schrägstreifen
		float s = near_int((m.y + ax * 1.2) / 9.0) * 2.0;
		road = mix(farbe_ein(road_a), farbe_ein(road_b), smoothstep(0.5 - fw.y * 0.2, 0.5 + fw.y * 0.2, s));
		vec2 cell = floor(m * vec2(1.4, 1.4));
		float seed = fract(sin(cell.x * 41.3 + cell.y * 17.7) * 91.7);
		float dot_ = 1.0 - smoothstep(0.1, 0.16, length(fract(m * 1.4) - 0.5));
		road = mix(road, farbe_ein(line), dot_ * step(0.86, seed) * detail);
	} else if (style == 7) { // Regenbogen
		float t = (m.x / half_road) * 0.5 + 0.5;
		vec3 hue = 0.55 + 0.45 * cos(6.2831 * (t * 0.85 + vec3(0.0, 0.33, 0.67)) + m.y * 0.012 - TIME * 0.5);
		float tile = max(near_int(m.y / 4.0), near_int(m.x / 2.0));
		road = hue * (0.55 + 0.3 * smoothstep(0.44, 0.44 + fw.y * 0.3 + 0.02, tile) * detail);
		light = 0.5;
	} else if (style == 8) { // Sand- oder Erdweg mit Fahrrinnen und Kieseln
		float n = soft(m * 0.7) * 0.6 + soft(m * 2.3) * 0.4;
		road = mix(farbe_ein(road_a), farbe_ein(road_b), smoothstep(0.35, 0.65, n) * 0.7);
		float ruts = stripe(ax - 2.1 + sin(m.y * 0.05) * 0.8, 0.55, 0.4);
		road = mix(road, farbe_ein(road_b) * 0.86, ruts * 0.75);
		road *= 1.0 - 0.12 * ruts * step(0.5, fract(m.y * 1.8 + ax)) * detail;
		vec2 c = floor(m * 2.2);
		float pebble = 1.0 - smoothstep(0.12, 0.2, length(fract(m * 2.2) - 0.5 - (vec2(hash(c), hash(c + 7.0)) - 0.5) * 0.5));
		road = mix(road, mix(farbe_ein(road_a), farbe_ein(line), 0.12 + 0.3 * hash(c + 11.0)) * (0.7 + 0.45 * hash(c + 5.0)), pebble * step(0.86, hash(c + 3.0)) * detail);
	} else if (style == 9) { // Kopfsteinpflaster im Bogen, jeder Stein rund gefahren
		vec2 p = vec2(m.x, m.y + ax * ax * 0.06) / vec2(0.62, 0.5);
		p.x += mod(floor(p.y), 2.0) * 0.5 + (hash(vec2(floor(p.y), 2.0)) - 0.5) * 0.3;
		vec2 c = floor(p);
		vec2 f = fract(p) - 0.5;
		float round_ = pow(pow(abs(f.x) * 2.0, 3.5) + pow(abs(f.y) * 2.0, 3.5), 0.2857) + (hash(c + 4.0) - 0.5) * 0.12;
		float blur = max(fw.x, fw.y) * 1.6;
		float stone = 1.0 - smoothstep(0.8 - blur, 0.95 + blur, round_);
		vec3 tone = mix(farbe_ein(road_a), farbe_ein(road_b), hash(c)) * (0.86 + 0.28 * hash(c + 8.0));
		tone *= 1.08 - 0.22 * round_ * round_;
		vec3 joint = mix(farbe_ein(road_b) * 0.48, mix(farbe_ein(verge_a), farbe_ein(road_b), 0.4) * 0.55, smoothstep(0.45, 0.62, soft(m * 0.4 + 5.0)));
		road = mix(mix(farbe_ein(road_a), farbe_ein(road_b), 0.5) * 0.9, mix(joint, tone, stone), fine);
		road = mix(road, farbe_ein(line), stripe(m.x, 0.16, fw.x) * 0.5 * mix(1.0, stone, fine));
		bevel = f * vec2(1.5, 1.5) * smoothstep(0.35, 0.95, round_) * fine + (vec2(hash(c + 2.0), hash(c + 6.0)) - 0.5) * 0.12 * fine;
	} else if (style == 10) { // blankes Eis mit Rissen
		float n = soft(m * 0.35 + 3.0);
		road = mix(farbe_ein(road_a), farbe_ein(road_b), smoothstep(0.3, 0.75, n));
		// Sprünge aus der Struktur: große Schollen, darin feine Haarrisse. Unter dem Eis schimmert es dunkler.
		vec2 bent = m + (vec2(soft(m * 0.5), soft(m * 0.5 + 9.0)) - 0.5) * 1.6;
		float big = textureGrad(flaechen, vec3(bent * 0.085, 14.0), vec2(fw.x * 0.085, 0.0), vec2(0.0, fw.y * 0.085)).b;
		float small = textureGrad(flaechen, vec3(bent.yx * 0.16 + 0.3, 14.0), vec2(0.0, fw.x * 0.16), vec2(fw.y * 0.16, 0.0)).b;
		road *= 0.82 + 0.3 * smoothstep(0.2, 0.75, soft(m * 0.16 + 6.0));
		float crack = max(smoothstep(0.31, 0.15, big), smoothstep(0.3, 0.14, small) * 0.45 * step(0.5, soft(m * 0.3 + 2.0)));
		road = mix(road, farbe_ein(line), crack * 0.85 * detail);
		float glint = smoothstep(0.62, 0.7, sin((m.x + m.y) * 0.5 + soft(m * 0.2) * 6.0));
		road = mix(road, farbe_ein(line), glint * 0.28);
	} else if (style == 11) { // Stahlplatten mit Nieten und Warnrand
		vec2 p = m / vec2(3.0, 4.0);
		vec2 c = floor(p);
		vec2 e = abs(fract(p) - 0.5);
		road = mix(farbe_ein(road_a), farbe_ein(road_b), hash(c) * 0.7);
		float seam = max(smoothstep(0.485, 0.495, e.x), smoothstep(0.488, 0.496, e.y));
		road *= 1.0 - 0.5 * seam * detail;
		vec2 r = abs(e - vec2(0.44, 0.455)) * vec2(3.0, 4.0);
		road = mix(road, farbe_ein(line), (1.0 - smoothstep(0.05, 0.08, length(r))) * 0.55 * detail);
		float warn = step(0.5, fract((m.y + m.x) / 1.6));
		road = mix(road, mix(farbe_ein(road_a) * 0.4, farbe_ein(line), warn), stripe(ax - half_road + 0.85, 0.3, fw.x));
	} else if (style == 12) { // Ziegelpflaster im Fischgrät
		vec2 p = m * 2.4;
		float k = mod(floor(p.x) - floor(p.y), 4.0);
		vec2 f = fract(p);
		float gap = k < 1.0 ? min(min(f.y, 1.0 - f.y), f.x) : (k < 2.0 ? min(min(f.y, 1.0 - f.y), 1.0 - f.x) : (k < 3.0 ? min(min(f.x, 1.0 - f.x), 1.0 - f.y) : min(min(f.x, 1.0 - f.x), f.y)));
		vec2 id = k < 1.0 ? floor(p) : (k < 2.0 ? floor(p) - vec2(1, 0) : (k < 3.0 ? floor(p) : floor(p) - vec2(0, 1)));
		road = mix(farbe_ein(road_a), farbe_ein(road_b), hash(id) * fine + 0.5 * (1.0 - fine));
		road *= mix(1.0, 0.8 + 0.36 * hash(id + 3.0), fine);
		road = mix(road, farbe_ein(road_b) * 0.7, step(0.9, hash(id + 6.0)) * fine * 0.7); // hier und da ein dunkler gebrannter Stein
		float seam = 1.0 - smoothstep(0.05, 0.12 + fw.y, gap + (soft(m * 3.0) - 0.5) * 0.06);
		road = mix(road, mix(farbe_ein(road_b) * 0.45, farbe_ein(line) * 0.62, 0.45), seam * fine);
		bevel = (vec2(hash(id + 2.0), hash(id + 4.0)) - 0.5) * 0.22 * fine;
	} else if (style == 13) { // Teppich mit Ornament
		road = farbe_ein(road_a);
		float band = stripe(ax - half_road + 1.3, 0.42, fw.x);
		road = mix(road, farbe_ein(road_b), band);
		vec2 p = vec2(ax - half_road + 1.3, near_int(m.y / 1.4) * 1.4);
		road = mix(road, farbe_ein(line), (1.0 - smoothstep(0.2, 0.24 + fw.y, abs(p.x) + p.y)) * band);
		vec2 q = vec2(ax, near_int(m.y / 7.0) * 7.0);
		float rhomb = abs(q.x) * 1.1 + q.y;
		road = mix(road, farbe_ein(road_b), stripe(rhomb - 2.6, 0.22, fw.y));
		road = mix(road, farbe_ein(line), stripe(rhomb - 1.7, 0.12, fw.y));
		road = mix(road, farbe_ein(line), 1.0 - smoothstep(0.7, 0.75 + fw.y, rhomb));
		road *= 1.0 - 0.1 * step(0.5, fract(m.y * 6.0)) * detail;
	} else if (style == 14) { // Holzbahn mit Fugen und Schienenstreifen
		float lane = near_int(m.x / 1.5) * 1.5;
		vec2 c = vec2(floor(m.x / 1.5 + 0.5), floor(m.y / 7.0 + hash(vec2(floor(m.x / 1.5 + 0.5), 1.0))));
		road = mix(farbe_ein(road_a), farbe_ein(road_b), hash(c) * 0.8);
		road *= 1.0 + 0.05 * sin(m.x * 22.0 + sin(m.y * 0.8) * 3.0) * detail;
		road *= 1.0 - 0.3 * (1.0 - smoothstep(0.02, 0.05 + fw.x, 0.75 - lane)) * detail;
		road = mix(road, farbe_ein(line), stripe(ax - half_road + 1.0, 0.14, fw.x));
	} else if (style == 15) { // Mondstaub mit Abdrücken und Kratern
		float n = soft(m * 0.5) * 0.5 + soft(m * 1.7) * 0.5;
		road = mix(farbe_ein(road_a), farbe_ein(road_b), n);
		vec2 c = floor(m / 3.4);
		vec2 f = fract(m / 3.4) - 0.5 - (vec2(hash(c), hash(c + 5.0)) - 0.5) * 0.4;
		float d = length(f) * 3.4;
		float size = 0.35 + hash(c + 2.0) * 0.6;
		road *= 1.0 - 0.28 * (1.0 - smoothstep(size - 0.1, size, d)) * step(0.55, hash(c + 9.0));
		road = mix(road, farbe_ein(line), stripe(d - size - 0.06, 0.07, 0.05) * step(0.55, hash(c + 9.0)) * 0.55);
		road *= 1.0 - 0.16 * stripe(ax - 1.9, 0.3, 0.1) * smoothstep(0.35 - fw.y * 2.4, 0.5 + fw.y * 2.4, abs(fract(m.y * 2.4) - 0.5) * 2.0) * detail;
		road = mix(road, farbe_ein(line), stripe(ax - half_road + 0.8, 0.12, fw.x) * step(fract(m.y / 3.0), 0.6));
	} else if (style == 16) { // Kristall mit leuchtenden Adern
		vec2 bent = m + (vec2(soft(m * 0.4), soft(m * 0.4 + 4.0)) - 0.5) * 1.8;
		float cut = textureGrad(flaechen, vec3(bent * 0.1, 14.0), vec2(fw.x * 0.1, 0.0), vec2(0.0, fw.y * 0.1)).b;
		road = mix(farbe_ein(road_a), farbe_ein(road_b), smoothstep(0.35, 0.65, soft(m * 0.3 + 2.0)) * 0.8);
		road *= 0.85 + 0.3 * smoothstep(0.3, 0.7, cut) * detail;
		float vein = smoothstep(0.33, 0.15, cut);
		light = vein * detail * (0.55 + 0.45 * sin(TIME * 1.4 + m.y * 0.25 + soft(m * 0.2) * 6.0)) + stripe(ax - half_road + 0.6, 0.1, fw.x);
		road = mix(road, farbe_ein(line), clamp(light, 0.0, 1.0));
	} else if (style == 17) { // Prunkfliesen mit Goldfugen
		vec2 p = m / 2.4;
		vec2 c = floor(p);
		vec2 f = abs(fract(p) - 0.5);
		road = mix(farbe_ein(road_a), farbe_ein(road_b), mod(c.x + c.y, 2.0) * 0.55 + hash(c) * 0.35);
		float gap = max(f.x, f.y);
		road = mix(road, farbe_ein(line), smoothstep(0.478, 0.488, gap) * detail);
		road = mix(road, farbe_ein(line), stripe(f.x + f.y - 0.2, 0.025, 0.01 + fw.y * 0.2) * step(0.6, hash(c + 3.0)) * detail);
		road = mix(road, farbe_ein(line), stripe(ax - half_road + 0.8, 0.16, fw.x));
	} else if (style == 18) { // Waffel
		vec2 q = vec2(m.x + m.y, m.x - m.y) / 1.7;
		vec2 f = abs(fract(q) - 0.5);
		float ridge = smoothstep(0.36, 0.42, max(f.x, f.y));
		road = mix(farbe_ein(road_b), farbe_ein(road_a), mix(0.35, ridge, detail));
		road *= 1.0 - 0.22 * detail * (1.0 - ridge) * smoothstep(0.1, 0.34, max(f.x, f.y)); // Schatten im Grund
		road = mix(road, farbe_ein(road_b) * 0.72, smoothstep(0.5, 0.75, soft(m * 0.9)) * 0.55); // braun gebacken
		vec2 lean = vec2(sign(fract(q.x) - 0.5) * step(f.y, f.x), sign(fract(q.y) - 0.5) * step(f.x, f.y)) * smoothstep(0.28, 0.36, max(f.x, f.y)) * (1.0 - smoothstep(0.4, 0.46, max(f.x, f.y)));
		bevel = -vec2(lean.x + lean.y, lean.x - lean.y) * 0.5 * detail;
		road = mix(road, farbe_ein(line), smoothstep(0.35, 0.6, sin(m.y * 0.7 + sin(m.x * 0.9) * 1.6)) * smoothstep(half_road * 0.55, half_road, ax));
	} else if (style == 19) { // Buchseite mit Zeilen
		road = mix(farbe_ein(road_a), farbe_ein(road_b), smoothstep(half_road * 0.3, half_road, ax) * 0.5);
		float row = floor(m.y / 0.9);
		float text = step(0.3, fract(m.y / 0.9)) * step(fract(m.y / 0.9), 0.62);
		float word = step(0.25, hash(vec2(floor(m.x * 1.3 + hash(vec2(row, 2.0)) * 9.0), row)));
		float para = step(fract(m.y / 14.0), 0.78) * step(ax, half_road - 1.6) * step(0.35, ax);
		road = mix(road, farbe_ein(line), text * word * para * detail * 0.6);
		road = mix(road, farbe_ein(line), text * para * (1.0 - detail) * 0.25);
		road = mix(road, farbe_ein(curb_a), stripe(ax - half_road + 1.1, 0.06, fw.x));
	} else if (style == 20) { // Sternenglas
		vec2 p = m / 3.0;
		vec2 f = abs(fract(p) - 0.5);
		float hue = m.y * 0.006 - TIME * 0.08;
		vec3 tone = mix(farbe_ein(road_a), farbe_ein(road_b), 0.5 + 0.5 * sin(6.2831 * hue + m.x * 0.25));
		road = tone * (0.55 + 0.25 * hash(floor(p)));
		float edge = smoothstep(0.47, 0.49, max(f.x, f.y));
		vec2 c = floor(m * 1.1);
		vec2 s = abs(fract(m * 1.1) - 0.5);
		float star = step(0.93, hash(c)) * (1.0 - smoothstep(0.05, 0.12, s.x * s.y * 14.0 + max(s.x, s.y) * 0.25)) * detail;
		light = max(edge * 0.55 * detail, star * (0.6 + 0.4 * sin(TIME * 3.0 + hash(c) * 40.0)));
		light = max(light, 0.35);
		road = mix(road, farbe_ein(line), max(edge * 0.6 * detail, star));
	} else { // 21: Dachpappe mit Kiesfeldern und Pfeilen
		float n = soft(m * 1.2);
		road = mix(farbe_ein(road_a), farbe_ein(road_b), smoothstep(0.4, 0.62, n) * 0.6);
		road *= 1.0 + (hash(floor(m * 9.0)) - 0.5) * 0.14 * detail;
		road *= 1.0 - 0.3 * (1.0 - smoothstep(0.03, 0.07 + fw.y, near_int(m.y / 5.0) * 5.0)) * detail;
		float v = fract(m.y / 26.0) * 26.0;
		float arrow = step(ax, 1.5 - (v - 3.0) * 0.75) * step(3.0, v) * step(v, 5.0) + step(ax, 0.4) * step(0.0, v) * step(v, 3.0);
		road = mix(road, farbe_ein(line), clamp(arrow, 0.0, 1.0) * 0.85);
		road = mix(road, farbe_ein(line), stripe(ax - half_road + 0.7, 0.1, fw.x));
	}

	const float kind = (style == 0 || style == 21) ? 7.0 : ((style == 1 || style == 14) ? 2.0 : ((style == 3) ? 14.0 : ((style == 4 || style == 11) ? 12.0 : (style == 5 ? 1.0
		: ((style == 7 || style == 10 || style == 16 || style == 20) ? 15.0 : ((style == 8 || style == 15) ? 4.0 : ((style == 13 || style == 19) ? 13.0 : 5.0)))))));
	const float size = style == 0 || style == 21 ? 0.55 : (style == 11 || style == 4 ? 0.25 : (style == 3 ? 0.12 : 0.4));
	const float wet = (style == 7 || style == 10 || style == 16 || style == 17 || style == 20 || style == 4) ? 0.35 : (style == 6 || style == 11 ? 0.6 : 1.0);
	vec2 at = (style == 1 ? m.yx : m) * size;
	vec4 tex = textureGrad(flaechen, vec3(at, kind), vec2(fw.x * size, 0.0), vec2(0.0, fw.y * size));
	float before = dot(road, vec3(0.4));
	if (style == 3) { // zum Rand hin glüht es in den Fugen, in Wellen mal stärker, mal schwächer
		float near_edge = smoothstep(half_road * 0.3, half_road * 0.95, ax + (soft(m * 0.22) - 0.5) * 4.0);
		light = smoothstep(0.46, 0.2, tex.b) * near_edge * detail * (0.7 + 0.3 * sin(TIME * 1.3 + m.y * 0.21 + soft(m * 0.3) * 9.0));
	}
	road *= mix(1.0, tex.b * 1.36, 0.95);
	road *= 0.86 + 0.28 * smoothstep(0.3, 0.7, soft(m * vec2(0.23, 0.07) + 4.0));
	if (style == 3) {
		road = mix(road, farbe_ein(line), light);
	}
	vec2 tilt = (style == 1 ? tex.gr : tex.rg) * 2.0 - 1.0;
	// Fugen und Risse sind dunkler als ihre Umgebung: aus dem Helligkeitssprung wird eine Kante.
	vec2 jump = vec2(dFdx(before) / max(abs(dFdx(m.x)) + abs(dFdy(m.x)), 0.001), dFdy(before) / max(fw.y, 0.001));
	tilt -= clamp(jump * 0.12, -0.6, 0.6) * detail * (style == 5 || style == 9 ? 0.3 : 1.0);
	tilt += bevel;
	grain = clamp(tex.a * wet, 0.12, 1.0);

	float in_curb = smoothstep(half_road - 0.45 - fw.x, half_road - 0.45 + fw.x, ax);
	tilt = mix(tilt, tex.rg * 2.0 - 1.0, in_curb); // Fugen und Kanten der Fahrbahn enden am Randstein
	float block = smoothstep(0.5 - fw.y * 0.25, 0.5 + fw.y * 0.25, near_int(m.y / 4.0) * 2.0);
	block = mix(block, 0.5, 0.55 * smoothstep(0.1, 0.5, road_blur));
	vec3 color = mix(road, mix(farbe_ein(curb_a), farbe_ein(curb_b), block), in_curb);
	// Curbs wirken durch helle Oberkante und dunklen Fuß erhaben.
	color *= 1.0 + in_curb * detail * (0.16 * stripe(ax - half_road + 0.1, 0.16, 0.06) - 0.28 * stripe(ax - half_road + 0.42, 0.05, 0.03) - 0.28 * stripe(ax - half_road - 0.42, 0.05, 0.03));
	light *= 1.0 - in_curb;
	light = max(light, in_curb * glow);
	float in_verge = smoothstep(half_road + 0.45 - fw.x, half_road + 0.45 + fw.x, ax);
	float band = smoothstep(0.35, 0.65, soft(m * vec2(0.5, 0.22)) * 0.7 + soft(m * 1.9) * 0.3 * detail + 0.1);
	vec3 verge = mix(farbe_ein(verge_a), farbe_ein(verge_b), band);
	bool green = verge_a.g > verge_a.r && verge_a.g > verge_a.b;
	vec4 edge_tex = textureGrad(flaechen, vec3(m * 0.62, green ? 8.0 : 4.0), vec2(fw.x * 0.62, 0.0), vec2(0.0, fw.y * 0.62));
	verge *= edge_tex.b * 1.45;
	color = mix(color, verge, in_verge);
	color *= mix(1.0, 0.72 + 0.4 * tex.b, in_curb * (1.0 - in_verge));
	tilt = mix(tilt, edge_tex.rg * 2.0 - 1.0, in_verge);
	grain = mix(mix(grain, 0.5, in_curb), 0.9, in_verge);
	light *= 1.0 - in_verge;
	NORMAL = normalize(NORMAL + (across * tilt.x + along * tilt.y) * mix(0.55, 0.3, in_curb * (1.0 - in_verge)) + across * sign(m.x) * in_curb * (1.0 - in_verge) * clamp((ax - half_road) * 0.9, -0.4, 0.4));
	vec3 high = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 seen = himmel(VIEW, NORMAL, high, grain) * (1.0 - in_verge * 0.7);
	color = mix(pigment(color), color, light);
	ALBEDO = farbe_aus(color);
	EMISSION = farbe_aus(color * light + seen * 0.7);
	ROUGHNESS = 1.0;
}
