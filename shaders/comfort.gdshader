shader_type spatial;
// Weicher Rand gegen Übelkeit. Die Ecken wandern von der Kopfmitte aus auf eine Hülle knapp außerhalb des Karts:
// Alles, was näher ist (Cockpit, Lenkrad, Hände), bleibt sichtbar, die Umgebung am Rand wird ruhig.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

#include "res://shaders/farbe.gdshaderinc"

uniform vec3 color : source_color = vec3(0.05, 0.06, 0.1);
uniform float inner = 1.0;
uniform float soft = 0.25;
uniform float strength = 0.0;
// Mitte und Halbachsen der Hülle im Kart
const vec3 MIDDLE = vec3(0.0, 0.55, -0.15);
uniform vec3 size = vec3(1.35, 1.9, 2.1);
const float OUTER = 1.45;
varying float cover;

void vertex() {
	float angle = mix(min(inner, OUTER - 0.02), OUTER, UV.x * UV.x);
	float round_ = UV.y * TAU;
	vec3 look = vec3(sin(angle) * cos(round_), sin(angle) * sin(round_), -cos(angle));
	mat4 to_kart = inverse(MODEL_MATRIX) * INV_VIEW_MATRIX;
	vec3 from = to_kart[3].xyz;
	vec3 dir = mat3(to_kart) * look;
	// Schnittpunkt des Blicks mit der Hülle
	vec3 p = (from - MIDDLE) / size;
	vec3 d = dir / size;
	float a = dot(d, d);
	float b = dot(p, d);
	float c = dot(p, p) - 1.0;
	float reach = (-b + sqrt(max(b * b - a * c, 0.0))) / a;
	VERTEX = from + dir * max(reach, 0.5);
	cover = smoothstep(0.0, soft, angle - inner) * strength;
}

void fragment() {
	ALBEDO = farbe_aus(farbe_ein(color));
	ALPHA = cover;
}
