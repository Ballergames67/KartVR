// Beleuchtung wie bei echten Stoffen: Struktur und Rauheit aus einer einzigen Texturabfrage,
// Glanzlicht der Sonne, Himmel als Spiegelung. Eine Abfrage je Bildpunkt, damit es auf der Brille flüssig bleibt.

varying float grain;

void fragment() {
	vec3 a = abs(facing);
	vec2 at;
	vec3 u;
	vec3 v;
	if (a.y > a.x && a.y > a.z) {
		at = spot.xz;
		u = side_x;
		v = side_z;
	} else if (a.x > a.z) {
		at = spot.zy;
		u = side_z;
		v = side_y;
	} else {
		at = spot.xy;
		u = side_x;
		v = side_y;
	}
	// Liegende Balken: Maserung läuft mit.
	if (lies > 0.12 && (lies < 0.37 ? a.x <= max(a.y, a.z) : (a.x > a.y && a.x > a.z))) {
		at = at.yx;
		vec3 other = u;
		u = v;
		v = other;
	}
	float size = layer < 0.5 ? 0.9 : (layer < 2.5 ? 0.42 : (layer < 3.5 ? 0.7 : (layer > 11.5 && layer < 12.5 ? 0.3 : (layer > 12.5 && layer < 13.5 ? 1.2 : 0.8))));
	// Ableitungen aus der ungeteilten Lage, sonst flimmert die Kante zwischen zwei Projektionen.
	float wide = max(length(dFdx(spot)), length(dFdy(spot))) * size;
	vec4 tex = textureGrad(flaechen, vec3(at * size, layer), vec2(wide, 0.0), vec2(0.0, wide));
	vec2 tilt = tex.rg * 2.0 - 1.0;
	float smooth_ = clamp(gloss + shine, 0.0, 1.0);
	NORMAL = normalize(NORMAL + (u * tilt.x + v * tilt.y) * detail_strength * (1.0 - smooth_ * 0.85));

	float open_ = 1.0 - dark;
	float tone = mix(tex.b * 1.28, 1.0, smooth_ * 0.8);
	vec3 color = COLOR.rgb * mix(1.0, tone, detail_strength);
	// In Fugen und Mulden wird die Farbe satter, nicht nur dunkler.
	color *= mix(vec3(1.0), color / max(max(color.r, max(color.g, color.b)), 0.02), dark * 0.45);
	grain = clamp(mix(tex.a, 0.16, gloss), 0.12, 1.0);

	vec3 up = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float edge2 = edge * edge;
	float fresnel = edge2 * edge2 * edge;
	float high = dot(reflect(-VIEW, NORMAL), up);
	vec3 seen = mix(farbe_ein(himmel_boden.rgb), mix(farbe_ein(himmel_rand.rgb), farbe_ein(himmel_oben.rgb), clamp(high * 1.3, 0.0, 1.0)), smoothstep(-0.12 - grain * 0.5, 0.06 + grain * 0.5, high));
	float mirror = (0.04 + gloss * 0.1 + fresnel * (1.0 - grain * 0.8)) * (1.0 - grain * 0.45) * open_;

	// Streulicht: oben Himmel, unten der Widerschein des Bodens.
	float lift = dot(NORMAL, up) * 0.5 + 0.5;
	AO = open_ * mix(0.5, 1.12, lift);
	ALBEDO = farbe_aus(color);
	ROUGHNESS = 1.0;
	EMISSION = farbe_aus(COLOR.rgb * shine * 0.95 + seen * mirror * (1.0 - shine) * rim_strength * 2.0 + color * farbe_ein(himmel_boden.rgb) * (1.0 - lift) * 0.22 * open_);
}

void light() {
	float facing_sun = dot(NORMAL, LIGHT);
	// Laub und Schnee lassen Licht durch.
	float through = (layer > 2.5 && layer < 3.5) ? 0.35 : (layer > 4.5 && layer < 5.5 ? 0.2 : 0.08);
	float lit = max((facing_sun + through) / (1.0 + through), 0.0);
	float open_ = 1.0 - dark * 0.7;
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * lit * open_ * (1.0 - shine) * 0.3183;
	vec3 mid = normalize(LIGHT + VIEW);
	float nh = clamp(dot(NORMAL, mid), 0.0, 1.0);
	float lh = clamp(dot(LIGHT, mid), 0.0, 1.0);
	float a2 = grain * grain * grain * grain;
	float d = nh * nh * (a2 - 1.0) + 1.0;
	float spec = a2 / (d * d * max(lh * lh, 0.1) * (grain * grain * 4.0 + 2.0));
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * min(spec, 12.0) * max(facing_sun, 0.0) * open_ * (0.02 + gloss * 0.05);
}
