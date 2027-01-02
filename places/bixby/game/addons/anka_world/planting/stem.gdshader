shader_type spatial;
render_mode world_vertex_coords;
// Bark: a scan packed by tools/scan_pack.py in the colour of the real stem, with rings for a palm.
#include "sway.gdshaderinc"
#include "../lamplight.gdshaderinc"
#include "../environment/foliage.gdshaderinc"

// Without a scan it is smooth.
uniform sampler2D scan : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tone : source_color = vec3(0.4, 0.36, 0.31);
uniform float metres = 1.0;
// Leaf scars round a palm: metres apart, 0 for none.
uniform float rings = 0.0;
varying vec2 share;
varying float open;
varying float high;
varying vec3 at;
varying vec3 out_;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	share = anka_share(root);
	open = COLOR.b;
	high = VERTEX.y - root.y;
	out_ = NORMAL;
	VERTEX = anka_bend(VERTEX, root, COLOR, length(MODEL_MATRIX[1].xyz) * 10.0, anka_cloud_clock);
	at = VERTEX;
}

void fragment() {
	vec3 got = texture(scan, UV / vec2(1.0, metres)).rgb;
#ifdef ANKA_RICH_FOLIAGE
	float worn = smoothstep(0.3, 0.75, texture(scan, vec2(UV.x + 0.37, UV.y / metres * 0.19)).b);
	vec3 colour = tone * (0.12 + 1.75 * got.b);
	colour = mix(colour, dot(colour, vec3(0.3, 0.55, 0.15)) * vec3(1.62, 1.55, 1.4), 0.35 + 0.5 * worn);
#else
	vec3 colour = tone * (0.35 + 1.3 * got.b);
#endif
	if (rings > 0.0) {
		float r = UV.y / rings + 0.12 * sin(UV.x * 6.2832);
		float near = smoothstep(0.5, 0.15, fwidth(r));
#ifdef ANKA_RICH_FOLIAGE
		colour *= 1.0 - 0.55 * near * smoothstep(0.32, 0.5, abs(fract(r) - 0.5));
#else
		colour *= 1.0 - 0.38 * near * smoothstep(0.32, 0.5, abs(fract(r) - 0.5));
#endif
	}
	// Only after the pictures are read: a pixel given up earlier leaves its neighbours without the step from which the size of the copy is found.
	if (!anka_mine(share, FRAGCOORD.xy)) discard;
	// Splashed earth and moss at the foot.
	colour *= mix(vec3(0.62, 0.62, 0.5), vec3(1.0), smoothstep(0.0, 0.55, high + 0.25 * got.b));
	ALBEDO = colour;
	NORMAL_MAP = vec3(got.rg, 1.0);
	NORMAL_MAP_DEPTH = 0.9;
	EMISSION = colour * 0.55 * anka_lamplight((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
	ROUGHNESS = 0.88;
	SPECULAR = 0.25;
	AO = mix(0.25, 1.0, open) * anka_field_surface(at, normalize(out_)).x;
}
