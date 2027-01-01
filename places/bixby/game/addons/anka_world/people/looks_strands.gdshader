shader_type spatial;
render_mode cull_disabled;
// Loose strands of hair, cut out of a picture, in another colour: player.gd, dress().
#include "looks.gdshaderinc"
uniform float roughness = 0.79;
uniform float specular = 0.24;

void fragment() {
	vec4 strand = texture(picture, UV);
	vec3 worn = looks_worn(strand.rgb, texture(parts, UV), OUTPUT_IS_SRGB);
	ALPHA = strand.a;
	ALPHA_SCISSOR_THRESHOLD = 0.35;
	ROUGHNESS = roughness;
	SPECULAR = specular;
	vec3 lit = worn * glow * 0.6;
	ALBEDO = OUTPUT_IS_SRGB ? looks_screen(worn) : worn;
	EMISSION = OUTPUT_IS_SRGB ? looks_screen(lit) : lit;
}
