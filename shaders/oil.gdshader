shader_type spatial;
// Öllache: fast schwarz, am Rand weich, mit schillernden Schlieren je nach Blickwinkel.
render_mode unshaded, depth_draw_never, shadows_disabled;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float edge = UV.x;
	float swirl = sin(world.x * 2.3 + sin(world.z * 1.7 + TIME * 0.3) * 1.5) + sin(world.z * 2.9 - world.x * 1.1);
	float look = abs(dot(normalize(NORMAL), normalize(VIEW)));
	vec3 film = 0.5 + 0.5 * cos(vec3(0.0, 2.1, 4.2) + swirl * 1.6 + look * 9.0);
	float sheen = smoothstep(0.2, 1.6, swirl + 0.6) * (0.06 + 0.20 * (1.0 - look));
	ALBEDO = vec3(0.008, 0.007, 0.014) + film * film * sheen;
	ALPHA = 0.93 * (1.0 - smoothstep(0.78, 1.0, edge));
}
