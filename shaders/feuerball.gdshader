shader_type spatial;
// Explosion aus deckenden Ballen: weißglühend, dann orange mit dunklen Schlieren, dann Rauch, der sich in Fetzen auflöst.
// Form und Weg rechnet der Vertex-Shader aus dem Alter 0 bis 1.
// CUSTOM0 = Richtung des Ballens + Halbmesser, CUSTOM1 = Verzögerung, Aufstieg, Eigenart, Rauchanteil.
render_mode unshaded, shadows_disabled, fog_disabled;

#include "res://shaders/farbe.gdshaderinc"

global uniform sampler2D noise_map : repeat_enable, filter_linear_mipmap;
global uniform vec3 sonne;
instance uniform float alter = 0.0;
varying float heat;
varying float torn;
varying vec3 spot;
varying vec3 facing;

void vertex() {
	vec3 middle = CUSTOM0.xyz;
	float own = CUSTOM1.z;
	float a = clamp((alter - CUSTOM1.x) / (1.0 - CUSTOM1.x), 0.0, 1.0);
	float left = 1.0 - a;
	float grown = 1.0 - left * left * left * left;
	vec3 p = VERTEX;
	float lump = sin(p.x * 2.7 + own) * sin(p.y * 3.1 + own * 2.0 - alter * 4.0) + 0.5 * sin(p.z * 4.3 + own * 3.0 + p.x * 2.0 + alter * 5.0);
	float size = CUSTOM0.w * grown * (1.0 + 0.25 * a) * (1.0 - smoothstep(0.75, 1.0, a) * 0.5);
	middle = middle * (0.2 + 0.8 * grown) + vec3(0.0, CUSTOM1.y * a * a, 0.0);
	// Vor den Augen schrumpfen die Ballen weg, niemand soll mitten im Feuer sitzen.
	float gap = distance((MODEL_MATRIX * vec4(middle, 1.0)).xyz, CAMERA_POSITION_WORLD);
	size *= smoothstep(2.0, 6.0, gap);
	VERTEX = middle + p * size * (1.0 + 0.13 * lump);
	facing = NORMAL;
	spot = p * 1.6 + own;
	heat = 1.2 - a * (2.1 + CUSTOM1.w * 1.3) + lump * 0.14 - NORMAL.y * 0.12;
	torn = smoothstep(0.42 + 0.12 * CUSTOM1.w, 0.98, a) * 1.1;
}

void fragment() {
	// Weiches Rauschen in zwei Größen, quillt nach oben.
	vec2 at = spot.xy * 2.6 + spot.z * vec2(1.9, 1.3) - vec2(0.0, alter * 3.0);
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
	// Der Rauch zerfällt von den Rändern her in Fetzen.
	if (grain * 0.75 + (1.0 - edge) * 0.35 < torn) {
		discard;
	}
	float hot = heat + (grain - 0.5) * 0.75;
	float lit = clamp(dot(facing, normalize(sonne)) * 0.5 + 0.35 + grain * 0.4, 0.0, 1.0);
	vec3 smoke = mix(vec3(0.02, 0.018, 0.022), vec3(0.23, 0.205, 0.19), lit * lit) * (0.55 + 0.9 * grain);
	vec3 fire = mix(vec3(0.42, 0.035, 0.005), vec3(1.0, 0.24, 0.015), smoothstep(0.1, 0.42, hot));
	fire = mix(fire, vec3(1.0, 0.6, 0.1), smoothstep(0.42, 0.8, hot));
	fire = mix(fire, vec3(1.0, 0.92, 0.62), smoothstep(0.8, 1.2, hot));
	ALBEDO = farbe_aus(mix(smoke, fire, smoothstep(-0.05, 0.16, hot)));
}
