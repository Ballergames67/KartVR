shader_type spatial;
// Öllache: fast schwarz und nass. Spiegelt den Himmel, zeigt einen Glanzpunkt der Sonne und schillert an den Rändern wie ein dünner Film.
render_mode unshaded, depth_draw_never, shadows_disabled;

#include "res://shaders/farbe.gdshaderinc"

global uniform vec4 himmel_oben : source_color;
global uniform vec4 himmel_rand : source_color;
global uniform vec3 sonne;
varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float edge = UV.x;
	// Zähe Wellen kippen die Spiegelung ein wenig.
	vec2 flow = vec2(sin(world.x * 2.3 + sin(world.z * 1.7 + TIME * 0.35) * 1.5), sin(world.z * 2.9 - world.x * 1.1 + TIME * 0.27));
	// Zum Rand hin wölbt sich die Lache nach unten.
	vec2 away = UV2 * smoothstep(0.55, 1.0, edge) * 0.55;
	vec3 up = normalize(vec3(flow.x * 0.045 + away.x, 1.0, flow.y * 0.045 + away.y));
	vec3 view = normalize(CAMERA_POSITION_WORLD - world);
	vec3 bounce = reflect(-view, up);
	float look = clamp(dot(up, view), 0.0, 1.0);
	float skin = 1.0 - look;
	float mirror = 0.035 + 0.2 * skin * skin * skin;
	vec3 sky = mix(farbe_ein(himmel_rand.rgb), farbe_ein(himmel_oben.rgb), clamp(bounce.y * 1.3, 0.0, 1.0));
	float band = flow.x + flow.y + edge * 3.5;
	vec3 film = 0.5 + 0.5 * cos(vec3(0.0, 2.1, 4.2) + band * 1.7 + look * 8.0);
	float glint = pow(clamp(dot(bounce, normalize(sonne)), 0.0, 1.0), 90.0);
	ALBEDO = farbe_aus(vec3(0.007, 0.006, 0.012) + sky * mirror + film * film * (0.02 + 0.09 * smoothstep(0.35, 0.9, edge)) * (0.35 + 0.65 * look) + vec3(1.0, 0.93, 0.8) * glint * 0.9);
	ALPHA = 0.95 * (1.0 - smoothstep(0.88, 1.0, edge));
}
