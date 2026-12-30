shader_type sky;

#include "res://shaders/farbe.gdshaderinc"
// Verlauf, Sonne, gemalte Wolkenbänke und je nach style mehr:
// 0 klar, 1 Abendrot mit Strahlen, 2 Polarlicht, 3 Galaxie, 4 unter Wasser, 5 Höhle, 6 Zimmer, 7 Mondnacht
uniform vec3 top : source_color;
uniform vec3 horizon : source_color;
uniform vec3 bottom : source_color;
uniform vec3 sun : source_color;
uniform float sun_size = 0.032;
uniform float stars = 0.0;
uniform vec3 nebula : source_color = vec3(0.0);
uniform int style = 0;
uniform float cirrus = 0.0;
uniform vec3 cirrus_color : source_color = vec3(1.0);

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

// Vier Lagen Rauschen, gegeneinander gedreht.
float wolke(vec2 q) {
	float n = soft(q) * 0.5;
	q = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * q * 2.03;
	n += soft(q) * 0.27;
	q = mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * q * 2.11;
	n += soft(q) * 0.15;
	return n + soft(q * 2.3) * 0.08;
}

void sky() {
	vec3 d = EYEDIR;
	vec3 color = mix(farbe_ein(horizon), farbe_ein(top), pow(clamp(d.y, 0.0, 1.0), 0.55));
	color = mix(color, farbe_ein(bottom), smoothstep(0.0, -0.25, d.y));
	if (stars > 0.0) {
		float cloud = sin(d.x * 3.0 + sin(d.y * 4.0) * 1.5) * sin(d.z * 3.4 + sin(d.x * 2.7) * 1.8);
		color += farbe_ein(nebula) * smoothstep(-0.1, 0.9, cloud);
		vec3 g = d * 70.0;
		vec3 cell = floor(g);
		float seed = fract(sin(dot(cell, vec3(12.98, 78.23, 37.71))) * 4375.5);
		float dist = length(fract(g) - 0.5);
		float twinkle = 0.7 + 0.3 * sin(TIME * 2.0 + seed * 900.0);
		color += vec3(stars) * step(0.985, seed) * smoothstep(0.3, 0.05, dist) * twinkle;
	}
	vec2 flat_ = d.xz / (abs(d.y) + 0.18);
	if (style == 1 && LIGHT0_ENABLED) { // Strahlenkranz
		vec3 side = normalize(cross(LIGHT0_DIRECTION, vec3(0, 1, 0)));
		vec3 high = cross(side, LIGHT0_DIRECTION);
		float a = atan(dot(d, high), dot(d, side));
		float ray = smoothstep(0.35, 0.65, abs(sin(a * 9.0 + TIME * 0.05)));
		color = mix(color, farbe_ein(sun), ray * 0.05 * smoothstep(-0.2, 0.9, dot(d, LIGHT0_DIRECTION)));
	} else if (style == 2 && d.y > 0.0) { // Vorhänge aus Licht
		for (int k = 0; k < 2; k++) {
			float f = float(k);
			float x = flat_.x * (0.7 + f * 0.4) + f * 3.0 + sin(flat_.y * 0.9 + TIME * 0.12) * 0.7;
			float band = exp(-pow((flat_.y + sin(x * 1.3 + TIME * 0.1) * 0.8 - 1.2 + f * 2.6) * 1.1, 2.0));
			float fold = 0.55 + 0.45 * sin(x * 9.0 + TIME * 0.6 + sin(x * 3.0) * 2.0);
			color += mix(farbe_ein(nebula), farbe_ein(cirrus_color), f) * band * fold * smoothstep(0.02, 0.25, d.y) * 0.9;
		}
	} else if (style == 3) { // Milchstraße mit Spirale
		float r = length(d.xz / (d.y + 1.25));
		float a = atan(d.z, d.x);
		float arm = 0.5 + 0.5 * sin(a * 2.0 + log(r + 0.05) * 5.0 - TIME * 0.03);
		color += farbe_ein(nebula) * smoothstep(0.35, 1.0, arm) * smoothstep(1.3, 0.1, r) * 0.9;
		color += farbe_ein(cirrus_color) * exp(-r * 6.0) * 0.8;
	} else if (style == 4) { // Lichtschäfte von oben
		float a = atan(d.z, d.x);
		float ray = smoothstep(0.2, 1.0, sin(a * 11.0 + sin(TIME * 0.3 + a * 3.0)) * sin(a * 5.0 - TIME * 0.2));
		color += farbe_ein(cirrus_color) * ray * smoothstep(-0.1, 0.8, d.y) * 0.35;
	} else if (style == 7) { // großer Mond
		vec3 at = normalize(vec3(-0.55, 0.42, -0.72));
		float a = acos(clamp(dot(d, at), -1.0, 1.0));
		float disc = 1.0 - smoothstep(0.12, 0.125, a);
		float spots = smoothstep(0.55, 0.7, soft(d.xy * 26.0));
		color = mix(color, farbe_ein(cirrus_color) * (1.0 - spots * 0.16), disc);
		color += farbe_ein(cirrus_color) * 0.3 * exp(-max(a - 0.12, 0.0) * 9.0) * (1.0 - disc);
	}
	vec3 to_sun = LIGHT0_ENABLED ? LIGHT0_DIRECTION : vec3(0.3, 0.8, 0.3);
	float near_sun = clamp(dot(d, to_sun), 0.0, 1.0);
	if (style == 0 || style == 1) { // Dunst zur Sonne hin
		color += farbe_ein(sun) * 0.16 * pow(near_sun, 6.0) * (1.0 - clamp(d.y, 0.0, 1.0));
	}
	if (cirrus > 0.0 && d.y > 0.0) { // Haufenwolken mit Licht- und Schattenseite, darüber Schleier
		vec2 q = d.xz / (d.y + 0.12) * 0.85 + TIME * 0.004;
		float veil = wolke(q * vec2(0.45, 1.3) + 7.0);
		color = mix(color, farbe_ein(cirrus_color), smoothstep(0.5, 0.85, veil) * 0.4 * cirrus * smoothstep(0.0, 0.25, d.y));
		float n = wolke(q);
		float limit = 0.62 - cirrus * 0.16;
		float body = smoothstep(limit, limit + 0.13, n);
		float shade = clamp((n - wolke(q + to_sun.xz * 0.22)) * 3.2 + 0.55, 0.0, 1.0);
		vec3 dim = mix(farbe_ein(top), farbe_ein(horizon), 0.55) * 0.62 + farbe_ein(cirrus_color) * 0.16;
		vec3 puff = mix(dim, farbe_ein(cirrus_color) * 1.02, shade * (1.15 - 0.45 * smoothstep(limit + 0.1, limit + 0.35, n)));
		puff += farbe_ein(sun) * pow(near_sun, 10.0) * (1.0 - body) * 0.5;
		color = mix(color, puff, body * smoothstep(0.015, 0.16, d.y) * 0.95);
	}
	if (LIGHT0_ENABLED && style != 5 && style != 6 && style != 7) {
		float a = acos(clamp(dot(d, LIGHT0_DIRECTION), -1.0, 1.0));
		color = mix(color, farbe_ein(sun), 1.0 - smoothstep(sun_size, sun_size * 1.15, a));
		color += farbe_ein(sun) * (0.2 * exp(-a * 5.0) + 0.5 * exp(-a * 26.0));
	}
	COLOR = farbe_aus(color);
}
