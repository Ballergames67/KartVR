shader_type spatial;
// Rauch- und Staubballen der Kleinteile: weich beleuchtet, löst sich am Ende in Fetzen auf statt durchsichtig zu werden.
// COLOR = Farbe, COLOR.a = Rest der Lebenszeit 1 bis 0 (setzt scripts/bits.gd).
render_mode unshaded, shadows_disabled;

#include "res://shaders/farbe.gdshaderinc"

global uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;
global uniform vec3 sonne;
varying vec3 spot;
varying vec3 facing;

void vertex() {
	float own = MODEL_MATRIX[3].x * 0.0 + float(INSTANCE_ID) * 1.7;
	VERTEX += NORMAL * 0.012 * sin(VERTEX.x * 31.0 + own) * sin(VERTEX.y * 27.0 + own + TIME * 1.5);
	spot = VERTEX * 13.0 + own;
	facing = normalize(mat3(MODEL_MATRIX) * NORMAL);
	COLOR.rgb = COLOR.rgb * (COLOR.rgb * (COLOR.rgb * 0.305306011 + 0.682171111) + 0.012522878);
}

void fragment() {
	vec2 at = spot.xy + spot.z * vec2(0.8, 0.6);
	vec2 whole = floor(at);
	vec2 part = fract(at);
	part = part * part * (3.0 - 2.0 * part);
	float grain = textureLod(noise_map, (whole + part + 0.5) / 256.0, 0.0).r;
	vec2 fine = at * 2.7 + 7.3;
	whole = floor(fine);
	part = fract(fine);
	part = part * part * (3.0 - 2.0 * part);
	grain = mix(grain, textureLod(noise_map, (whole + part + 0.5) / 256.0, 0.0).r, 0.42);
	float edge = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	if (grain * 0.7 + (1.0 - edge) * 0.4 < smoothstep(0.6, 0.0, COLOR.a) * 1.1) {
		discard;
	}
	float lit = clamp(dot(facing, normalize(sonne)) * 0.5 + 0.5, 0.0, 1.0);
	ALBEDO = farbe_aus(COLOR.rgb * (0.5 + 0.55 * lit) * (0.65 + 0.7 * grain) + edge * edge * 0.06);
}
