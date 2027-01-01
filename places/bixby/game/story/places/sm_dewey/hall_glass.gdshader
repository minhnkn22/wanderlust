shader_type spatial;
// Glass of the shared area.
render_mode ambient_light_disabled, fog_disabled, depth_draw_never, cull_disabled, blend_premul_alpha;
// It sees to OUTPUT_IS_SRGB itself.
#define HALL
#include "pane.gdshaderinc"
