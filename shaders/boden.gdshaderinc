// Gemeinsames für Gelände und Fahrbahn: Struktur aus shaders/flaechen.png, Himmelsspiegelung, Sonnenglanz.

#include "res://shaders/farbe.gdshaderinc"

global uniform sampler2DArray flaechen : repeat_enable, filter_linear_mipmap;
global uniform vec4 himmel_oben : source_color;
global uniform vec4 himmel_rand : source_color;
global uniform vec4 himmel_boden : source_color;
varying float grain;

vec3 himmel(vec3 view, vec3 normal, vec3 up, float rough) {
	float edge = 1.0 - clamp(dot(normal, view), 0.0, 1.0);
	float high = dot(reflect(-view, normal), up);
	vec3 seen = mix(farbe_ein(himmel_boden.rgb), mix(farbe_ein(himmel_rand.rgb), farbe_ein(himmel_oben.rgb), clamp(high * 1.3, 0.0, 1.0)), smoothstep(-0.12 - rough * 0.4, 0.06 + rough * 0.4, high));
	float edge2 = edge * edge;
	return seen * (0.04 + edge2 * edge2 * (1.0 - rough)) * (1.0 - rough * 0.6);
}

void light() {
	float lit = max((dot(NORMAL, LIGHT) + 0.1) / 1.1, 0.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * lit * 0.3183;
	vec3 mid = normalize(LIGHT + VIEW);
	float nh = clamp(dot(NORMAL, mid), 0.0, 1.0);
	float lh = clamp(dot(LIGHT, mid), 0.0, 1.0);
	float a2 = grain * grain * grain * grain;
	float d = nh * nh * (a2 - 1.0) + 1.0;
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * lit * min(a2 / (d * d * max(lh * lh, 0.1) * (grain * grain * 4.0 + 2.0)), 10.0) * 0.022;
}
