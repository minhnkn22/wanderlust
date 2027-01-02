shader_type spatial;
render_mode world_vertex_coords, diffuse_lambert;
// Still or slow water over a bed that is seen as far as the water is clear: lagoons, lakes, canals, pools.
// Opaque on purpose: it needs no second picture of the scene, sorts with everything, and can carry screen-space reflections.
// UV.x is metres from the shore, UV.y metres to the bed below.
#include "../vegetation/vegetation.gdshaderinc"
#include "../water/surface.gdshaderinc"
#include "../finite.gdshaderinc"
#ifdef ANKA_LAGOON_REFLECT
#include "../environment/mirror.gdshaderinc"
#include "../lighting/sky.gdshaderinc"
#endif

// A packed scan of the bed (tools/scan_pack.py), its size in metres, and the bed's colour, linear.
uniform sampler2D bed : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float bed_metres = 2.0;
uniform vec3 bed_tone = vec3(0.6, 0.56, 0.46);
// Share of light lost in each metre, and the colour that deep water sends back.
uniform vec3 loss = vec3(0.35, 0.06, 0.035);
uniform vec3 body = vec3(0.01, 0.07, 0.08);
// Tiles of a pool, metres. Zero for none.
uniform float tiles = 0.0;
// Metres a second at mast height, where it blows to, and how far the edge laps up and down.
uniform float wind = 1.6;
uniform vec2 blows = vec2(0.8, 0.6);
uniform float lap = 0.008;
#ifndef ANKA_CLOUD_CLOCK
#define ANKA_CLOUD_CLOCK
global uniform float anka_cloud_clock;
#endif
#ifdef ANKA_LAGOON_REFLECT
// Toward the sun or moon, whichever shines, and its light on a white card facing it.
uniform vec3 shines_from = vec3(0.0, 1.0, 0.0);
uniform vec3 shines = vec3(0.0);
uniform float day = 1.0;
// Horizon ring around the eye from environment/skyline.gd (R: tan(elevation), G: distance m).
uniform sampler2D anka_water_skyline : filter_linear, repeat_enable, hint_default_black;
uniform vec3 town = vec3(0.1);
uniform vec3 town_in_sun = vec3(0.0);
// 1 at night: water body desaturates and waterside lamps draw streaks.
uniform float night = 0.0;
// Nearest waterside lamp per azimuth from environment/skyline.gd (RGB: head world pos, A: intensity).
uniform sampler2D anka_water_lamps : filter_nearest, repeat_disable, hint_default_black;
uniform vec3 lamp_tone : source_color = vec3(1.0, 0.84, 0.63);
// Optional sky white balance, city night-glow dome, and twilight band.
uniform vec3 anka_water_balance = vec3(1.0);
uniform vec3 anka_water_city = vec3(0.0);
uniform vec2 anka_water_city_way = vec2(-0.94, -0.34);
uniform vec3 anka_water_dusk = vec3(0.0);
#endif
varying vec3 at;

// Slopes of many crossing waves of whole physics: long ones run faster. Each fades where a pixel cannot hold it.
vec3 ripples(vec2 p, float seconds, float span) {
	vec2 slope = vec2(0.0);
	float lost = 0.0;
	float height = anka_water_slope(wind);
	float along = atan(blows.y, blows.x);
	// Gusts leave smooth lanes.
	float gust = mix(0.35, 1.25, anka_patch(p - blows * seconds * 0.6, 23.0, 71u) * 0.6 + anka_patch(p - blows * seconds * 0.9, 7.0, 72u) * 0.4);
#ifndef ANKA_WATER_RIPPLES
#define ANKA_WATER_RIPPLES 13
#endif
	// Preserve both original endpoints and the summed slope variance.
	float ratio = ANKA_WATER_RIPPLES == 13 ? 0.74 : pow(0.74, 12.0 / float(ANKA_WATER_RIPPLES - 1));
	float gain = 0.40 * sqrt(13.0 / float(ANKA_WATER_RIPPLES));
	for (int i = 0; i < ANKA_WATER_RIPPLES; i++) {
		float f = float(i);
		float wave = 1.9 * pow(ratio, f);
		float k = 6.2832 / wave;
		// Gravity for the long ones, the water's skin for the short.
		float speed = sqrt(9.81 * k + 7.3e-5 * k * k * k);
		float turn = along + sin(f * 2.399 + 0.7) * 1.35;
		vec2 way = vec2(cos(turn), sin(turn));
		float bent = 1.7 * anka_patch(p + f * 13.0, wave * 5.0, uint(80 + i));
		float share = exp2(-pow(span * 2.2 / wave, 2.0));
		float steep = height * gust * gain;
		slope += way * cos(dot(p, way) * k - speed * seconds + f * 1.9 + bent * 3.0) * steep * share;
		lost += steep * steep * 0.5 * (1.0 - share * share);
	}
	return vec3(slope, sqrt(lost));
}

