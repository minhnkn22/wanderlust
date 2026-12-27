// The simple renderer, which is also the one of a browser, keeps colours as a screen shows them: pictures and colours marked source_color come as they were painted, and ALBEDO, EMISSION
// and a sky's COLOR are taken for screen colours too. The full renderer works in light. simple.gd puts these two around both ends of a shader that reckons in light.
#ifndef ANKA_SIMPLE
#define ANKA_SIMPLE
vec3 anka_to_light(vec3 c) { return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878); }
vec4 anka_to_light(vec4 c) { return vec4(anka_to_light(c.rgb), c.a); }
vec3 anka_to_screen(vec3 c) {
	c = max(c, vec3(0.0));
	return mix(1.055 * pow(c, vec3(0.41667)) - 0.055, 12.92 * c, lessThan(c, vec3(0.0031308)));
}
#endif
