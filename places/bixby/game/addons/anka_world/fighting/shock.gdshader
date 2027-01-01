shader_type canvas_item;
render_mode unshaded, blend_disabled;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
#include "res://addons/anka_world/fighting/shock.gdshaderinc"

void fragment() {
	vec2 aspect = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	float crest;
	vec2 source = wave_source(SCREEN_UV, aspect, crest);
	vec3 base = textureLod(scene, source, 0.0).rgb;
	COLOR = vec4(base + vec3(0.045, 0.040, 0.032) * crest, 1.0);
}
