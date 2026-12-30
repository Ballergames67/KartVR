shader_type spatial;
// Wirbelnde Haut im Portal: dreht sich nach innen, in der Mitte fast durchsichtig.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

#include "res://shaders/farbe.gdshaderinc"

uniform vec3 tint : source_color = vec3(0.3, 0.8, 1.0);

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	// Rund in der Mitte, zum Rand hin eckig wie die Durchfahrt
	float r = pow(pow(abs(p.x), 5.0) + pow(abs(p.y), 5.0), 0.2);
	float a = atan(p.y, p.x);
	float arms = 0.5 + 0.5 * sin(a * 5.0 + r * 9.0 - TIME * 3.2);
	float thin = 0.5 + 0.5 * sin(a * 9.0 - r * 14.0 + TIME * 4.1);
	float ring = smoothstep(0.55, 0.95, r);
	vec3 color = mix(farbe_ein(tint), vec3(1.0), arms * arms * 0.55 + thin * 0.15);
	ALBEDO = farbe_aus(color);
	// Nah vor den Augen wird die Haut blass, damit sie beim Durchfahren nicht blendet.
	float near = smoothstep(1.5, 9.0, -VERTEX.z);
	ALPHA = clamp(0.2 + 0.4 * arms * r + ring * 0.45, 0.0, 0.92) * mix(0.25, 1.0, near);
}
