shader_type spatial;
// Cartoon-Material für alles. Farbe kommt aus dem Mesh, Alpha: 1 matt, 0.5 Hochglanz, 0 leuchtet.
render_mode specular_disabled;

#include "res://shaders/look.gdshaderinc"

uniform float sway = 0.0;
uniform float rim_strength = 0.45;

void vertex() {
	shine = shine_of(COLOR.a);
	gloss = gloss_of(COLOR.a);
	COLOR.rgb = to_linear(COLOR.rgb);
	if (sway > 0.0) {
		float phase = MODEL_MATRIX[3].x * 0.31 + MODEL_MATRIX[3].z * 0.17;
		float lift = max(VERTEX.y, 0.0);
		VERTEX.x += (sin(TIME * 1.6 + phase) + 0.35 * sin(TIME * 3.7 + phase * 2.0 + VERTEX.z)) * sway * lift;
		VERTEX.z += sin(TIME * 1.3 + phase * 1.7) * sway * 0.6 * lift;
	}
}

#include "res://shaders/look_light.gdshaderinc"
