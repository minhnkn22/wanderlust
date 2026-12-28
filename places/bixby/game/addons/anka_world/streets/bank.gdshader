shader_type spatial;
render_mode cull_back, diffuse_lambert;
// Sees to OUTPUT_IS_SRGB itself: display/simple_files.gd of the engine is to leave it alone.
#include "res://addons/anka_world/roomlight/roomlight.gdshaderinc"
// Bare earth that stands steep: a bank, a bluff, the side of a cutting. COLOR is what an aerial photograph saw, rain has cut runnels straight down into it, and harder layers stand out a little. `wall` of 1: a wall of plain concrete instead.
uniform sampler2D grain : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;     // a scan of grit, `metres` across
uniform float metres = 1.1;
uniform float mean = .17;                   // of the scan, in linear light
uniform float runnels = 1.;
uniform float wall = 0.;
varying vec3 p;
varying vec3 up;

#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
vec3 seen_as_light(vec4 c) { return to_linear(c.rgb); }
vec3 as_asked(vec3 c) { return to_srgb(c); }
#else
vec3 seen_as_light(vec4 c) { return c.rgb; }
vec3 as_asked(vec3 c) { return c; }
#endif

float dice(vec2 q) { return fract(sin(dot(q, vec2(12.99, 78.23)))*43758.5); }
float soft(vec2 q) {
	vec2 i = floor(q), f = fract(q);
	f = f*f*(3.-2.*f);
	return mix(mix(dice(i), dice(i+vec2(1., 0.)), f.x), mix(dice(i+vec2(0., 1.)), dice(i+vec2(1.)), f.x), f.y);
}

// What a steep place looks like from one side. `side` is metres along and metres up. x: how light, y: how deep in a runnel.
vec2 face(vec2 side) {
	float fine = seen_as_light(texture(grain, side/metres)).g/mean;
	float broad = soft(side*vec2(.35, .7));
	if (wall > .5) {
		// Boards of the formwork, and rain that ran down from the top.
		return vec2((.9+.2*broad)*(1.-.22*smoothstep(.5, .95, soft(side*vec2(2.2, .12))))*mix(1., fine, .18), 0.);
	}
	float worn = soft(side*vec2(1.1, .10)+vec2(broad*1.3, 0.))*.65+soft(side*vec2(3.1, .22)+7.)*.35;
	float hollow = runnels*smoothstep(.42, .8, worn);
	float layer = soft(vec2(side.x*.04, side.y*1.3))-.5;
	return vec2((1.-.42*hollow)*(1.+.24*layer)*(.82+.36*broad)*mix(1., fine, .75), hollow);
}

void vertex() {
	p = VERTEX;
	up = NORMAL;
}

void fragment() {
	vec3 n = normalize(up);
	// Seen along both axes and from above, never along the slope's own direction: that turns from one triangle to the next, and whatever is drawn by it with it.
	vec2 turn = pow(abs(n.xz)+1e-3, vec2(4.));
	turn /= turn.x+turn.y;
	vec2 steeply = face(vec2(p.z, p.y))*turn.x+face(vec2(p.x+31., p.y))*turn.y;
	float light = steeply.x;
	if (wall < .5) {
		float flat_ = (.82+.36*soft(p.xz*.45))*mix(1., seen_as_light(texture(grain, p.xz/metres)).g/mean, .75);
		light = mix(flat_, light, smoothstep(.12, .5, 1.-n.y));
	}
	ALBEDO = as_asked(clamp(COLOR.rgb*light, 0., 1.));
	ROUGHNESS = .97;
	SPECULAR = .1;
}
