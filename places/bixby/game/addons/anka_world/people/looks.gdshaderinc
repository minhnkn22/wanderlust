// Other colours for what a picture shows, with its folds, seams and shading kept. Four parts at most, one in each channel of `parts`.
// What a spot has more or less of than the middle of its part stays; only the middle is another.
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D parts : filter_linear_mipmap, repeat_enable;
// Sees to OUTPUT_IS_SRGB itself: display/simple_files.gd is to leave it alone.
// All in light, not as a screen shows it. `paint`: the colour wanted, and how much of it (0 leaves the picture as it is).
uniform vec4 paint[4];
// `middle`: what the picture has, and how much its own hues count (skin: 1, cloth: 0).
uniform vec4 middle[4];
// The depth of folds (1: as they are), and the brightest spot as a share of the colour.
uniform vec2 depth[4];
// Light from one side that a lamp of the engine's would have to give, such as that of a window. 0 costs nothing to look at.
uniform vec3 glow = vec3(0.0);
uniform vec3 glow_from = vec3(0.0, 0.0, 1.0);

vec3 looks_light(vec3 c) { return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThanEqual(c, vec3(0.04045))); }
vec3 looks_screen(vec3 c) { return mix(1.055 * pow(c, vec3(0.41667)) - 0.055, 12.92 * c, lessThan(c, vec3(0.0031308))); }

// What the picture shows at a spot, in the colours wanted, and in light whichever renderer it is.
vec3 looks_worn(vec3 was, vec4 share, bool screen) {
	if (screen) was = looks_light(was);
	vec3 now = was;
	for (int i = 0; i < 4; i++) {
		float much = share[i] * paint[i].a;
		vec3 more = was / max(middle[i].rgb, vec3(0.0005));
		more = mix(vec3(dot(more, vec3(0.3333))), more, middle[i].a);
		more = min(pow(max(more, vec3(0.0001)), vec3(depth[i].x)), vec3(depth[i].y));
		now += (paint[i].rgb * more - was) * much;
	}
	return max(now, vec3(0.0));
}
