shader_type spatial;
// Wasser, Lava, Schokolade, Wolkenmeer: deckend und ohne Licht, deshalb billig.
// Von unten gesehen (beim Tauchen) schimmert die Fläche hell. Bei Bändern mit shore = 1 ist UV.x der Abstand zum Ufer in Metern.
// style: 0 Wasser mit Lichtnetz und Himmelsspiegelung, 1 Lava mit Krusten, 2 Wolkenmeer, 3 spiegelndes Eis
render_mode unshaded, cull_disabled;

#include "res://shaders/farbe.gdshaderinc"

global uniform sampler2DArray flaechen : repeat_enable, filter_linear_mipmap;
global uniform vec4 himmel_oben : source_color;
global uniform vec4 himmel_rand : source_color;
global uniform vec3 sonne; // Richtung zur Sonne

uniform vec3 deep : source_color;
uniform vec3 bright : source_color;
uniform vec3 foam : source_color;
uniform float speed = 1.0;
uniform vec3 sky : source_color = vec3(0.8, 0.93, 1.0);
uniform float shore = 0.0;
uniform int style = 0;
varying vec2 p;

// Richtung der Wellen und ihre Dichte
const vec3 WAVES[6] = { vec3(0.94, 0.34, 6.1), vec3(-0.42, 0.91, 10.3), vec3(0.71, -0.70, 16.0), vec3(0.17, 0.98, 25.0), vec3(-0.89, -0.45, 38.0), vec3(0.55, 0.83, 57.0) };

float hash(vec2 c) {
	return fract(sin(dot(c, vec2(12.9898, 78.233))) * 43.7585);
}

global uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;

// Weiches Rauschen aus shaders/noise.res. Die Verkleinerungsstufen glätten es in der Ferne von selbst.
float soft(vec2 q) {
	vec2 i = floor(q);
	vec2 f = q - i;
	return texture(noise_map, (i + f * f * (3.0 - 2.0 * f) + 0.5) / 256.0).r;
}

void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz * 0.16;
}

