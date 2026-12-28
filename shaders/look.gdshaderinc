// Gemeinsames Aussehen aller Modelle: gemalte Farben aus den Eckpunkten, darüber echte Oberflächen aus shaders/flaechen.png.
// COLOR.a kodiert den Glanz: 1 matt, 0.5 Hochglanz, 0 leuchtet.
// UV.x = Oberfläche + 1 (0 = aus der Farbe raten), UV.y = eingebackene Verdeckung (0 hell, 1 ganz dunkel). Beides rechnet tools/verfeinern.gd.
// Nachkommastelle von UV.x: 0 Maserung senkrecht, 0.25 längs x, 0.5 längs z.
// Oberflächen: 0 Lack und Metall, 1 Fels, 2 Holz und Rinde, 3 Laub, 4 Sand und Erde, 5 Schnee und Putz, 6 Leder und Fell, 7 Asphalt,
// 8 Gras, 9 Laubteppich, 10 Pflastersteine, 11 Moos, 12 Metallplatten, 13 Stoff, 14 rissiger Boden, 15 Kristall und Eis.

#include "res://shaders/farbe.gdshaderinc"

global uniform sampler2DArray flaechen : repeat_enable, filter_linear_mipmap;
global uniform vec4 himmel_oben : source_color;
global uniform vec4 himmel_rand : source_color;
global uniform vec4 himmel_boden : source_color;

varying float gloss;
varying float shine;
varying float dark;
varying flat float layer;
varying flat float lies;
varying vec3 spot;   // Lage im Modell in Metern, wandert nicht mit der Bewegung
varying vec3 facing; // Richtung im Modell
varying vec3 side_x; // Modellachsen im Blickraum, damit die Struktur richtig beleuchtet wird
varying vec3 side_y;
varying vec3 side_z;

vec3 to_linear(vec3 c) {
	return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878);
}

float shine_of(float a) {
	return clamp(1.0 - a * 2.0, 0.0, 1.0);
}

float gloss_of(float a) {
	return a >= 0.5 ? (1.0 - a) * 2.0 : 0.0;
}

// Aus der Farbe die wahrscheinlichste Oberfläche raten (für Teile ohne eigene Angabe).
float layer_of(vec3 c, float a) {
	if (a < 0.8) {
		return 0.0;
	}
	float high = max(c.r, max(c.g, c.b));
	float low = min(c.r, min(c.g, c.b));
	float rich = high > 0.0 ? (high - low) / high : 0.0;
	if (rich < 0.2) {
		return high > 0.8 ? 5.0 : 1.0;
	}
	if (c.g >= c.r && c.g > c.b) {
		return rich > 0.5 && high > 0.75 ? 0.0 : 3.0; // Grelles Grün ist kein Laub, sondern ein Bauklotz
	}
	if (c.r > c.g && c.g > c.b) {
		return high < 0.8 ? 2.0 : (rich < 0.5 ? 4.0 : 0.0);
	}
	return 0.0; // Buntes ist lackiert
}

// Steht am Anfang jeder vertex()-Funktion, bevor sich etwas bewegt.
#define LOOK_START \
	shine = shine_of(COLOR.a); \
	gloss = gloss_of(COLOR.a); \
	layer = UV.x > 0.5 ? floor(UV.x - 0.95) : layer_of(COLOR.rgb, COLOR.a); \
	lies = UV.x > 0.5 ? UV.x - 1.0 - layer : 0.0; \
	dark = UV.y; \
	COLOR.rgb = mix(pigment(to_linear(COLOR.rgb)), to_linear(COLOR.rgb), shine); \
	spot = VERTEX * length(MODEL_MATRIX[1].xyz); \
	facing = NORMAL; \
	side_x = normalize(MODELVIEW_MATRIX[0].xyz); \
	side_y = normalize(MODELVIEW_MATRIX[1].xyz); \
	side_z = normalize(MODELVIEW_MATRIX[2].xyz);
