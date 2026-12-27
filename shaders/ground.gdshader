shader_type spatial;
// Gelände: Farbe aus dem Mesh plus gerechnetes Muster je Landschaft.
// style: 0 Wiese, 1 Sandrippeln, 2 Schnee, 3 rissiger Boden, 4 Meeresgrund mit Lichtnetz, 5 Mond,
// 6 Dielen, 7 Tischdecke, 8 Laub, 9 Pflaster/Beton, 10 Moos und Wurzeln
render_mode diffuse_lambert_wrap, specular_disabled;

uniform float patches = 0.1;
uniform int style = 0;
uniform vec3 accent : source_color = vec3(1.0);
uniform vec3 rock : source_color = vec3(0.45, 0.42, 0.48);
global uniform float road_blur;
varying vec3 world;
varying vec3 up;

float hash(vec2 c) {
	return fract(sin(dot(c, vec2(12.9898, 78.233))) * 43.7585);
}

global uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;

// Weiches Rauschen aus shaders/noise.res. Die Verkleinerungsstufen glätten es in der Ferne von selbst.
float soft(vec2 p) {
	vec2 i = floor(p);
	vec2 f = p - i;
	return texture(noise_map, (i + f * f * (3.0 - 2.0 * f) + 0.5) / 256.0).r;
}

float near_int(float x) {
	return abs(fract(x + 0.5) - 0.5);
}

void vertex() {
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	up = NORMAL;
}

