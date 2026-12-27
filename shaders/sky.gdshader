shader_type sky;
// Verlauf, Sonne, gemalte Wolkenbänke und je nach style mehr:
// 0 klar, 1 Abendrot mit Strahlen, 2 Polarlicht, 3 Galaxie, 4 unter Wasser, 5 Höhle, 6 Zimmer, 7 Mondnacht
uniform vec3 top : source_color;
uniform vec3 horizon : source_color;
uniform vec3 bottom : source_color;
uniform vec3 sun : source_color;
uniform float sun_size = 0.05;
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

void sky() {
	vec3 d = EYEDIR;
	vec3 color = mix(horizon, top, pow(clamp(d.y, 0.0, 1.0), 0.55));
	color = mix(color, bottom, smoothstep(0.0, -0.25, d.y));
	if (stars > 0.0) {
		float cloud = sin(d.x * 3.0 + sin(d.y * 4.0) * 1.5) * sin(d.z * 3.4 + sin(d.x * 2.7) * 1.8);
		color += nebula * smoothstep(-0.1, 0.9, cloud);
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
		color = mix(color, sun, ray * 0.16 * smoothstep(-0.2, 0.9, dot(d, LIGHT0_DIRECTION)));
	} else if (style == 2 && d.y > 0.0) { // Vorhänge aus Licht
		for (int k = 0; k < 2; k++) {
			float f = float(k);
			float x = flat_.x * (0.7 + f * 0.4) + f * 3.0 + sin(flat_.y * 0.9 + TIME * 0.12) * 0.7;
			float band = exp(-pow((flat_.y + sin(x * 1.3 + TIME * 0.1) * 0.8 - 1.2 + f * 2.6) * 1.1, 2.0));
			float fold = 0.55 + 0.45 * sin(x * 9.0 + TIME * 0.6 + sin(x * 3.0) * 2.0);
			color += mix(nebula, cirrus_color, f) * band * fold * smoothstep(0.02, 0.25, d.y) * 0.9;
		}
	} else if (style == 3) { // Milchstraße mit Spirale
		float r = length(d.xz / (d.y + 1.25));
		float a = atan(d.z, d.x);
		float arm = 0.5 + 0.5 * sin(a * 2.0 + log(r + 0.05) * 5.0 - TIME * 0.03);
		color += nebula * smoothstep(0.35, 1.0, arm) * smoothstep(1.3, 0.1, r) * 0.9;
		color += cirrus_color * exp(-r * 6.0) * 0.8;
	} else if (style == 4) { // Lichtschäfte von oben
		float a = atan(d.z, d.x);
		float ray = smoothstep(0.2, 1.0, sin(a * 11.0 + sin(TIME * 0.3 + a * 3.0)) * sin(a * 5.0 - TIME * 0.2));
		color += cirrus_color * ray * smoothstep(-0.1, 0.8, d.y) * 0.35;
	} else if (style == 7) { // großer Mond
		vec3 at = normalize(vec3(-0.55, 0.42, -0.72));
		float a = acos(clamp(dot(d, at), -1.0, 1.0));
		float disc = 1.0 - smoothstep(0.12, 0.125, a);
		float spots = smoothstep(0.55, 0.7, soft(d.xy * 26.0));
		color = mix(color, cirrus_color * (1.0 - spots * 0.16), disc);
		color += cirrus_color * 0.3 * exp(-max(a - 0.12, 0.0) * 9.0) * (1.0 - disc);
	}
	if (cirrus > 0.0 && d.y > 0.0) {
		vec2 q = flat_ * vec2(0.9, 2.2) + TIME * 0.006;
		float n = soft(q) * 0.6 + soft(q * 2.6) * 0.3 + soft(q * 6.0) * 0.1;
		color = mix(color, cirrus_color, smoothstep(0.52, 0.78, n) * smoothstep(0.0, 0.2, d.y) * cirrus);
	}
	if (LIGHT0_ENABLED && style != 5 && style != 6 && style != 7) {
		float a = acos(clamp(dot(d, LIGHT0_DIRECTION), -1.0, 1.0));
		color = mix(color, sun, 1.0 - smoothstep(sun_size, sun_size * 1.15, a));
		color += sun * 0.25 * exp(-a * 5.0);
	}
	COLOR = color;
}
