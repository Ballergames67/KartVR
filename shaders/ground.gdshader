shader_type spatial;
// Gelände: Farbe aus dem Mesh plus Struktur und Muster je Landschaft.
// style: 0 Wiese, 1 Sandrippeln, 2 Schnee, 3 rissiger Boden, 4 Meeresgrund mit Lichtnetz, 5 Mond,
// 6 Dielen, 7 Tischdecke, 8 Laub, 9 Pflaster/Beton, 10 Moos und Wurzeln,
// 20 Horizont: Berge aus tools/berg_modelle.gd mit UV2 = Dunst, Felsanteil
render_mode specular_disabled;

#include "res://shaders/boden.gdshaderinc"

uniform float patches = 0.22;
uniform int style = 0;
uniform vec3 accent : source_color = vec3(1.0);
uniform vec3 rock : source_color = vec3(0.45, 0.42, 0.48);
uniform float ferne = 11.0;
uniform float ferne_hell = 2.0;
uniform float schichten = 0.0;
uniform vec4 nebel : source_color = vec4(0.0);
uniform float nebel_dichte = 0.0;
global uniform float road_blur;
varying vec3 world;
varying vec3 up;
varying vec2 fern;
varying float weit;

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
	fern = UV2;
	if (style == 20) {
		// Alles jenseits von 420 m zur Kamera hin stauchen, sonst schneidet deren Sichtweite (600 m) die hinteren Ketten ab.
		// Die Richtung bleibt gleich, das Bild also auch. Der Dunst rechnet mit der echten Entfernung.
		vec3 blick = world - CAMERA_POSITION_WORLD;
		weit = length(blick);
		float nah = weit < 420.0 ? weit : 420.0 + 150.0 * (1.0 - exp((420.0 - weit) / 260.0));
		VERTEX = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD + blick * (nah / weit), 1.0)).xyz;
	}
}