#ifdef ANKA_LAGOON_REFLECT
vec3 anka_water_air(vec3 w_view) {
	float w_low = max(w_view.y, 0.0);
	float w_dir = 0.55 + 0.45 * dot(normalize(w_view.xz + 1e-5), anka_water_city_way);
	vec3 w_c = anka_water_city * (exp(-w_low * 5.5) * w_dir + 0.07) * step(0.0, w_view.y);
	if (anka_water_dusk.b > 0.0 && w_view.y >= 0.0) {
		float w_west = 0.5 + 0.5 * dot(normalize(w_view.xz + 1e-5), normalize(anka_sun_dir.xz + 1e-5));
		vec3 w_band = vec3(1.05, 0.62, 0.55) * anka_water_dusk.b * exp(-w_low * 9.0) * w_west * w_west;
		w_c += anka_water_dusk * (0.75 + 0.75 * exp(-w_low * 2.5)) * (0.6 + 0.4 * w_west) + w_band;
	}
	return w_c;
}

vec3 anka_water_open_air(vec3 w_n, vec3 w_eye, float w_hidden) {
	vec2 w_toward = normalize(w_eye.xz + 1e-5);
	vec3 w_sum = vec3(0.0);
	float w_all = 0.0;
#ifndef ANKA_WATER_RAYS
#define ANKA_WATER_RAYS 5
#endif
	for (int w_i = 0; w_i < ANKA_WATER_RAYS; w_i++) {
		bool w_center = abs(2 * w_i + 1 - ANKA_WATER_RAYS) <= 1;
		float w_t = (float(w_i) + 0.5) / float(ANKA_WATER_RAYS) * 2.0 - 1.0;
		vec3 w_r = reflect(-w_eye, normalize(w_n + vec3(w_toward.x, 0.0, w_toward.y) * w_hidden * w_t * 2.2));
		w_r.y = max(abs(w_r.y), 0.002);
		vec3 w_c = w_center ? anka_sky(w_r, true) : anka_atmosphere(w_r);
		w_c = (w_c + anka_water_air(w_r)) * anka_water_balance;
		vec2 w_there = textureLod(anka_water_skyline, vec2(atan(w_r.z, w_r.x) / 6.2831853, 0.5), 0.0).rg;
		float w_up = w_r.y / max(length(w_r.xz), 1e-3);
		float w_under = 1.0 - smoothstep(w_there.r * 0.75 - 0.004, w_there.r * 1.12 + 0.004 + w_hidden * 0.5, w_up);
		vec4 w_air = anka_distance(w_r, w_there.g);
		vec3 w_wall = town + town_in_sun * max(-dot(normalize(w_r.xz + 1e-5), normalize(anka_sun_dir.xz + 1e-5)), 0.0);
		w_c = mix(w_c, mix(w_wall, w_air.rgb * anka_water_balance, w_air.a), w_under * step(1e-4, w_there.r));
		float w_weight = exp(-2.4 * w_t * w_t) * (w_center ? 1.5 : 1.0);
		w_sum += w_c * w_weight;
		w_all += w_weight;
	}
	return w_sum / w_all;
}

float anka_water_streaks(vec3 w_n, vec3 w_eye, vec3 w_here, float w_hidden) {
	int w_all = textureSize(anka_water_lamps, 0).x;
	float w_turn = fract(atan(-w_eye.z, -w_eye.x) / 6.2831853) * float(w_all);
	float w_rough = w_hidden * w_hidden + 0.0002;
	float w_sum = 0.0;
	for (int w_i = -2; w_i <= 2; w_i++) {
		vec4 w_lamp = texelFetch(anka_water_lamps, ivec2((int(w_turn) + w_i + w_all) % w_all, 0), 0);
		vec3 w_to = w_lamp.xyz - w_here;
		float w_far = dot(w_to, w_to);
		float w_lean = max(dot(normalize(w_to * inversesqrt(w_far) + w_eye), w_n), 1e-3);
		w_lean *= w_lean;
		float w_win = 1.0 - smoothstep(1.2, 2.0, abs(float(w_i) + 0.5 - fract(w_turn)));
		w_sum += w_lamp.w / w_far * exp(-(1.0 - w_lean) / w_lean / (2.0 * w_rough)) / (w_lean * w_lean) * w_win;
	}
	return min(w_sum / (8.0 * w_rough * max(dot(w_n, w_eye), 0.08)), 12.0);
}
#endif

void vertex() {
	VERTEX.y += lap * sin(anka_cloud_clock * 0.9 + dot(VERTEX.xz, vec2(0.11, 0.07))) * (1.0 - smoothstep(0.0, 6.0, UV.x));
	at = VERTEX;
}

