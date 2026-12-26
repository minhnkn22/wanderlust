shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;
// The last strip between the fields and eye level: nothing but air.
#include "res://addons/anka_world/lighting/sky.gdshaderinc"
void fragment() {
	ALBEDO = vec3(0.0);
	FOG = vec4(anka_distance((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz, 1.0).rgb, 1.0);
}
