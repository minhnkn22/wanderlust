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
	// Scale homogeneous w instead of xyz so clip w stays at the actual
	// pane depth. Perspective interpolation then matches the rain mesh.
	vec4 eye = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	if (interior) eye.w = cabin_depth_fraction(VERTEX, MODELVIEW_MATRIX);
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
