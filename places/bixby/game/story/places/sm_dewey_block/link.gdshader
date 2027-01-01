shader_type spatial;
render_mode cull_disabled, blend_mix, depth_draw_never;
// Sees to OUTPUT_IS_SRGB itself: display/simple_files.gd of the engine is to leave it alone.
// Woven wire, drawn from its layout in metres: lozenges of 6 cm. Where they are finer than a pixel what is left of them is the share of the view that they cover.
#include "res://story/places/sm_dewey/block.gdshaderinc"
uniform vec3 tint = vec3(.37);

void vertex() {
	at = VERTEX;
	baked = COLOR;
}

void fragment() {
	float open = sky_of(baked);
	sunlit = sun_of(baked);
	vec2 p = vec2(UV.x+UV.y, UV.x-UV.y)/.085;
	vec2 wide = max(fwidth(p), vec2(1e-4));
	float thick = .072;
	vec2 away = abs(fract(p)-.5);
	vec2 line = clamp((thick*.5-away)/wide+.5, 0., 1.)*min(vec2(1.), thick/wide+.0);
	vec2 sharp = mix(line, vec2(thick*1.1), smoothstep(.35, .9, wide));
	ALBEDO = as_asked(tint*mix(.75, 1., sunlit));
	ALPHA = clamp(1.-(1.-sharp.x)*(1.-sharp.y), 0., 1.)*.92;
	ROUGHNESS = .6;
	SPECULAR = .3;
	mirrors = .02;
	AO = open;
	AO_LIGHT_AFFECT = 0.;
}