void fragment() {
	vec2 p = world.xz;
	float aa = max(max(fwidth(p.x), fwidth(p.y)) + 0.0001, road_blur);
	float near = 1.0 - smoothstep(0.1, 0.5, aa);
	float mid = 1.0 - smoothstep(0.6, 2.5, aa);
	vec3 color = COLOR.rgb;
	float light = 0.0;
	float big = soft(p * 0.06) * 0.6 + soft(p * 0.17) * 0.4;
	color *= 1.0 + (smoothstep(0.42, 0.6, big) - 0.5) * patches * 1.4;

	if (style == 0) { // Halme und Blümchen
		vec2 c = floor(p * vec2(5.0, 2.2));
		color *= 1.0 + (hash(c) - 0.5) * 0.2 * near;
		vec2 d = floor(p * 0.9);
		float bloom = 1.0 - smoothstep(0.07, 0.11, length(fract(p * 0.9) - 0.5 - (vec2(hash(d), hash(d + 4.0)) - 0.5) * 0.6));
		color = mix(color, accent, bloom * step(0.9, hash(d + 8.0)) * (1.0 - smoothstep(0.05, 0.2, aa)));
	} else if (style == 1) { // Windrippeln
		float w = sin(p.x * 1.1 + p.y * 2.3 + soft(p * 0.25) * 7.0);
		color *= 1.0 + 0.09 * w * mid;
		color *= 1.0 + 0.05 * sin(p.x * 0.2 - p.y * 0.13 + soft(p * 0.05) * 5.0);
	} else if (style == 2) { // Schnee glitzert, blaue Mulden
		color = mix(color, color * vec3(0.72, 0.84, 1.0), smoothstep(0.45, 0.75, soft(p * 0.11 + 5.0)) * 0.7);
		vec2 c = floor(p * 6.0);
		light = step(0.985, hash(c)) * near * (0.5 + 0.5 * sin(TIME * 2.0 + hash(c + 1.0) * 60.0));
	} else if (style == 3) { // Risse, auf Wunsch glühend
		vec2 q = p * 0.16 + vec2(soft(p * 0.3), soft(p * 0.3 + 7.0)) * 0.9;
		float crack = 1.0 - smoothstep(0.015, 0.05 + aa * 0.12, min(near_int(q.x + q.y * 0.3), near_int(q.y - q.x * 0.4)));
		color *= 1.0 + (hash(floor(q)) - 0.5) * 0.16;
		float hot = smoothstep(0.5, 0.75, soft(p * 0.035 + 2.0));
		color = mix(color, mix(color * 0.55, accent, hot), crack * mid);
		light = crack * hot * mid * (0.7 + 0.3 * sin(TIME * 1.5 + p.x * 0.2));
	} else if (style == 4) { // tanzendes Lichtnetz
		vec2 q = p * 0.45;
		float t = TIME * 0.5;
		float net = abs(sin(q.x + sin(q.y * 1.3 + t) * 1.2) + sin(q.y * 1.1 - t * 0.8 + sin(q.x * 1.2 + t * 0.6) * 1.3));
		float line = pow(1.0 - clamp(net * 0.75, 0.0, 1.0), 4.0);
		color = mix(color, accent, line * 0.45 * mid);
		color *= 1.0 + 0.06 * sin(p.x * 2.2 + soft(p * 0.4) * 5.0) * near;
	} else if (style == 5) { // Krater
		vec2 c = floor(p / 13.0);
		float size = 1.6 + hash(c + 2.0) * 3.2;
		float d = length(fract(p / 13.0) * 13.0 - 6.5 - (vec2(hash(c), hash(c + 5.0)) - 0.5) * 5.0);
		float there = step(0.45, hash(c + 9.0));
		color *= 1.0 - 0.3 * (1.0 - smoothstep(size * 0.75, size, d)) * there;
		color = mix(color, accent, (1.0 - smoothstep(0.0, 0.45, abs(d - size))) * there * 0.6);
		color *= 1.0 + (soft(p * 1.8) - 0.5) * 0.16 * mid;
	} else if (style == 6) { // Dielenboden
		vec2 q = p / vec2(5.0, 34.0);
		float row = floor(q.x);
		q.y += hash(vec2(row, 1.0));
		vec2 c = vec2(row, floor(q.y));
		color *= 0.86 + 0.28 * hash(c);
		color *= 1.0 + 0.06 * sin(p.x * 4.0 + sin(p.y * 0.16 + hash(c) * 20.0) * 4.0) * mid;
		float gap = min(near_int(q.x) * 5.0, near_int(q.y) * 34.0);
		color *= 1.0 - 0.55 * (1.0 - smoothstep(0.05, 0.12 + aa, gap)) * mid;
	} else if (style == 7) { // Karodecke
		vec2 c = step(0.5, fract(p / 18.0));
		color = mix(color, accent, (c.x + c.y) * 0.5);
		color *= 1.0 + 0.07 * (step(0.5, fract((p.x + p.y) * 1.2)) - 0.5) * near;
	} else if (style == 8) { // Laubteppich
		for (int k = 0; k < 2; k++) {
			vec2 q = p * (1.5 + float(k) * 0.55) + float(k) * 3.7;
			vec2 c = floor(q);
			float a = hash(c + 3.0) * 6.28;
			vec2 f = fract(q) - 0.5 - (vec2(hash(c), hash(c + 5.0)) - 0.5) * 0.35;
			f = vec2(f.x * cos(a) - f.y * sin(a), f.x * sin(a) + f.y * cos(a));
			float leaf = 1.0 - smoothstep(0.24, 0.29, abs(f.x) * 1.9 + abs(f.y) * 0.95);
			float h = hash(c + 8.0);
			vec3 tint = h < 0.33 ? vec3(0.72, 0.13, 0.03) : (h < 0.66 ? vec3(0.9, 0.36, 0.03) : vec3(0.85, 0.6, 0.06));
			color = mix(color, tint, leaf * step(0.35, hash(c + 12.0)) * (1.0 - smoothstep(0.08, 0.3, aa)) * 0.85);
		}
		color = mix(color, vec3(0.8, 0.36, 0.05), smoothstep(0.08, 0.3, aa) * 0.3);
	} else if (style == 9) { // Betonplatten
		vec2 q = p / 7.0;
		color *= 0.93 + 0.14 * hash(floor(q));
		float gap = min(near_int(q.x), near_int(q.y)) * 7.0;
		color *= 1.0 - 0.4 * (1.0 - smoothstep(0.06, 0.14 + aa, gap)) * mid;
		color *= 1.0 - 0.18 * smoothstep(0.62, 0.8, soft(p * 0.3 + 11.0)) * mid;
	} else if (style == 10) { // Moospolster
		float n = soft(p * 0.8) * 0.6 + soft(p * 2.7) * 0.4;
		color = mix(color, accent, smoothstep(0.5, 0.68, n) * 0.4 * mid);
		color *= 1.0 + (hash(floor(p * 7.0)) - 0.5) * 0.16 * near;
	}
	// Steile Hänge zeigen Fels mit Schichten.
	if (style < 6 || style == 8 || style == 10) {
		float steep = 1.0 - smoothstep(0.52, 0.74, up.y + (soft(p * 0.2) - 0.5) * 0.3);
		float layer = 0.84 + 0.22 * smoothstep(0.42, 0.58, soft(vec2(world.y * 0.55 + soft(p * 0.07) * 3.0, (p.x + p.y) * 0.03))) + 0.14 * (soft(vec2(world.y * 1.4, (p.x + p.y) * 0.3)) - 0.5);
		color = mix(color, rock * layer, steep);
		light *= 1.0 - steep;
	}
	ALBEDO = color;
	EMISSION = accent * light;
	ROUGHNESS = 1.0;
}
