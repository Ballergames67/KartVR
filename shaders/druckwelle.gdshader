shader_type spatial;
// Druckwelle: flacher Ring, der sich schnell ausbreitet und dabei dünner und blasser wird. UV.x läuft von innen nach außen.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://shaders/farbe.gdshaderinc"

instance uniform vec3 tint : source_color = vec3(1.0, 0.72, 0.4);
instance uniform float alter = 0.0;

void vertex() {
	float left = 1.0 - alter;
	float reach = 1.0 - left * left * left;
	vec2 way = normalize(VERTEX.xz);
	VERTEX.xz = way * reach * mix(1.0 - 0.42 * left - 0.05, 1.0, UV.x);
}

void fragment() {
	float edge = UV.x * UV.x * smoothstep(1.0, 0.86, UV.x);
	ALBEDO = farbe_aus(farbe_ein(tint) * edge * (1.0 - alter) * (1.0 - alter) * 0.9);
}
