shader_type spatial;
#ifdef ANKA_FC_AIR
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
#else
render_mode unshaded, cull_disabled, shadows_disabled;
#endif
// Horizon haze band bridging the outer edge of the far country to eye level.
#define ANKA_SKY_NO_CLOUDS
#include "res://addons/anka_world/lighting/sky.gdshaderinc"

void fragment() {
	ALBEDO = vec3(0.0);
#ifdef ANKA_FC_AIR
	FOG = vec4(anka_graded_haze((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz), 1.0);
#else
	FOG = vec4(anka_haze((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz), 1.0);
#endif
}
