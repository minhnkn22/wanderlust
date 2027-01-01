shader_type spatial;
render_mode cull_back;
#include "bars.gdshaderinc"
// Bars and rails of a fence near by, out of Grounds.bars(). COLOR as in ware.gdshader. UV2: metres along the bay, that of a bar's middle for all of its corners, and how thick it is.
varying vec3 at;
varying flat float dice;
varying float along;
varying flat float thick;
varying flat mat4 model;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	dice = anka_bar_dice(MODEL_MATRIX);
	along = UV2.x;
	thick = UV2.y;
	model = MODEL_MATRIX;
	// A bar goes as a whole. A rail is long, and is cut where the pane takes over. Shadows always have all of them.
	if (!IN_SHADOW_PASS && thick < 0.03 && anka_bar_far(MODEL_MATRIX, along, thick, CAMERA_POSITION_WORLD, PROJECTION_MATRIX, VIEWPORT_SIZE)) VERTEX = vec3(0.0);
}

void fragment() {
	if (!IN_SHADOW_PASS && thick >= 0.03 && anka_bar_far(model, along, thick, CAMERA_POSITION_WORLD, PROJECTION_MATRIX, VIEWPORT_SIZE)) discard;
	vec3 out_ = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	AO = anka_field_surface(at, out_).x;
	float low = anka_bar_low(at.y);
	ALBEDO = anka_bar_paint(COLOR.rgb, dice, clamp(out_.y, 0.0, 1.0), low);
	ROUGHNESS = clamp(COLOR.a + 0.15 * low, 0.2, 1.0);
	EMISSION = ALBEDO * anka_lamplight(at, CAMERA_POSITION_WORLD);
}
