shader_type spatial;
render_mode cull_back;
// Sees to OUTPUT_IS_SRGB itself: display/simple_files.gd of the engine is to leave it alone.
#include "block.gdshaderinc"
// The ground seen from above gives colour and shade, a scan of asphalt the grain that the eye wants underfoot.
uniform sampler2D land : source_color, hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D kinds : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform sampler2D grit : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grit_relief : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float grit_mean = .17;

void vertex() { at = VERTEX; }

void fragment() {
	vec2 p = UV, above = from_above(p);
	vec4 seen = texture(shade, above);
	float open = sky_of(seen);
	vec2 by_car = under_car(at);
	sunlit = sun_of(seen)*by_car.x;
	open *= by_car.y;
	vec3 k = texture(kinds, above).rgb;
	float road = k.r, hard = k.g, soil = clamp(1.-road-hard, 0., 1.);
	float fine = seen_as_light(texture(grit, p/.9)).r/grit_mean, broad = seen_as_light(texture(grit, mat2(vec2(.8, .6), vec2(-.6, .8))*p/2.7)).r/grit_mean;
	float grain = mix(fine, broad, .35);
	vec3 c = seen_as_light(texture(land, above)).rgb;
	// A packed picture has its greys pink in one square and green in the next: on the road its brightness counts, and little of its colour.
	c = mix(c, vec3(1., 1., .97)*dot(c, vec3(.3, .6, .1)), road*.82);
	c *= mix(1., grain, road*.85+hard*.25+soil*.95);
	// Tufts and crumbs: soil is never one colour.
	c *= mix(vec3(1.), mix(vec3(1.18, 1.08, .86), vec3(.72, .74, .70), smoothstep(.6, 1.5, broad)), soil*.55);
	vec2 s = (texture(grit_relief, p/.9).rg*2.-1.)*(road*.8+soil*1.3+hard*.2);
	s += (texture(grit_relief, p.yx/4.7).rg*2.-1.)*soil*1.1;
	vec3 n = normalize(vec3(s.x*east.x+s.y*south.x, 0., s.x*east.y+s.y*south.y)*.8+vec3(0., 1., 0.));
	vec3 flat_n = normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
	NORMAL = normalize(mat3(VIEW_MATRIX)*normalize(flat_n+n-vec3(0., 1., 0.)));
	ALBEDO = as_asked(c*mix(mix(vec3(1.03, 1.02, .82), vec3(1., 1.01, .94), open), vec3(1.), sunlit));
	ROUGHNESS = mix(.98, .82, road);
	SPECULAR = mix(.2, .45, road)*mix(.35, 1., open);
	mirrors = SPECULAR*.08;
	AO = open;
	AO_LIGHT_AFFECT = 0.;
}
