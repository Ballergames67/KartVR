// Gemeinsame Farbstimmung aller Flächen.

// Satte Spielzeugfarben werden zu natürlichen Pigmenten: etwas entsättigt, Grün wärmer und dunkler.
vec3 pigment(vec3 c) {
	float grey = dot(c, vec3(0.3, 0.55, 0.15));
	float green = clamp((c.g - max(c.r, c.b)) * 2.2, 0.0, 1.0);
	c = mix(vec3(grey), c, 0.84 - green * 0.2);
	c = mix(c, c * vec3(1.55, 0.92, 0.6), green);
	return c * mix(0.82, 1.0, grey);
}