void fragment() {
	vec2 p = world.xz;
	if (style == 20) { // Berge am Horizont: Furchen oder Schichten im Fels, Bewuchs dazwischen, Dunst in der Himmelsfarbe
		vec3 a = abs(up);
		vec2 wall = vec2(a.x > a.z ? p.y : p.x, world.y);
		float blur = max(length(dFdx(world)), length(dFdy(world)));
		vec2 at = schichten > 0.5 ? wall.yx * vec2(0.021, 0.0065) : wall * vec2(0.017, 0.0085);
		blur *= 0.016;
		vec4 stone = textureGrad(flaechen, vec3(at, 2.0), vec2(blur, 0.0), vec2(0.0, blur));
		vec4 cover = textureGrad(flaechen, vec3((p + world.y * 0.6) * 0.021, ferne), vec2(blur, 0.0), vec2(0.0, blur));
		vec2 tilt = mix(cover.rg, stone.rg, fern.y) * 2.0 - 1.0;
		if (schichten > 0.5) {
			tilt = mix(tilt, tilt.yx, fern.y);
		}
		vec3 high = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
		vec3 side = normalize(cross(high, NORMAL) + vec3(0.0001));
		NORMAL = normalize(NORMAL + (side * tilt.x + high * tilt.y) * mix(0.5, 1.0, fern.y));
		float glow = 1.0 - smoothstep(0.0, 0.5, COLOR.a);
		vec3 color = pigment(COLOR.rgb) * mix(0.35 + 0.65 * cover.b * ferne_hell, 0.2 + stone.b, fern.y);
		grain = 1.0;
		AO = 1.0 - UV.y * 0.8;
		// Eigener Nebel, dünner als der der Strecke, sonst verschwinden die Berge darin.
		float mist = 1.0 - exp(-nebel_dichte * weit) * (1.0 - fern.x);
		ALBEDO = farbe_aus(color * (1.0 - mist) * (1.0 - glow));
		EMISSION = farbe_aus(farbe_ein(nebel.rgb) * mist + COLOR.rgb * (0.75 + 0.35 * stone.b) * glow * (1.0 - mist));
		ROUGHNESS = 1.0;
	} else {
		float aa = max(max(fwidth(p.x), fwidth(p.y)) + 0.0001, road_blur);
		float near = 1.0 - smoothstep(0.1, 0.5, aa);
		float mid = 1.0 - smoothstep(0.6, 2.5, aa);
		vec3 color = COLOR.rgb;
		float light = 0.0;
		// Zweimal dieselbe Struktur, nah und in Weit: so sieht man keine Wiederholung.
		const float kind = style == 0 ? 8.0 : (style == 2 ? 5.0 : (style == 3 ? 14.0 : (style == 6 ? 2.0 : (style == 7 ? 13.0 : (style == 8 ? 9.0 : (style == 9 ? 1.0 : (style == 10 ? 11.0 : 4.0)))))));
		const float size = style == 0 ? 0.62 : (style == 8 ? 0.34 : (style == 3 ? 0.13 : (style == 9 ? 0.3 : 0.4)));
		vec4 fine = texture(flaechen, vec3(p * size, kind));
		vec4 wide = texture(flaechen, vec3(vec2(p.y, -p.x) * size * 0.171 + 0.3, kind));
		vec2 tilt = (fine.rg * 2.0 - 1.0) + (wide.rg * 2.0 - 1.0).yx * vec2(-0.6, 0.6);
		color *= mix(1.0, fine.b * 1.45, 0.9) * mix(1.0, wide.b * 1.4, 0.6);
		grain = clamp(fine.a, 0.3, 1.0);
		float big = soft(p * 0.06) * 0.6 + soft(p * 0.17) * 0.4;
		color *= 1.0 + (smoothstep(0.42, 0.6, big) - 0.5) * patches * 1.4;

		if (style == 0) { // Halme und Blümchen
			color = mix(color, color * vec3(1.35, 1.12, 0.55), smoothstep(0.46, 0.72, soft(p * 0.4 + 3.0)) * 0.55);
			// Satte Stellen mit dichterem Gras
			color = mix(color, color * vec3(0.6, 0.8, 0.62), smoothstep(0.5, 0.64, big) * 0.5);
			vec2 d = floor(p * 0.9);
			float bloom = 1.0 - smoothstep(0.07, 0.11, length(fract(p * 0.9) - 0.5 - (vec2(hash(d), hash(d + 4.0)) - 0.5) * 0.6));
			color = mix(color, farbe_ein(accent), bloom * step(0.9, hash(d + 8.0)) * (1.0 - smoothstep(0.05, 0.2, aa)));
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
			color = mix(color, mix(color * 0.55, farbe_ein(accent), hot), crack * mid);
			light = crack * hot * mid * (0.7 + 0.3 * sin(TIME * 1.5 + p.x * 0.2));
		} else if (style == 4) { // tanzendes Lichtnetz
			vec2 q = p * 0.45;
			float t = TIME * 0.5;
			float net = abs(sin(q.x + sin(q.y * 1.3 + t) * 1.2) + sin(q.y * 1.1 - t * 0.8 + sin(q.x * 1.2 + t * 0.6) * 1.3));
			float line = pow(1.0 - clamp(net * 0.75, 0.0, 1.0), 4.0);
			color = mix(color, farbe_ein(accent), line * 0.45 * mid);
			color *= 1.0 + 0.06 * sin(p.x * 2.2 + soft(p * 0.4) * 5.0) * near;
		} else if (style == 5) { // Krater
			vec2 c = floor(p / 13.0);
			float size = 1.6 + hash(c + 2.0) * 3.2;
			float d = length(fract(p / 13.0) * 13.0 - 6.5 - (vec2(hash(c), hash(c + 5.0)) - 0.5) * 5.0);
			float there = step(0.45, hash(c + 9.0));
			color *= 1.0 - 0.3 * (1.0 - smoothstep(size * 0.75, size, d)) * there;
			color = mix(color, farbe_ein(accent), (1.0 - smoothstep(0.0, 0.45, abs(d - size))) * there * 0.6);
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
			color = mix(color, farbe_ein(accent), (c.x + c.y) * 0.5);
			color *= 1.0 + 0.07 * (step(0.5, fract((p.x + p.y) * 1.2)) - 0.5) * near;
		} else if (style == 8) { // Laubteppich
			float h = soft(p * 1.9) * 0.65 + fine.b * 0.5;
			vec3 tint = mix(mix(vec3(0.34, 0.07, 0.02), vec3(0.72, 0.24, 0.03), smoothstep(0.35, 0.55, h)), vec3(0.78, 0.5, 0.08), smoothstep(0.6, 0.8, h));
			color = mix(color, tint * (0.35 + fine.b * 0.9), smoothstep(0.2, 0.75, soft(p * 0.21 + 9.0)) * 0.68);
		} else if (style == 9) { // Betonplatten
			// Nur wo es flach ist, am Hang sähen die Fugen wie ein Netz aus.
			float eben = smoothstep(0.9, 0.975, up.y);
			vec2 q = p / 7.0;
			color *= 1.0 + 0.14 * (hash(floor(q)) - 0.5) * eben;
			float gap = min(near_int(q.x), near_int(q.y)) * 7.0;
			color *= 1.0 - 0.4 * (1.0 - smoothstep(0.06, 0.14 + aa, gap)) * mid * eben;
			color *= 1.0 - 0.18 * smoothstep(0.62, 0.8, soft(p * 0.3 + 11.0)) * mid;
		} else if (style == 10) { // Moospolster
			float n = soft(p * 0.8) * 0.6 + soft(p * 2.7) * 0.4;
			color = mix(color, mix(color, farbe_ein(accent), 0.55), smoothstep(0.25, 0.85, n * 0.7 + big * 0.3) * 0.38 * mid);
		}
		vec3 high = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
		vec3 right = normalize((VIEW_MATRIX * vec4(1.0, 0.0, 0.0, 0.0)).xyz);
		vec3 back = normalize((VIEW_MATRIX * vec4(0.0, 0.0, 1.0, 0.0)).xyz);
		vec3 bend = right * tilt.x + back * tilt.y;
		// Steile Hänge zeigen Fels. In Wüste und Asche liegende Bänke, sonst grobe Brocken mit Klüften ohne Vorzugsrichtung.
		if (style < 6 || style >= 8 && style <= 10) {
			const bool baenke = style == 1 || style == 3;
			vec2 wall = vec2(abs(up.x) > abs(up.z) ? p.y : p.x, world.y);
			// Das grobe Rauschen verbiegt die Lage, sonst sieht man das Muster.
			float warp = big * 9.0 + wall.x * 0.09;
			vec4 beds = baenke ? texture(flaechen, vec3((wall.y + warp) * 0.021, wall.x * 0.006, 2.0)) : texture(flaechen, vec3((wall + vec2(warp, warp * 0.6)) * 0.024, 1.0));
			vec4 split = texture(flaechen, vec3(wall * (baenke ? 0.05 : 0.032) + 0.4, 4.0));
			const float kante = style == 0 || style == 8 || style == 10 ? 0.56 : (style == 2 ? 0.63 : 0.67);
			float steep = 1.0 - smoothstep(kante, kante + 0.18, up.y + (fine.b - 0.5) * 0.1 + (big - 0.5) * 0.5);
			// Wie deutlich Bänke und Klüfte sind, wechselt am Hang.
			float lage = (baenke ? 0.95 : 0.5) * smoothstep(0.1, 0.85, COLOR.a + (big - 0.5) * 0.9);
			vec2 face = (split.rg * 2.0 - 1.0) * (baenke ? 0.8 : 0.42) + (baenke ? vec2(0.0, beds.r * 2.0 - 1.0) : beds.rg * 2.0 - 1.0) * lage;
			float ledge = smoothstep(0.25, 0.7, face.y) * smoothstep(0.3, 0.62, up.y);
			steep *= 1.0 - ledge * 0.6;
			vec3 stone = farbe_ein(rock) * (1.0 - lage * 0.85 + beds.b * (baenke ? 0.8 : 1.05) * lage) * (baenke ? 0.35 + split.b * 1.05 : 0.55 + split.b * 0.75) * (0.7 + 0.6 * big) * (0.55 + 0.7 * COLOR.a);
			color = mix(color, stone, steep);
			vec3 side = normalize(cross(high, NORMAL) + vec3(0.0001));
			bend = mix(bend, side * face.x + high * face.y, steep);
			grain = mix(grain, 0.85, steep);
			light *= 1.0 - steep;
		}
		NORMAL = normalize(NORMAL + bend * 0.8);
		AO = 0.55 + 0.45 * fine.b;
		color = pigment(color);
		color += himmel(VIEW, NORMAL, high, grain) * 0.6;
		ALBEDO = farbe_aus(color);
		EMISSION = farbe_aus(farbe_ein(accent) * light);
		ROUGHNESS = 1.0;
	}
}
