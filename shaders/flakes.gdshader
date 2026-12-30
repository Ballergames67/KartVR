shader_type spatial;
// Schneeflocken, Funken, Glühwürmchen: wandern komplett auf der Grafikkarte rund um die Kamera.
render_mode unshaded, cull_disabled;

#include "res://shaders/farbe.gdshaderinc"

uniform vec3 drift = vec3(0.4, -1.5, 0.2);
uniform vec3 area = vec3(40.0, 18.0, 40.0);
uniform float size = 0.05;
uniform vec4 tint : source_color = vec4(1.0);

void vertex() {
	vec3 base = INSTANCE_CUSTOM.xyz * area;
	float phase = INSTANCE_CUSTOM.w * 6.2831;
	base += drift * TIME + vec3(sin(TIME + phase), sin(TIME * 0.7 + phase * 2.0), cos(TIME * 0.8 + phase)) * 0.5;
	vec3 cam = CAMERA_POSITION_WORLD;
	vec3 p = cam + mod(base - cam, area) - area * 0.5;
	// Ganz nah an den Augen stören Flocken, dort schrumpfen sie weg.
	float s = size * smoothstep(1.0, 3.0, length(p - cam));
	float turn = TIME * 1.7 + phase * 3.0;
	VERTEX.xy = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn))) * VERTEX.xy;
	VERTEX = p + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * s;
}

void fragment() {
	ALBEDO = farbe_aus(farbe_ein(tint.rgb));
}
