shader_type spatial;
// Liegt über dem ganzen Fahrzeug: Der Regenbogen wandert von unten nach oben, dazu laufen helle Glanzstreifen und einzelne Glitzerpunkte.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;

#include "res://shaders/farbe.gdshaderinc"

varying vec3 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float height = at.y + at.z * 0.35;
	float edge = 1.0 - abs(dot(normalize(NORMAL), normalize(VIEW)));
	// Der Blickwinkel verschiebt die Farbe wie bei Perlmutt.
	float hue = fract(TIME * 0.45 + height * 0.42 + edge * 0.22);
	vec3 color = clamp(abs(fract(hue + vec3(0.0, 0.6667, 0.3333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0);
	color = mix(color * color, vec3(1.0), 0.06);
	float gloss = pow(0.5 + 0.5 * sin((height + at.x * 0.6) * 5.0 - TIME * 6.0), 14.0);
	vec3 cell = floor(at * 9.0);
	float own = fract(sin(dot(cell, vec3(12.99, 78.23, 37.72))) * 4375.5);
	vec3 off = fract(at * 9.0) - 0.5;
	float glint = step(0.8, own) * smoothstep(0.3, 0.05, length(off)) * pow(0.5 + 0.5 * sin(TIME * 7.0 + own * 90.0), 6.0);
	float light = min(gloss * 0.45 + glint + edge * edge * 0.3, 1.0);
	ALBEDO = farbe_aus(mix(color, vec3(1.0), light));
	ALPHA = min(0.5 + 0.3 * edge + 0.35 * light, 0.92);
}
