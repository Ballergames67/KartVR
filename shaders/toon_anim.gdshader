shader_type spatial;
// Wie toon, dazu bewegte Teile direkt im Vertex-Shader: kostet keine Rechenzeit im Skript
// und keinen zusätzlichen Zeichenaufruf. Werte je Eckpunkt:
// CUSTOM0 = Drehpunkt xyz + Art, CUSTOM1 = Tempo, Ausschlag, Versatz, Umlauf um die Modellmitte.
render_mode specular_disabled;

#include "res://shaders/look.gdshaderinc"

uniform float sway = 0.0;
uniform float rim_strength = 0.5;
uniform float detail_strength = 1.0;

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
	LOOK_START
	int kind = int(CUSTOM0.w + 0.5);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	// Hat ein Modell keine Angaben zur Bewegung, liefert OpenGL hier (0, 0, 0, 1) statt lauter Nullen.
	if (CUSTOM0 == vec4(0.0, 0.0, 0.0, 1.0) && CUSTOM1 == vec4(0.0, 0.0, 0.0, 1.0)) {
		kind = 0;
	}
#endif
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
			// Rauch (Oberfläche 5) quillt auf und verweht, Funken bleiben klein.
			float smoke = step(5.5, UV.x) * step(UV.x, 6.5);
			mat3 m = turn(1, smoke * (CUSTOM1.z * 1.7 + way * 1.5));
			p = m * p;
			NORMAL = m * NORMAL;
			// Quellende Beulen und weiches Licht von oben, sonst wirkt der Ballen wie ein runder Stein.
			vec3 lump = normalize(p + vec3(0.0001));
			float swell = sin(lump.x * 6.0 + t * 1.3) * sin(lump.y * 7.0 - t) * sin(lump.z * 6.0 + t * 0.7) + 0.5 * sin(lump.x * 11.0 - lump.z * 9.0 + t * 1.7);
			p *= 1.0 + smoke * 0.2 * swell;
			NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), smoke * 0.45) + lump * smoke * swell * 0.25);
			p *= smoothstep(0.0, 0.15, way) * smoothstep(1.0, 0.7 + 0.1 * smoke, way) * mix(1.0, 0.65 + way * 1.5, smoke);
			p += vec3(sin(way * 9.0 + own) * 0.12 + smoke * way * way * amp * 0.35, way * amp * (1.0 - 0.2 * smoke * way), 0.0);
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
