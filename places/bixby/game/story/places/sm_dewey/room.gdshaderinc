// Sees to OUTPUT_IS_SRGB itself: display/simple_files.gd of the engine is to leave it alone.
// A furnished room in baked light: colour, relief, and gloss that shows the room itself.
// No lamp of the scene shines in here. The sun never does at any hour of the story: the windows look north-north-west, and the kitchen's west-south-west.
#include "res://addons/anka_world/roomlight/roomlight.gdshaderinc"
uniform vec3 tint = vec3(1.);
uniform float roughness = .5;
uniform float metal = 0.;
uniform float scale = 1.;
uniform float relief_scale = 1.;
uniform float relief_depth = 0.;
uniform sampler2D picture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D light_page : hint_default_black, filter_linear, repeat_disable;
uniform sampler2D tint_page : hint_default_white, filter_linear, repeat_disable;
uniform sampler2D sky_a : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform sampler2D lamp_a : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform sampler2D sky_b : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform sampler2D lamp_b : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform vec3 light_scale = vec3(1.);
uniform float reach = 4.;
uniform vec3 low_a; uniform vec3 high_a; uniform vec3 eye_a;
uniform vec3 low_b; uniform vec3 high_b; uniform vec3 eye_b;
uniform vec3 dewey_sky = vec3(1.);
uniform vec3 dewey_lamp = vec3(1.);
uniform vec3 dewey_pool = vec3(1.); // the third channel: pools of the downlights
uniform vec3 dewey_screen = vec3(0.); // what the television adds, seen only by an eye used to the dark
varying vec3 at;
varying vec3 facing;

vec3 mirrored(sampler2D from_sky, sampler2D from_lamp, vec3 d, float lod) {
	vec2 uv = vec2(atan(d.x, -d.z)/TAU+.5, .5-asin(clamp(d.y, -1., 1.))/PI);
	vec3 a = textureLod(from_sky, uv, lod).rgb, b = textureLod(from_lamp, uv, lod).rgb;
	return (a*a*dewey_sky+b*b*dewey_lamp)*reach;
}

// Where a ray from p along d meets the room's walls, seen from the place where the panorama was taken.
vec3 boxed(vec3 p, vec3 d, vec3 low, vec3 high, vec3 eye) {
	vec3 inside = clamp(p, low+.01, high-.01);
	vec3 far = max((high-inside)/max(d, vec3(1e-5)), vec3(0.));
	vec3 back = max((low-inside)/min(d, vec3(-1e-5)), vec3(0.));
	vec3 t = mix(back, far, step(vec3(0.), d));
	return normalize(inside+d*min(t.x, min(t.y, t.z))-eye);
}
