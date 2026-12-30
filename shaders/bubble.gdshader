shader_type spatial;
// Sauerstoffblase: von außen heller Rand, von innen nur Glanzbögen, damit die Sicht frei bleibt.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://shaders/farbe.gdshaderinc"

uniform vec3 tint : source_color = vec3(0.75, 0.95, 1.0);
uniform float inside = 0.0;
uniform float strength = 1.0;
varying vec3 at;

void vertex() {
	at = normalize(VERTEX);
	VERTEX *= 1.0 + 0.02 * sin(TIME * 3.0 + at.y * 5.0 + at.x * 3.0);
}

void fragment() {
	float edge = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	// Zwei Glanzbögen wandern langsam über die Blase.
	float bow = smoothstep(0.05, 0.0, abs(at.y - 0.62 - 0.05 * sin(at.x * 4.0 + TIME))) * smoothstep(0.75, 0.2, abs(at.x + 0.25));
	bow += 0.6 * smoothstep(0.03, 0.0, abs(at.y + 0.45 - 0.05 * sin(at.z * 5.0 - TIME))) * smoothstep(0.8, 0.3, abs(at.z));
	vec3 shimmer = 0.5 + 0.5 * cos(vec3(0.0, 2.1, 4.2) + at.y * 7.0 + at.x * 4.0 + TIME * 0.6);
	ALBEDO = farbe_aus(mix(farbe_ein(tint), shimmer, 0.35));
	float outer = pow(edge, 2.5) * 0.75 + bow * 0.7 + 0.05;
	float inner = bow * 0.5 + 0.05;
	ALPHA = clamp(mix(outer, inner, inside), 0.0, 0.85) * strength;
}
