// Gemeinsames Aussehen aller Modelle.
// Farbe aus den Eckpunkten, Alpha kodiert die Oberfläche: 1 matt, 0.5 Hochglanz, 0 leuchtet.

varying float gloss;
varying float shine;

vec3 to_linear(vec3 c) {
	return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878);
}

float shine_of(float a) {
	return clamp(1.0 - a * 2.0, 0.0, 1.0);
}

float gloss_of(float a) {
	return a >= 0.5 ? (1.0 - a) * 2.0 : 0.0;
}
