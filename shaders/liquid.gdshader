shader_type spatial;
// Wasser, Lava, Schokolade, Wolkenmeer: deckend und ohne Licht, deshalb billig.
// Von unten gesehen (beim Tauchen) schimmert die Fläche hell. Bei Bändern mit shore = 1 ist UV.x der Abstand zum Ufer in Metern.
// style: 0 Wasser mit Lichtnetz und Himmelsspiegelung, 1 Lava mit Krusten, 2 Wolkenmeer, 3 spiegelndes Eis
render_mode unshaded, cull_disabled;

uniform vec3 deep : source_color;
uniform vec3 bright : source_color;
uniform vec3 foam : source_color;
uniform float speed = 1.0;
uniform vec3 sky : source_color = vec3(0.8, 0.93, 1.0);
uniform float shore = 0.0;
uniform int style = 0;
varying vec2 p;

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
		vec2 q = p * 1.1 + vec2(sin(p.y * 0.7 + t * 0.3), cos(p.x * 0.6 - t * 0.25)) * 0.7;
		float n = soft(q) * 0.65 + soft(q * 2.7 + 3.0) * 0.35;
		float crust = smoothstep(0.5, 0.5 + 0.05 + aa * 0.3, n);
		float rim = 1.0 - smoothstep(0.0, 0.05 + aa * 0.3, abs(n - 0.5));
		color = mix(mix(bright, foam, smoothstep(0.35, 0.12, n)), deep * 0.35, crust * fade);
		color = mix(color, foam, rim * fade * 0.8);
	} else if (style == 2) { // Wolken von oben
		float n = soft(p * 0.5 + t * 0.04) * 0.55 + soft(p * 1.4 - t * 0.03) * 0.3 + soft(p * 3.3) * 0.15;
		color = mix(deep, bright, smoothstep(0.25, 0.55, n));
		color = mix(color, foam, smoothstep(0.52, 0.72, n));
	} else if (style == 3) { // glattes Eis mit hellen Bruchlinien
		vec2 q = p * 0.7 + vec2(soft(p * 1.3), soft(p * 1.3 + 5.0)) * 0.9;
		float line = min(abs(fract(q.x + 0.5) - 0.5), abs(fract(q.y * 0.8 + q.x * 0.3 + 0.5) - 0.5));
		color = mix(deep, bright, soft(p * 0.8) * 0.8);
		color = mix(color, foam, (1.0 - smoothstep(0.008, 0.025 + aa * 0.12, line)) * fade * 0.85);
	} else { // zwei Wellenmuster, wo sie sich treffen, liegt das Lichtnetz
		float a = soft(p * 0.9 + vec2(t * 0.05, t * 0.035));
		float b = soft(p * 1.7 - vec2(t * 0.045, -t * 0.06));
		float net = 1.0 - smoothstep(0.02, 0.07 + aa * 0.3, abs(a - b));
		float flat_ = 1.0 - clamp(dot(normalize(VIEW), normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz)), 0.0, 1.0);
		color = mix(deep, bright, clamp(a * 0.9 + b * 0.5 - 0.15 + w * 0.05 * fade, 0.0, 1.0));
		color = mix(color, sky, pow(flat_, 3.0) * 0.5);
		color = mix(color, foam, net * fade * 0.42);
		color = mix(color, foam, smoothstep(0.68, 0.8, a * b * 1.9) * 0.5 * fade);
	}
	if (shore > 0.5) {
		float edge = 1.0 - smoothstep(2.3, 2.9 + aa, UV.x + 0.5 * sin(UV.y * 0.7 + t * 1.3) + 0.35 * sin(UV.y * 1.9 - t));
		color = mix(color, foam, edge * 0.85);
	}
	if (!FRONT_FACING) { // Blick von unten: heller Schimmer mit Wellenlinien
		float c = soft(p * 2.1 + vec2(t * 0.09, -t * 0.07));
		float d = soft(p * 3.7 - vec2(t * 0.08, t * 0.05));
		color = mix(bright, foam, 0.25 + 0.75 * smoothstep(0.12, 0.0, abs(c - d)));
	}
	ALBEDO = color;
}
