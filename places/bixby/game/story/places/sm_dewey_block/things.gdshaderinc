// Plain paint and signs out of one picture, lit as the rest of the block: a fence, a rail and a sign are one draw. Its alpha is how rough the paint is.
// Sees to OUTPUT_IS_SRGB itself: display/simple_files.gd of the engine is to leave it alone.
#include "res://story/places/sm_dewey/block.gdshaderinc"
uniform sampler2D sheet : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;

void vertex() {
	at = VERTEX;
	baked = COLOR;
}

void fragment() {
	float open = sky_of(baked);
	sunlit = sun_of(baked);
	vec4 paint = texture(sheet, UV);
	ALBEDO = as_asked(seen_as_light(paint).rgb*mix(mix(vec3(1.03, 1.02, .82), vec3(1., 1.01, .94), open), vec3(1.), sunlit));
	ROUGHNESS = paint.a;
	SPECULAR = .45*mix(.35, 1., open);
	mirrors = SPECULAR*.08;
	AO = open;
	AO_LIGHT_AFFECT = 0.;
#ifdef LEAVES
	// Grass and agaves are seen from both sides, and some of the light comes through.
	NORMAL = normalize(mat3(VIEW_MATRIX)*vec3(0., 1., 0.)+NORMAL*(FRONT_FACING ? .6 : -.6));
#endif
}
