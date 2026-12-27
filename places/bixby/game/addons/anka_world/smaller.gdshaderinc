// How far down its row of smaller copies a picture is read, as textureQueryLod(map, uv).x says. The simple renderer, which is the browser's, has no such question.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
float anka_steps(vec2 pixels, vec2 uv) {
	vec2 a = dFdx(uv) * pixels, b = dFdy(uv) * pixels;
	float p = dot(a, a), q = dot(b, b);
	// Filtered across a slant, up to four to one.
	return 0.5 * log2(max(max(min(p, q), max(p, q) / 16.0), 1e-8));
}
#define ANKA_SMALLER(map, uv) anka_steps(vec2(textureSize(map, 0)), uv)
#else
#define ANKA_SMALLER(map, uv) textureQueryLod(map, uv).x
#endif
