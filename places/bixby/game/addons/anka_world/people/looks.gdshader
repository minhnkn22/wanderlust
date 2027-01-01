shader_type spatial;
// A figure in other colours: player.gd, dress(). Skin, cloth and the hair painted on a head.
#include "looks.gdshaderinc"
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float relief_depth = 1.0;
uniform float roughness = 0.79;
uniform float specular = 0.24;

void fragment() {
	vec3 worn = looks_worn(texture(picture, UV).rgb, texture(parts, UV), OUTPUT_IS_SRGB);
	NORMAL_MAP = texture(relief, UV).xyz;
	NORMAL_MAP_DEPTH = relief_depth;
	ROUGHNESS = roughness;
	SPECULAR = specular;
	vec3 side = normalize((VIEW_MATRIX * vec4(glow_from, 0.0)).xyz);
	// It reaches round a shoulder, as that of a window does.
	float round_ = 0.5 + 0.5 * dot(normalize(NORMAL), side);
	vec3 lit = worn * glow * round_ * round_;
	ALBEDO = OUTPUT_IS_SRGB ? looks_screen(worn) : worn;
	EMISSION = OUTPUT_IS_SRGB ? looks_screen(lit) : lit;
}
