shader_type spatial;
// Items aus der Nähe: Aussehen wie toon, dazu die Bewegung der Kleinteile im Vertex-Shader (Rohmodelle: tools/item_modelle.gd).
// CUSTOM0 = Drehpunkt xyz + Art, CUSTOM1 = Tempo, Ausschlag, Versatz, Zusatz.
// Anders als toon_anim hängt nichts vom Ort in der Welt ab, sonst liefe die Bewegung im fahrenden Kart viel zu schnell.
render_mode specular_disabled;

#include "res://shaders/look.gdshaderinc"

uniform float sway = 0.0;
uniform float rim_strength = 0.5;
uniform float detail_strength = 1.0;
// -1: läuft von selbst mit der Uhr. Sonst 0 bis 1: Lunte abgebrannt, Schild zerplatzt, Blitz verloschen.
instance uniform float stand = -1.0;

mat3 turn(int axis, float a) {
	float s = sin(a);
	float c = cos(a);
	if (axis == 0) {
		return mat3(vec3(1, 0, 0), vec3(0, c, s), vec3(0, -s, c));
	}
	if (axis == 1) {
		return mat3(vec3(c, 0, -s), vec3(0, 1, 0), vec3(s, 0, c));
	}
	return mat3(vec3(c, s, 0), vec3(-s, c, 0), vec3(0, 0, 1));
}

float zufall(float n) {
	return fract(sin(mod(n, 977.0) * 12.9898) * 4375.5453);
}

vec3 zufall3(float n) {
	return vec3(zufall(n), zufall(n + 31.7), zufall(n + 73.1)) - 0.5;
}

// Verlauf der Lunte, dieselbe Rechnung steht in tools/item_modelle.gd.
vec3 lunte(float s) {
	return vec3(0.155 + s * 0.17 + sin(s * 5.0) * 0.045, 0.275 + s * 0.24 - s * s * 0.03, sin(s * 4.0) * 0.06);
}

float glut() {
	if (stand >= 0.0) {
		return 1.0 - 0.96 * clamp(stand, 0.0, 1.0);
	}
	float w = fract(TIME * 0.13);
	return 1.0 - 0.84 * (w < 0.95 ? w / 0.95 : (1.0 - w) / 0.05);
}

// Verlauf der Route auf der Karte, Kästchenlänge 1. Auch in tools/item_modelle.gd.
float route(float z) {
	return 0.13 * sin(z * 6.28319) + 0.05 * sin(z * 12.56637 + 1.0);
}

