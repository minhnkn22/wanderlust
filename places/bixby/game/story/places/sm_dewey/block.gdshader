shader_type spatial;
render_mode cull_back;
// Sees to OUTPUT_IS_SRGB itself: display/simple_files.gd of the engine is to leave it alone.
#include "block.gdshaderinc"
uniform vec3 tint = vec3(.5);
uniform float roughness = .9;
uniform float shine = .5;
uniform float metres = 1.;
uniform float worn = 0.;
uniform float lift = 0.;
uniform float least = 0.;   // half a pixel for a metre of distance: a wire never gets thinner than one
uniform vec3 glow = vec3(0.);
uniform bool windows = false;
uniform vec3 sky_tone = vec3(.3, .4, .6);
uniform sampler2D picture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool rough_relief = false;
uniform vec3 mean = vec3(1.);
uniform sampler2D land : source_color, hint_default_black, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D grit : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

void vertex() {
	at = VERTEX;
	baked = COLOR;
	if (least > 0.) VERTEX += NORMAL*max(least*length((MODELVIEW_MATRIX*vec4(VERTEX, 1.)).xyz)-.012, 0.);
	if (lift > 0.) VERTEX.y += lift*length((MODELVIEW_MATRIX*vec4(VERTEX, 1.)).xyz);
}

void fragment() {
	vec2 p = plan(at);
	vec4 seen = flat_ground ? texture(shade, from_above(p)) : baked;
	float open = sky_of(seen);
	sunlit = sun_of(seen);
	if (flat_ground) {
		vec2 by_car = under_car(at);
		sunlit *= by_car.x;
		open *= by_car.y;
	}
	vec3 c = seen_as_light(texture(picture, UV/metres)).rgb/mean;
	// A second, larger look at the same picture, so that nobody sees it repeat.
	c *= mix(vec3(1.), seen_as_light(texture(picture, UV.yx/metres*.173+.37)).rgb/mean, .45);
	c = tint*mix(vec3(1.), c, step(mean.r, .999));
	if (worn > 0.) {
		float g = seen_as_light(texture(grit, p*.55)).r*1.4+seen_as_light(texture(grit, p.yx*.071)).r*2.2;
		float gone = smoothstep(.62, .95, g*worn+.12);
		c = mix(c*(.86+.14*seen_as_light(texture(grit, p*.9)).r*2.), seen_as_light(texture(land, from_above(p))).rgb*.95, gone);
	}
	if (rough_relief) {
		vec2 s = texture(relief, UV/metres).rg*2.-1.;
		vec3 t = normalize(dFdx(VERTEX)*dFdy(UV).y-dFdy(VERTEX)*dFdx(UV).y);
		vec3 b = cross(NORMAL, t);
		if (dot(b, dFdx(VERTEX)*dFdx(UV).y+dFdy(VERTEX)*dFdy(UV).y) < 0.) b = -b;
		vec3 k = NORMAL+(t*s.x+b*s.y)*.9;
		if (dot(k, k) > 0.) NORMAL = normalize(k);
	}
	if (windows) {
		// Slats behind the glass, and the sky in it: clear above, trees and houses as far up as they stand.
		c *= .78+.22*smoothstep(.1, .35, abs(fract(at.y/.052)-.5)*2.);
		vec3 r = reflect(-(INV_VIEW_MATRIX*vec4(VIEW, 0.)).xyz, (INV_VIEW_MATRIX*vec4(NORMAL, 0.)).xyz);
		float f = .045+.955*pow(1.-clamp(dot(NORMAL, VIEW), 0., 1.), 5.);
		float wave = sin(r.x*9.+at.z*.7)*.05+sin(r.z*17.+at.x)*.03;
		EMISSION = sky_tone*f*mix(.16, 1.25, smoothstep(.10, .26, r.y+wave));
	}
	// Where little sky is seen, the light has come back from sunlit walls and ground, and is warmer than the sky's.
	ALBEDO = as_asked(c*mix(mix(vec3(1.03, 1.02, .82), vec3(1., 1.01, .94), open), vec3(1.), sunlit));
	ROUGHNESS = roughness;
	SPECULAR = shine*mix(.35, 1., open);
	mirrors = SPECULAR*.08;
	AO = open;
	AO_LIGHT_AFFECT = 0.;
	if (night > 0.) {
		float lit = windows ? step(.62, fract(sin(dot(floor(at/2.7), vec3(12.99, 78.23, 37.7)))*43758.5)) : 1.;
		EMISSION += glow*night*lit;
	}
	EMISSION = as_asked(EMISSION);
}
