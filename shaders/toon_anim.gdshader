shader_type spatial;
// Wie toon, dazu bewegte Teile direkt im Vertex-Shader: kostet keine Rechenzeit im Skript
// und keinen zusätzlichen Zeichenaufruf. Werte je Eckpunkt:
// CUSTOM0 = Drehpunkt xyz + Art, CUSTOM1 = Tempo, Ausschlag, Versatz, Umlauf um die Modellmitte.
render_mode specular_disabled;

#include "res://shaders/look.gdshaderinc"

uniform float sway = 0.0;
uniform float rim_strength = 0.45;

mat3 turn(int axis, float a) {
	float s = sin(a);
	float c = cos(a);
	if (axis == 0) {
		return mat3(vec3(1, 0, 0), vec3(0, c, s), vec3(0, -s, c));
	}
	if (axis == 1) {
		return mat3(vec3(c, 0, -s), vec3(0, 1, 0), vec3(s, 0, c));
	}
	return mat3(vec3(c, s, 0), vec3(-s, c, 0), vec3(0, 0, 1));
}

void vertex() {
	shine = shine_of(COLOR.a);
	gloss = gloss_of(COLOR.a);
	COLOR.rgb = to_linear(COLOR.rgb);
	int kind = int(CUSTOM0.w + 0.5);
	if (kind > 0) {
		vec3 pivot = CUSTOM0.xyz;
		float own = fract(MODEL_MATRIX[3].x * 0.131 + MODEL_MATRIX[3].z * 0.173) * 6.2831;
		float t = TIME * CUSTOM1.x + CUSTOM1.z + own;
		float amp = CUSTOM1.y;
		vec3 p = VERTEX - pivot;
		if (kind <= 3) {
			mat3 m = turn(kind - 1, t);
			p = m * p;
			NORMAL = m * NORMAL;
		} else if (kind <= 6) {
			mat3 m = turn(kind - 4, sin(t) * amp);
			p = m * p;
			NORMAL = m * NORMAL;
		} else if (kind == 7) {
			p.y += sin(t) * amp;
		} else if (kind == 8) {
			mat3 m = turn(2, sin(t) * amp * sign(p.x));
			p = m * p;
			NORMAL = m * NORMAL;
		} else if (kind == 9) {
			float far = length(p.xz);
			p.y += sin(t - far * 2.2) * amp * far * 0.25;
			p.z += sin(t - far * 1.8) * amp * far;
		} else if (kind == 10) {
			p *= 1.0 + sin(t) * amp;
		} else if (kind == 11) {
			float way = fract(t * 0.15915);
			p = p * smoothstep(0.0, 0.15, way) * smoothstep(1.0, 0.7, way) + vec3(sin(way * 9.0 + own) * 0.12, way * amp, 0.0);
		} else if (kind == 12) {
			p.x += sin(t) * amp;
		} else if (kind == 13) {
			shine *= smoothstep(-0.2, 0.2, sin(t));
		}
		VERTEX = p + pivot;
		if (abs(CUSTOM1.w) > 0.0) {
			mat3 m = turn(1, TIME * CUSTOM1.w + own);
			VERTEX = m * VERTEX;
			NORMAL = m * NORMAL;
		}
	}
	if (sway > 0.0) {
		float phase = MODEL_MATRIX[3].x * 0.31 + MODEL_MATRIX[3].z * 0.17;
		VERTEX.x += sin(TIME * 1.6 + phase) * sway * max(VERTEX.y, 0.0);
	}
}

#include "res://shaders/look_light.gdshaderinc"
