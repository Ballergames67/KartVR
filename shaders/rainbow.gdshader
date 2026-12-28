shader_type spatial;
// Liegt über dem ganzen Fahrzeug und lässt die Farbe durch den Regenbogen wandern.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;

varying float height;

void vertex() {
	height = VERTEX.y + VERTEX.z * 0.35;
}

void fragment() {
	float hue = fract(TIME * 0.55 + height * 0.32);
	vec3 color = clamp(abs(fract(hue + vec3(0.0, 0.6667, 0.3333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
	float edge = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = color * color + edge * edge * 0.6;
	ALPHA = 0.55 + 0.3 * edge;
}
