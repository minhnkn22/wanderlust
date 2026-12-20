shader_type spatial;
render_mode cull_disabled, depth_draw_never;

// Juniper's solarGlass edge, in the baked car frame before the hinge turns.
#include "res://window_edge.gdshaderinc"
uniform bool interior;
uniform vec3 tint : source_color;
uniform float opacity;
uniform float metal;
uniform float rough;
varying vec3 pane;

void vertex() {
	pane = VERTEX;
	// Reused exterior glass intersects the detailed front trim. Keep the
	// projected silhouette, but depth-test behind the pillar in the cabin.
	vec4 eye = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (interior) eye.xyz *= CABIN_DEPTH;
	POSITION = PROJECTION_MATRIX * eye;
}

void fragment() {
	float edge = window_edge(pane.z);
	if (pane.y > edge) discard;
	float rim = smoothstep(edge - 0.006, edge - 0.002, pane.y);
	ALBEDO = mix(tint, vec3(0.34, 0.52, 0.56), rim);
	ALPHA = mix(opacity, 0.86, rim);
	METALLIC = metal;
	ROUGHNESS = rough;
}
