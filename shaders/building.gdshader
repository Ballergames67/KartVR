shader_type spatial;
// Hochhäuser: Fenster entstehen aus der Weltposition, ganz ohne zusätzliche Dreiecke.
render_mode diffuse_lambert_wrap, specular_disabled;

#include "res://shaders/farbe.gdshaderinc"

varying vec3 world;
varying vec3 face;

void vertex() {
	COLOR.rgb = pow(COLOR.rgb, vec3(2.2));
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	face = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 wall = vec2(abs(face.x) > abs(face.z) ? world.z : world.x, world.y) / vec2(2.6, 3.2);
	vec2 cell = floor(wall);
	vec2 in_cell = abs(fract(wall) - 0.5);
	float aa = max(fwidth(wall.x), fwidth(wall.y));
	float pane = (1.0 - smoothstep(0.32, 0.32 + aa, in_cell.x)) * (1.0 - smoothstep(0.3, 0.3 + aa, in_cell.y));
	float seed = fract(sin(cell.x * 12.98 + cell.y * 78.23 + round(face.x * 2.0) * 9.1) * 437.5);
	float lit = step(0.45, seed) * step(abs(face.y), 0.5);
	float far = smoothstep(0.35, 0.9, aa);
	vec3 glow = mix(vec3(1.0, 0.72, 0.3), vec3(0.25, 0.8, 1.0), step(0.78, seed));
	ALBEDO = farbe_aus(COLOR.rgb);
	EMISSION = farbe_aus(mix(glow * pane * lit, vec3(0.3, 0.27, 0.25) * step(abs(face.y), 0.5), far) * 0.9);
	ROUGHNESS = 1.0;
}
