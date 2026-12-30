shader_type spatial;
// Spiegelfläche: zeigt einen Ausschnitt des Bildes der Rückkamera, seitenverkehrt wie ein echter Spiegel.
render_mode unshaded, shadows_disabled;

#include "res://shaders/farbe.gdshaderinc"

uniform sampler2D view : source_color, filter_linear, hint_default_black;
uniform vec2 part = vec2(0.0, 1.0);
uniform bool live = false;

void fragment() {
	vec2 uv = UV;
	vec3 sky = mix(vec3(0.75, 0.86, 0.93), vec3(0.24, 0.48, 0.78), smoothstep(0.75, 0.0, uv.y));
	vec3 color = uv.y > 0.62 ? vec3(0.22, 0.26, 0.32) : sky;
	if (live) {
		color = farbe_ein(texture(view, vec2(mix(part.y, part.x, uv.x), uv.y)).rgb);
	}
	// dunkler Rand und schräger Glanz
	vec2 d = abs(uv - 0.5) * 2.0;
	color *= 1.0 - 0.45 * smoothstep(0.86, 1.0, max(d.x, d.y));
	color += 0.07 * smoothstep(0.06, 0.0, abs(uv.x + uv.y * 0.35 - 0.42));
	ALBEDO = farbe_aus(color);
}
