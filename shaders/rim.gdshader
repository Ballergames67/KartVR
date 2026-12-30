shader_type spatial;
render_mode unshaded, cull_front, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://shaders/farbe.gdshaderinc"
// Farbiger Rand im Blickfeld. Hängt als Kugel an der Kamera, die Mitte bleibt frei.
uniform vec4 color : source_color = vec4(1.0);
uniform float strength = 0.0;
varying vec3 dir;

void vertex() {
	dir = VERTEX;
}

void fragment() {
	float off = 1.0 - normalize(dir).z * -1.0;
	ALBEDO = farbe_aus(farbe_ein(color.rgb));
	ALPHA = strength * smoothstep(0.14, 0.62, off) * 0.62;
}
