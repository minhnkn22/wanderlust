shader_type spatial;
// A wire a centimetre thick is thinner than a point of the picture from eight metres on, and flickers. This never lets it get thinner than that: it is drawn as broad as a point and lets as much of
// what lies behind through as a thin one would. The mesh is a tube whose normals look outwards, as tools/kerbside/things.py makes it.
render_mode unshaded, cull_back, depth_draw_never, shadows_disabled, fog_disabled;

uniform vec3 tint : source_color = vec3(0.03, 0.03, 0.032);
// The tube's own radius in metres, and how many points of the picture it takes at least from side to side.
uniform float radius = 0.011;
// A tube of three sides looks three quarters as broad as it is thick from the side, so less than 1.4 leaves gaps.
uniform float least = 1.5;
varying float shows;

void vertex() {
	vec4 seen = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	float point = 2.0 * max(-seen.z, 0.05) / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	float wide = max(radius, point * least * 0.5);
	shows = radius / wide;
	VERTEX += NORMAL * (wide - radius);
}

void fragment() {
	ALBEDO = tint;
	ALPHA = shows;
}
