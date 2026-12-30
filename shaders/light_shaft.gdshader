shader_type spatial;
// Lichtbahn unter Wasser: oben hell, nach unten und zum Rand hin weg.
render_mode unshaded, cull_back, blend_add, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://shaders/farbe.gdshaderinc"

uniform vec3 tint : source_color = vec3(1.0);

void fragment() {
	float edge = abs(dot(normalize(NORMAL), normalize(VIEW)));
	ALBEDO = farbe_aus(farbe_ein(tint));
	ALPHA = 0.13 * edge * edge * (1.0 - UV.y * 1.6) * smoothstep(2.0, 8.0, -VERTEX.z) * (0.8 + 0.2 * sin(TIME * 0.9 + UV.x * 6.0)) * step(UV.y * 1.6, 1.0);
}
