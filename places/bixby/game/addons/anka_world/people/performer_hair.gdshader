shader_type spatial;
// The hair on a performer's head: cut out, so that it needs no order and casts shadows.
render_mode cull_disabled, alpha_to_coverage;
#include "performer_hair.gdshaderinc"
