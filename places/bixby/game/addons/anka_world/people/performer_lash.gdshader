shader_type spatial;
// Brows and lashes of a performer: a quarter of a pixel each, so they are blended over the skin. Whatever lies in front has been drawn by then.
render_mode cull_disabled, depth_draw_never;
#define ANKA_LASH
#include "performer_hair.gdshaderinc"
