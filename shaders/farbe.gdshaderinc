// Gemeinsame Farbstimmung aller Flächen.

// Alle Shader rechnen mit linearen Farben. Auf der Brille kommen sie so an, im Browser (Compatibility-Renderer)
// dagegen in sRGB und müssen auch so wieder hinaus. Jede Farbe von außen geht deshalb durch farbe_ein,
// jede Ausgabe an ALBEDO, EMISSION und COLOR im Himmel durch farbe_aus.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
vec3 farbe_ein(vec3 c) {
	return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878);
}

vec3 farbe_aus(vec3 c) {
	return max(vec3(1.055) * pow(max(c, vec3(0.0)), vec3(0.416666667)) - vec3(0.055), vec3(0.0));
}
#else
#define farbe_ein(c) (c)
#define farbe_aus(c) (c)
#endif

// Satte Spielzeugfarben werden zu natürlichen Pigmenten: etwas entsättigt, Grün wärmer und dunkler.
vec3 pigment(vec3 c) {
	float grey = dot(c, vec3(0.3, 0.55, 0.15));
	float green = clamp((c.g - max(c.r, c.b)) * 2.2, 0.0, 1.0);
	c = mix(vec3(grey), c, 0.84 - green * 0.2);
	c = mix(c, c * vec3(1.55, 0.92, 0.6), green);
	return c * mix(0.82, 1.0, grey);
}
