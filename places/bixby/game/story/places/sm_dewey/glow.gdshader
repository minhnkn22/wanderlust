shader_type spatial;
// What shines by itself: lamp glass, the television, the clock.
render_mode ambient_light_disabled, fog_disabled;
#include "res://addons/anka_world/roomlight/roomlight.gdshaderinc"
uniform vec3 tint = vec3(1.);
uniform sampler2D picture : source_color, hint_default_white, filter_linear_mipmap, repeat_disable;
uniform int kind = 0; // 0 lamp, 1 television, 2 clock
uniform float power = 1.;
uniform float minutes = 486.;
varying vec3 facing;

float bar(vec2 p, vec2 middle, vec2 half_size) {
	vec2 d = abs(p-middle)-half_size;
	return 1.-smoothstep(-.01, .012, max(d.x, d.y));
}

// Seven bars in a cell of 1 by 1.7, y down.
float digit(vec2 p, int n) {
	int on = int[10](119, 36, 93, 109, 46, 107, 123, 37, 127, 111)[n];
	float s = 0.;
	if ((on & 1) != 0) s += bar(p, vec2(.5, .15), vec2(.27, .055));
	if ((on & 2) != 0) s += bar(p, vec2(.16, .5), vec2(.055, .27));
	if ((on & 4) != 0) s += bar(p, vec2(.84, .5), vec2(.055, .27));
	if ((on & 8) != 0) s += bar(p, vec2(.5, .85), vec2(.27, .055));
	if ((on & 16) != 0) s += bar(p, vec2(.16, 1.2), vec2(.055, .27));
	if ((on & 32) != 0) s += bar(p, vec2(.84, 1.2), vec2(.055, .27));
	if ((on & 64) != 0) s += bar(p, vec2(.5, 1.55), vec2(.27, .055));
	return min(s, 1.);
}

void vertex() {
	facing = NORMAL;
}

void fragment() {
	vec3 c;
	if (kind == 2) {
		int m = int(minutes);
		int hour = (m/60+11)%12+1;
		vec2 p = vec2(UV.x*5.6-.25, UV.y*2.3-.3);
		float s = 0.;
		if (hour > 9) s += digit(p, 1);
		s += digit(p-vec2(1.15, 0.), hour%10)+digit(p-vec2(2.8, 0.), (m%60)/10)+digit(p-vec2(3.95, 0.), m%10);
		s += bar(p, vec2(2.47, .55), vec2(.06))+bar(p, vec2(2.47, 1.15), vec2(.06));
		c = vec3(.004)+vec3(.30, 1., .42)*s*power;
	} else {
		vec3 drawn = texture(picture, UV).rgb;
		if (OUTPUT_IS_SRGB) drawn = to_linear(drawn);
		c = tint*drawn*power;
		// Opal glass is brighter where one looks into its middle.
		if (kind == 0) c *= mix(.55, 1., pow(clamp(dot(normalize(NORMAL), VIEW), 0., 1.), .7));
	}
	ALBEDO = vec3(0.);
	SPECULAR = 0.;
	ROUGHNESS = 1.;
	EMISSION = OUTPUT_IS_SRGB ? to_emission(c) : c;
}