void vertex() {
	LOOK_START
	int kind = int(CUSTOM0.w + 0.5);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// Hat ein Modell keine Angaben zur Bewegung, liefert OpenGL hier (0, 0, 0, 1) statt lauter Nullen.
	if (CUSTOM0 == vec4(0.0, 0.0, 0.0, 1.0) && CUSTOM1 == vec4(0.0, 0.0, 0.0, 1.0)) {
		kind = 0;
	}
#endif
	if (kind > 0) {
		vec3 pivot = CUSTOM0.xyz;
		float amp = CUSTOM1.y;
		float shift = CUSTOM1.z;
		float t = TIME * CUSTOM1.x + shift;
		vec3 p = VERTEX - pivot;
		if (kind <= 3) {
			mat3 m = turn(kind - 1, t);
			p = m * p;
			NORMAL = m * NORMAL;
		} else if (kind <= 6) {
			mat3 m = turn(kind - 4, sin(t) * amp + sin(t * 2.7) * amp * CUSTOM1.w);
			p = m * p;
			NORMAL = m * NORMAL;
		} else if (kind == 7) {
			p.y += sin(t) * amp;
		} else if (kind == 10) {
			p *= 1.0 + sin(t) * amp;
		} else if (kind == 11) { // steigt oder fällt und taucht dabei auf und wieder ab
			float way = fract(t);
			p = p * smoothstep(0.0, 0.2, way) * smoothstep(1.0, 0.8, way) + vec3(0.0, mix(way, way * way, 0.6) * amp, 0.0);
		} else if (kind == 13) { // blinkt
			shine *= smoothstep(-0.2, 0.2, sin(t));
		} else if (kind == 14) { // Karte: wandert unter dem Pfeil durch, dreht sich nach der Route und endet am Rand
			float gone = fract(TIME * CUSTOM1.x);
			p.z += gone;
			p.x -= route(-gone);
			float lean = atan((route(-gone - 0.04) - route(-gone + 0.04)) / 0.08);
			mat3 m = turn(1, lean * 0.8);
			p = m * p;
			NORMAL = m * NORMAL;
			float away = length(p.xz);
			p.xz *= min(1.0, amp / max(away, 0.001));
			p.y *= smoothstep(amp, amp * 0.8, away);
		} else if (kind == 15) { // Lunte: hinter der Glut ist nichts mehr
			float s = shift;
			float f = glut();
			if (s > f) {
				pivot = lunte(f);
				p = vec3(0.0);
			}
			float hot = smoothstep(f - 0.1, f - 0.01, s);
			COLOR.rgb = mix(COLOR.rgb * (1.0 - 0.8 * smoothstep(f - 0.3, f - 0.1, s)), vec3(1.0, 0.25, 0.02), hot);
			shine = max(shine, hot);
		} else if (kind == 16) { // Funkenstern an der Glut, zuckt
			float beat = floor(TIME * 22.0 + shift);
			mat3 m = turn(2, zufall(beat + shift) * 6.283) * turn(0, zufall(beat + 9.0) * 6.283);
			p = m * p * (0.55 + 0.75 * zufall(beat + 5.0 + shift));
			pivot = lunte(glut());
		} else if (kind == 26) { // Funken, die von der Glut wegspringen und fallen
			float round_ = floor(t);
			float way = fract(t);
			vec3 out_ = normalize(zufall3(round_ + shift * 7.0) + vec3(0.1, 0.35, 0.0));
			p = p * (1.0 - way) + out_ * amp * way - vec3(0.0, 0.3 * way * way, 0.0);
			pivot = lunte(glut());
		} else if (kind == 17) { // Flamme: Zusatz 0 längs +z, 1 längs -y
			float d = CUSTOM1.w > 0.5 ? -p.y : p.z;
			float beat = TIME * CUSTOM1.x;
			float push = 1.0 + amp * (0.45 * sin(beat + shift) + 0.35 * sin(beat * 1.73 + shift * 2.0) + 0.2 * sin(beat * 3.1));
			vec2 wag = vec2(sin(beat * 0.9 - d * 7.0 + shift * 3.0), cos(beat * 0.77 - d * 5.5 + shift * 5.0)) * amp * d * 0.32;
			if (CUSTOM1.w > 0.5) {
				p = vec3(p.x + wag.x, p.y * push, p.z + wag.y);
			} else {
				p = vec3(p.x + wag.x, p.y + wag.y, p.z * push);
			}
		} else if (kind == 18) { // Funkenbogen: springt mehrmals je Sekunde um. Versatz = Nummer * 10 + Ort 0..1
			float number = floor(shift / 10.0);
			float s = shift - number * 10.0;
			float beat = floor(TIME * CUSTOM1.x + number * 0.37);
			float since = fract(TIME * CUSTOM1.x + number * 0.37);
			float on = CUSTOM1.w > 0.5 ? 1.0 : step(0.3, zufall(beat + number * 17.0));
			float thin = on * (1.0 - 0.6 * since);
			if (stand >= 0.0) {
				thin = (1.0 - stand) * (0.6 + 0.6 * zufall(beat));
			}
			pivot += zufall3(beat * 3.0 + number * 11.0 + floor(s * 40.0 + 0.5) * 1.7) * amp * 2.0 * smoothstep(0.0, 0.15, s) * smoothstep(1.0, 0.85, s) * min(on + CUSTOM1.w, 1.0);
			p *= thin;
		} else if (kind == 19) { // Brodeln, Zusatz = Stärke des Wetterleuchtens
			float beat = TIME * CUSTOM1.x;
			VERTEX += NORMAL * amp * (sin(beat + p.x * 9.0 + shift) + sin(beat * 1.37 + p.y * 11.0 + p.z * 8.0 + shift * 2.0));
			p = VERTEX - pivot;
			if (CUSTOM1.w > 0.0) {
				float round_ = floor(TIME * 1.7);
				float since = fract(TIME * 1.7);
				float flash = step(0.25, zufall(round_)) * (exp(-since * 9.0) + 0.7 * exp(-abs(since - 0.22) * 26.0));
				vec3 from = zufall3(round_ + 3.0) * vec3(0.9, 0.35, 0.4) + vec3(0.0, 0.1, 0.0);
				vec3 gap = VERTEX - from;
				float near = exp(-dot(gap, gap) * 9.0) * flash * CUSTOM1.w;
				COLOR.rgb = mix(COLOR.rgb, vec3(0.72, 0.68, 1.0), min(near * 1.2, 1.0));
				shine = max(shine, min(near, 0.9));
			}
		} else if (kind == 20) { // Schimmer läuft den Bogen entlang
			float a = atan(p.y, p.x);
			float wave = 0.5 + 0.5 * sin(a * 3.0 - t);
			float glint = pow(0.5 + 0.5 * sin(a * 5.0 + t * 1.6), 10.0);
			COLOR.rgb = mix(COLOR.rgb * (0.85 + 0.4 * wave), vec3(1.0), glint * amp);
			shine = max(shine, 0.15 + 0.2 * glint);
		} else if (kind == 21) { // Flüssigkeit schwappt, auf der Haut schillert ein Film
			vec2 lean = vec2(sin(t), cos(t * 0.83)) * amp;
			float r = length(p.xz);
			p.y += dot(p.xz, lean) + sin(t * 2.7 - r * 22.0) * amp * 0.05 * smoothstep(0.0, 0.1, r);
			NORMAL = normalize(vec3(-lean.x, 1.0, -lean.y) + vec3(p.x, 0.0, p.z) * cos(t * 2.7 - r * 22.0) * amp * 3.0);
			vec3 film = 0.5 + 0.5 * cos(vec3(0.0, 2.1, 4.2) + p.x * 13.0 + sin(p.z * 9.0 + t) * 2.0 + t * 0.6);
			COLOR.rgb += film * film * CUSTOM1.w;
		} else if (kind == 22) { // Zelle der Schutzhülle: eine Welle läuft hindurch, beim Platzen fliegt sie davon
			vec3 out_ = normalize(pivot);
			if (stand >= 0.0) {
				float go = 1.0 - (1.0 - stand) * (1.0 - stand);
				float own = zufall(floor(pivot.x * 40.0) + floor(pivot.y * 40.0) * 3.0 + floor(pivot.z * 40.0) * 7.0);
				mat3 m = turn(int(own * 2.99), go * (3.0 + own * 5.0));
				p = m * p * (1.0 - stand) * 1.15;
				NORMAL = m * NORMAL;
				pivot += out_ * go * (0.35 + 0.6 * own) * length(pivot) - vec3(0.0, 0.35 * stand * stand, 0.0);
				COLOR.rgb = mix(vec3(1.0), COLOR.rgb, smoothstep(0.0, 0.35, stand));
			} else {
				float wave = pow(0.5 + 0.5 * sin(dot(out_, vec3(0.5, 1.0, 0.3)) * 4.0 - TIME * 3.2), 5.0);
				p += out_ * wave * amp;
				COLOR.rgb = mix(COLOR.rgb * 0.8, vec3(0.6, 0.95, 1.0), wave * 0.8);
			}
		} else if (kind == 27) { // Zucken: blitzt auf und wird wieder klein
			float beat = floor(TIME * CUSTOM1.x + shift);
			float since = fract(TIME * CUSTOM1.x + shift);
			float hit = step(0.4, zufall(beat + shift * 13.0)) * exp(-since * 3.5);
			p *= CUSTOM1.w + amp * hit + 0.05 * sin(TIME * 41.0 + shift);
		} else if (kind == 28) { // Federdraht: bleibt rund, auch wenn der Knoten längs z gestreckt ist
			float pull = length(MODEL_MATRIX[2].xyz) / max(length(MODEL_MATRIX[0].xyz), 0.0001);
			vec3 out_ = normalize(vec3(pivot.xy, 0.0));
			vec3 along = normalize(vec3(-pivot.y * CUSTOM1.x, pivot.x * CUSTOM1.x, -pull));
			vec3 n = out_ * cos(shift) + cross(along, out_) * sin(shift);
			p = vec3(n.xy, n.z / pull) * amp;
			NORMAL = vec3(n.xy, n.z * pull);
		}
		VERTEX = p + pivot;
	}
}

#include "res://shaders/look_light.gdshaderinc"
