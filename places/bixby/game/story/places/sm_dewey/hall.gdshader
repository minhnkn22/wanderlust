shader_type spatial;
// The shared area: kitchen and living room.
render_mode ambient_light_disabled, fog_disabled, cull_back;
// It sees to OUTPUT_IS_SRGB itself.
#define HALL
#include "furnished.gdshaderinc"