void fragment() {
	vec3 here = anka_finite(at);
	// Metres from the shore and to the bed, which have no value where the place has none.
	vec2 shore = anka_somewhere(at) ? UV : vec2(10.0, 1.0);
	vec3 eye = normalize(CAMERA_POSITION_WORLD - here);
	float span = anka_bounded(max(length(dFdx(here.xz)), length(dFdy(here.xz))));
	vec3 wave = ripples(here.xz, anka_cloud_clock, span);
	// The shore stills them.
	wave *= smoothstep(-0.2, 1.6, shore.x) * 0.8 + 0.2;
	vec3 n = normalize(vec3(-wave.x, 1.0, -wave.y));
	n = anka_water_visible(n, eye, wave.z);
	float deep = max(shore.y, 0.0);
	// Where the bent ray meets the bed.
	vec3 down = refract(-eye, n, 0.75);
	vec2 spot = here.xz + down.xz / max(-down.y, 0.3) * deep;
	vec3 got = texture(bed, spot / bed_metres).rgb;
	vec3 floor_ = bed_tone * (0.55 + 0.9 * got.b) * mix(0.86, 1.1, anka_patch(spot, 5.0, 90u));
	if (tiles > 0.0) {
		vec2 e = abs(fract(spot / tiles) - 0.5);
		float seen = span / tiles;
		floor_ *= 1.0 - 0.3 * smoothstep(0.46 - seen, 0.5, max(e.x, e.y)) * (1.0 - smoothstep(0.15, 0.6, seen));
	}
	// Light that the ripples gather on the bed.
	float a = anka_patch(spot * 1.0 + anka_cloud_clock * vec2(0.13, 0.07), 0.55, 91u);
	float b = anka_patch(spot * 1.13 - anka_cloud_clock * vec2(0.09, 0.12), 0.47, 92u);
	float net = pow(max(1.0 - abs(a - b) * 1.6, 0.0), 9.0);
#ifdef ANKA_LAGOON_REFLECT
	floor_ *= 1.0 + (net - 0.32) * 0.75 * smoothstep(0.05, 0.5, deep) * (1.0 - smoothstep(0.06, 0.35, span)) * exp(-deep * loss.g * 4.0) * day;
#else
	floor_ *= 1.0 + (net - 0.32) * 0.75 * smoothstep(0.05, 0.5, deep) * (1.0 - smoothstep(0.06, 0.35, span)) * exp(-deep * loss.g * 4.0);
#endif
	float path = deep * (1.0 / max(-down.y, 0.3) + 1.25);
	vec3 through = exp(-loss * path);
	// Sand at the waterline is wet, and so darker.
	floor_ *= mix(0.62, 0.8, smoothstep(0.0, 0.5, deep));
	vec3 colour = floor_ * through + body * (1.0 - through);
#ifdef ANKA_LAGOON_REFLECT
	colour = mix(colour, vec3(dot(colour, vec3(0.2126, 0.7152, 0.0722))) * vec3(0.85, 1.0, 1.12), night * 0.6);
#endif
	float mirror = anka_water_fresnel(dot(n, eye), wave.z);
	ALBEDO = colour * (1.0 - mirror);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
#ifdef ANKA_LAGOON_REFLECT
	vec3 w_seen;
	if (anka_mirror_on > 0.5) {
		float w_dice = fract(52.9829189 * fract(dot(floor(FRAGCOORD.xy), vec2(0.06711056, 0.00583715))) + anka_mirror_turn);
		w_seen = anka_mirror_seen(n, eye, wave.z + 0.006, w_dice, VIEW_MATRIX, PROJECTION_MATRIX);
	} else {
		w_seen = anka_water_open_air(n, eye, wave.z + 0.006);
		w_seen += lamp_tone * anka_water_streaks(n, eye, here, wave.z) * night;
	}
	// Cox-Munk glitter path for sun or moon.
	vec3 w_half = normalize(shines_from + eye);
	float w_c = max(dot(w_half, n), 1e-3);
	float w_spread = wave.z * wave.z + 0.0007;
	float w_facets = exp(-(1.0 - w_c * w_c) / (w_c * w_c) / (2.0 * w_spread)) / (2.0 * PI * w_spread * w_c * w_c * w_c * w_c);
	w_seen += min(shines * PI * w_facets / (4.0 * max(dot(n, eye), 0.08)) * step(0.0, shines_from.y), vec3(24.0)) * 0.5;
	EMISSION = w_seen * mirror;
	SPECULAR = 0.0;
	ROUGHNESS = 1.0;
#else
	ROUGHNESS = clamp(sqrt(0.0009 + wave.z * wave.z * 1.6), 0.03, 0.4);
	// F0 of water is 0.02.
	SPECULAR = 0.25;
#endif
}