void fragment() {
	float t = TIME * speed;
	float w = sin(p.x + t * 0.6 + sin(p.y * 1.3 + t * 0.4) * 1.5) + sin(p.y * 1.1 - t * 0.5 + sin(p.x * 0.9) * 1.4);
	float aa = fwidth(w) + 0.02;
	float fade = 1.0 - smoothstep(0.3, 1.2, aa);
	vec3 color;
	if (style == 1) { // Krustenschollen treiben auf der Glut
		vec2 drift_ = vec2(sin(p.y * 0.7 + t * 0.3), cos(p.x * 0.6 - t * 0.25)) * 0.25 + vec2(t * 0.05, t * 0.03);
		vec2 q = p + drift_;
		float n = soft(q * 1.1) * 0.6 + soft(q * 2.9 + 3.0) * 0.3 + soft(q * 7.0 + 8.0) * 0.1;
		vec4 rock = texture(flaechen, vec3(q * 1.5, 14.0));
		vec4 grit = texture(flaechen, vec3(q.yx * 2.1, 1.0));
		float crust = smoothstep(0.42, 0.56 + aa * 0.2, n); // 0 offene Glut, 1 erkaltete Scholle
		float heat = clamp((0.62 - n) * 3.2, 0.0, 1.0);
		float crack = smoothstep(0.74, 0.3, rock.b) * (0.35 + 0.65 * heat + 0.25 * sin(t * 1.3 + p.x * 2.0 + p.y));
		// Fließende Glut: heller in der Strömungsmitte, mit feinen Schlieren.
		float flow = soft(vec2(q.x * 2.2 + soft(q * 3.0) * 2.0, q.y * 6.0 - t * 0.5));
		vec3 molten = mix(farbe_ein(bright), farbe_ein(foam), smoothstep(0.35, 0.8, flow + (0.4 - n) * 1.6));
		molten = mix(molten, farbe_ein(deep), smoothstep(0.45, 0.2, flow) * 0.55);
		vec3 shell = mix(vec3(dot(farbe_ein(deep), vec3(0.3))), farbe_ein(deep), 0.35) * (0.12 + 0.3 * grit.b * rock.b) + farbe_ein(deep) * heat * heat * 0.6;
		shell = mix(shell, mix(farbe_ein(bright), farbe_ein(foam), heat), clamp(crack, 0.0, 1.0));
		color = mix(molten, shell, crust);
		color = mix(color, mix(farbe_ein(bright), farbe_ein(foam), 0.5), (1.0 - smoothstep(0.0, 0.035 + aa * 0.2, abs(n - 0.47))) * 0.7);
	} else if (style == 2) { // Wolken von oben
		// Zweimal gelesen, einmal zur Sonne hin versetzt: der Unterschied zeigt, welche Seite der Ballen im Licht liegt.
		vec2 q = p + (vec2(soft(p * 0.9 + t * 0.02), soft(p * 0.9 + 5.0)) - 0.5) * 0.7;
		vec2 off = normalize(vec2(0.8, 0.6)) * 0.12;
		float n = soft(q * 1.1 + t * 0.03) * 0.6 + soft(q * 3.1 - t * 0.03) * 0.28 + soft(q * 7.3 + t * 0.02) * 0.12 * fade;
		float m = soft((q + off) * 1.1 + t * 0.03) * 0.6 + soft((q + off) * 3.1 - t * 0.03) * 0.28 + soft((q + off) * 7.3 + t * 0.02) * 0.12 * fade;
		color = mix(farbe_ein(deep) * 0.86, farbe_ein(bright), smoothstep(0.28, 0.52, n));
		color = mix(color, farbe_ein(foam), smoothstep(0.46, 0.74, n));
		color *= clamp(1.0 + (n - m) * 2.4, 0.72, 1.16);
		if (deep.g < 0.12) { // Sternennebel: feiner Staub und funkelnde Sterne
			color = mix(color, farbe_ein(bright) * (0.55 + soft(q * 19.0)), 0.3 * fade);
			vec2 cell = floor(p * 5.0);
			vec2 spot = fract(p * 5.0) - 0.5 - (vec2(hash(cell), hash(cell + 3.0)) - 0.5) * 0.7;
			float size = 0.03 + 0.05 * hash(cell + 7.0);
			float star = max(0.0, 1.0 - length(spot) / size) + max(0.0, 1.0 - abs(spot.x * spot.y) * 2600.0) * max(0.0, 1.0 - length(spot) / (size * 3.5));
			color += vec3(1.0, 0.95, 0.85) * star * step(0.55, hash(cell + 9.0)) * (0.6 + 0.4 * sin(TIME * 3.0 + hash(cell) * 40.0)) * fade;
		}
	} else if (style == 3) { // glattes Eis mit hellen Bruchlinien
		vec2 q = p + (vec2(soft(p * 1.1), soft(p * 1.1 + 5.0)) - 0.5) * 0.5;
		float big = texture(flaechen, vec3(q * 0.3, 14.0)).b;
		float small = texture(flaechen, vec3(q.yx * 0.8 + 0.3, 14.0)).b;
		color = mix(farbe_ein(deep), farbe_ein(bright), soft(p * 0.8) * 0.8);
		color *= 0.86 + 0.28 * smoothstep(0.25, 0.7, soft(p * 0.3 + 4.0));
		float line = max(smoothstep(0.31, 0.15, big), smoothstep(0.3, 0.14, small) * 0.4 * step(0.5, soft(p * 0.6 + 2.0)));
		color = mix(color, farbe_ein(foam), line * fade * 0.8);
	} else { // Wasser: Wellen kippen die Spiegelung, unten schimmert die Tiefe durch
		// Sechs Wellenzüge, jeder verschwindet, sobald er feiner als ein Bildpunkt wird. Das Rauschen verbiegt die Kämme.
		float a = soft(p * 0.35 + 3.0);
		vec2 q = p + (vec2(soft(p * 0.8 + t * 0.05), soft(p * 0.8 + 7.0 - t * 0.04)) - 0.5) * 0.8;
		float far = length(fwidth(p));
		vec2 tilt = vec2(0.0);
		float crest = 0.0;
		for (int i = 0; i < 6; i++) {
			float k = WAVES[i].z;
			float angle = dot(q, WAVES[i].xy) * k + t * sqrt(k) * 0.75;
			float seen_ = 1.0 - smoothstep(0.6, 2.2, far * k);
			tilt += WAVES[i].xy * cos(angle) * 0.06 * seen_;
			crest += sin(angle) * seen_;
		}
		vec4 two = texture(flaechen, vec3(q.yx * 1.6 + vec2(-t * 0.02, t * 0.017), 4.0));
		tilt += (two.rg * 2.0 - 1.0) * 0.16 * fade;
		vec3 n = normalize(vec3(tilt.x, 1.0, tilt.y));
		vec3 eye = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
		float edge = 1.0 - clamp(dot(n, eye), 0.0, 1.0);
		float edge2 = edge * edge;
		float mirror = 0.03 + 0.8 * edge2 * edge2 * edge;
		vec3 back = reflect(-eye, n);
		vec3 seen = mix(farbe_ein(himmel_rand.rgb), farbe_ein(himmel_oben.rgb), clamp(back.y * 1.4, 0.0, 1.0));
		// Wellenflanken zum Betrachter hin zeigen die Tiefe, die Kämme lassen Licht durch.
		color = mix(farbe_ein(deep) * 0.62, farbe_ein(bright) * 0.8, clamp(0.2 + a * 0.45 + crest * 0.07, 0.0, 1.0));
		// Lichtnetz auf dem Grund, nur in Ufernähe und von oben deutlich.
		float net = 1.0 - smoothstep(0.0, 0.09 + aa * 0.3, abs(soft(p * 1.9 + tilt + t * 0.05) - soft(p * 2.3 - tilt - t * 0.05)));
		color += farbe_ein(bright) * net * 0.16 * fade * (1.0 - edge);
		color = mix(color, seen, mirror);
		color += vec3(1.0, 0.95, 0.85) * pow(clamp(dot(back, sonne), 0.0, 1.0), 220.0) * 2.5;
		color = mix(color, farbe_ein(foam), smoothstep(3.2, 4.6, crest + (two.b - 0.7) * 5.0) * 0.3 * fade);
	}
	if (shore > 0.5) {
		float edge = 1.0 - smoothstep(2.3, 2.9 + aa, UV.x + 0.5 * sin(UV.y * 0.7 + t * 1.3) + 0.35 * sin(UV.y * 1.9 - t));
		color = mix(color, farbe_ein(foam), edge * (0.35 + 0.5 * smoothstep(0.35, 0.6, soft(p * 7.0 + t * 0.1))));
	}
	if (!FRONT_FACING) { // Blick von unten: heller Schimmer mit Wellenlinien
		float c = soft(p * 2.1 + vec2(t * 0.09, -t * 0.07));
		float d = soft(p * 3.7 - vec2(t * 0.08, t * 0.05));
		color = mix(farbe_ein(bright), farbe_ein(foam), 0.25 + 0.75 * smoothstep(0.12, 0.0, abs(c - d)));
	}
	ALBEDO = farbe_aus(color);
}
