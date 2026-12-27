// Sees to OUTPUT_IS_SRGB itself: display/simple_files.gd of the engine is to leave it alone.
#include "res://addons/anka_world/roomlight/roomlight.gdshaderinc"
// The street in the light of the sky's rig. What stands between a place and the sun of the morning, noon and evening is baked, and so is how much sky it sees:
// into the colours of points, or for what lies on the ground into one picture from above.
uniform vec3 when = vec3(1., 0., 0.);      // how much of each of the three hours it is
uniform float night = 0.;
uniform bool flat_ground = false;
uniform sampler2D shade : hint_default_white, filter_linear, repeat_disable;
uniform vec2 zero; uniform vec2 east; uniform vec2 south;
uniform float half_size = 75.;
varying vec4 baked;
varying vec3 at;
varying float sunlit;
varying float mirrors;    // of light that falls on it straight, what the surface throws back unchanged: .08 of SPECULAR, as in the engine's own light

vec2 plan(vec3 p) { return zero+p.x*east+p.z*south; }
vec2 from_above(vec2 p) { return p/(2.*half_size)+.5; }

// The simple renderer hands out pictures as painted and takes colours as a screen shows them. The full one does both for us.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
vec4 seen_as_light(vec4 c) { return vec4(to_linear(c.rgb), c.a); }
vec3 as_asked(vec3 c) { return to_srgb(c); }
#else
vec4 seen_as_light(vec4 c) { return c; }
vec3 as_asked(vec3 c) { return c; }
#endif

float sun_of(vec4 b) { return clamp(dot(b.rgb, when), 0., 1.); }
float sky_of(vec4 b) { return mix(.06, 1., b.a); }

// The car that moves has no baked shade. Its body is taken for a few boxes on top of one another, on the way to the sun and overhead.
uniform vec4 car = vec4(0., -1000., 0., 1.);   // x, z, sine and cosine of its turn
uniform vec3 sun_way = vec3(0., 1., 0.);
float beside(vec2 q, vec2 half_of, float r) {
	vec2 d = abs(q)-half_of+r;
	return length(max(d, 0.))+min(max(d.x, d.y), 0.)-r;
}
vec2 under_car(vec3 p) {
	vec2 d = p.xz-car.xy;
	if (dot(d, d) > 170.) return vec2(1.);
	vec2 q = vec2(car.w*d.x-car.z*d.y, car.z*d.x+car.w*d.y);
	vec2 w = vec2(car.w*sun_way.x-car.z*sun_way.z, car.z*sun_way.x+car.w*sun_way.z)/max(sun_way.y, .08);
	float hit = 9.;
	for (int i = 0; i < 9; i++) hit = min(hit, beside(q+w*(.28+.08*float(i)), vec2(.94, 2.36), .3));
	for (int i = 0; i < 9; i++) hit = min(hit, beside(q+w*(.98+.055*float(i))-vec2(0., .25), vec2(.84-.022*float(i), 1.9-.11*float(i)), .3));
	return vec2(smoothstep(-.05, .07, hit), mix(.10, 1., smoothstep(-.45, .8, beside(q, vec2(.92, 2.3), .3))));
}

void light() {
	float n = clamp(dot(NORMAL, LIGHT), 0., 1.);
	float reach = LIGHT_IS_DIRECTIONAL ? sunlit : 1.;
	DIFFUSE_LIGHT += n*ATTENUATION*LIGHT_COLOR/PI*reach;
	// A highlight as wide as the engine's own for the same roughness, and of the same strength: rough asphalt must not shine from above.
	float a = max(ROUGHNESS*ROUGHNESS, .03), gloss = 2./(a*a)-2.;
	SPECULAR_LIGHT += pow(clamp(dot(NORMAL, normalize(LIGHT+VIEW)), 0., 1.), gloss)*(gloss+2.)/(8.*PI)*n*ATTENUATION*LIGHT_COLOR*reach*SPECULAR_AMOUNT*mirrors;
}
