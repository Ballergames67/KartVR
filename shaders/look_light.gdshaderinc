// Weiche Zweiton-Beleuchtung, heller Rand, einfacher Glanz. Bewusst billig: keine Texturen, keine Spiegelung.

void fragment() {
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = COLOR.rgb;
	ROUGHNESS = 1.0;
	float rim = edge * edge * edge * rim_strength;
	// Himmel spiegelt sich angedeutet auf Lack.
	vec3 up = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz;
	float sky = smoothstep(0.05, 0.35, up.y) * gloss;
	EMISSION = COLOR.rgb * (rim + shine * 0.95) + vec3(0.75, 0.88, 1.0) * sky * (0.07 + 0.3 * edge * edge);
}

void light() {
	float wrap = dot(NORMAL, LIGHT) * 0.5 + 0.5;
	float tone = mix(wrap * wrap, smoothstep(0.42, 0.62, wrap), 0.55);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * tone * (1.0 - shine) * 0.3183;
	if (gloss > 0.0) {
		float spec = pow(clamp(dot(NORMAL, normalize(LIGHT + VIEW)), 0.0, 1.0), 60.0);
		SPECULAR_LIGHT += LIGHT_COLOR * smoothstep(0.25, 0.6, spec) * gloss * 0.35;
	}
}
