shader_type spatial;
// The marine layer: air heavy with water between two heights, seen from above, below or inside. One triangle over the picture asks how far away everything is.
// The pinned ground, sea and far trees write FOG of their own, so the scene's height fog never reaches them, and their haze knows no height.
render_mode unshaded, blend_mix, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#define ANKA_SKY_NO_CLOUDS
#include "res://addons/anka_world/lighting/sky.gdshaderinc"

uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
// Soft lumps, the same on every side.
uniform sampler2D lumps : filter_linear_mipmap, repeat_enable, hint_default_white;
// World height of the sea, then the layer's foot and head above that, and how soft its head is.
uniform vec4 heights = vec4(0.0, 0.0, 215.0, 24.0);
// Extinction per metre inside.
uniform float thick = 0.0;
// Way inland (x, z), the eye's metres inland of the shore, and how far inland the layer comes. Negative: off the coast.
uniform vec4 shore = vec4(1.0, 0.0, 0.0, 0.0);
// What lies at the world's zero on the map of the lumps, in metres. The wind moves it.
uniform vec2 anchor = vec2(0.0);
// Light of the whole sky and of the sun on something white.
uniform vec3 sky_light = vec3(0.5);
uniform vec3 sun_light = vec3(1.0);
// Metres before the eye that stay clear, so that a road can be read.
uniform float clear = 90.0;

const int STEPS = 4;
const float FAR = 60000.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
	// A reflection probe's square pictures bring no depth.
	if (abs(abs(PROJECTION_MATRIX[0][0]) - 1.0) < 0.001 && abs(abs(PROJECTION_MATRIX[1][1]) - 1.0) < 0.001) POSITION = vec4(2.0, 2.0, 2.0, 1.0);
}

// Metres of full layer below height h, foot and head both soft.
float below(float h, float foot, float head) {
	vec2 s = vec2(max(heights.w * 0.6, 1.0), heights.w);
	vec2 u = clamp((vec2(h) - vec2(foot, head)) / s, vec2(-30.0), vec2(30.0));
	vec2 soft = s * log(1.0 + exp(u)) + max(vec2(h) - vec2(foot, head) - 30.0 * s, vec2(0.0));
	return soft.x - soft.y;
}

void fragment() {
	float raw = textureLod(depth_map, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 seen = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, raw) * 2.0 - 1.0, 1.0);
#else
	vec4 seen = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
#endif
	vec4 at = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 0.5, 1.0);
	vec3 way = normalize(mat3(INV_VIEW_MATRIX) * (at.xyz / at.w));
	vec3 eye = CAMERA_POSITION_WORLD;
	float far = raw <= 0.0 ? FAR : min(length(seen.xyz / seen.w), FAR);
	float up = eye.y - heights.x;
	// Depth is coarse at the horizon, where the sea is known to be level.
	if (way.y < -1.0e-5) far = min(far, max(up, 1.0) / -way.y);
	// The part of the way that lies between foot and head.
	float low = heights.y - 4.0 * heights.w, high = heights.z + 5.0 * heights.w;
	float from = clear, to = far;
	float climb = abs(way.y) < 1.0e-5 ? 1.0e-5 : way.y;
	vec2 cut = (vec2(low, high) - up) / climb;
	from = max(from, min(cut.x, cut.y));
	to = min(to, max(cut.x, cut.y));
	if (to <= from) discard;
	float deep = 0.0;
	float lit = 0.0;
	float share = 0.0;
	float away = 0.0;
	float a = from;
	float long = to - from;
	// Short pieces first: what is near moves most.
	for (int i = 0; i < STEPS; i++) {
		float b = from + long * (float(i + 1) * float(i + 1)) / float(STEPS * STEPS);
		float mid = 0.5 * (a + b);
		vec2 p = eye.xz + way.xz * mid;
		vec2 map = p + anchor;
		// As smooth as the piece is long, or each row of the picture asks another lump and the bank at the horizon falls into stripes.
		float big = textureLod(lumps, map / 7300.0, log2(1.0 + (b - a) / 200.0)).r;
		float small = textureLod(lumps, map.yx / 1900.0 + 0.37, log2(1.0 + (b - a) / 60.0)).r;
		// Edge on and far away it is one bank and no longer lumps.
		float lump = mix(big * 0.65 + small * 0.35, 0.56, 0.96 * smoothstep(1800.0, 10000.0, mid));
		float inland = shore.z + dot(p - eye.xz, shore.xy);
		// Its edge is torn, thicker out at sea.
		float there = 1.0 - smoothstep(-1300.0, 1300.0, inland - shore.w - (lump - 0.5) * 5200.0);
		there *= smoothstep(0.33, 0.64, lump + 0.10 * (1.0 - smoothstep(-9000.0, 0.0, inland)));
		if (there > 0.001) {
			float head = heights.z + (lump - 0.5) * 2.6 * heights.w;
			float ha = up + way.y * a, hb = up + way.y * b;
			float full;
			if (abs(hb - ha) < 0.5) {
				float h = 0.5 * (ha + hb);
				full = (below(h + 1.0, heights.y, head) - below(h - 1.0, heights.y, head)) * 0.5;
			} else full = (below(hb, heights.y, head) - below(ha, heights.y, head)) / (hb - ha);
			float piece = clamp(full, 0.0, 1.0) * there * thick * (b - a);
			float weight = exp(-deep) * (1.0 - exp(-piece));
			// Its head stands in the light, what lies below in its shade.
			float h = clamp(up + way.y * (way.y < 0.0 ? max(a, from) : mid), heights.y, head);
			lit += weight * exp(-(head - h) * thick * 1.6) * (0.72 + 0.56 * small);
			away += weight * mid;
			share += weight;
			deep += piece;
		}
		a = b;
	}
	float gone = 1.0 - exp(-deep);
	if (gone < 0.002) discard;
	lit /= max(share, 1.0e-4);
	away /= max(share, 1.0e-4);
	vec3 level = normalize(vec3(way.x, max(way.y, 0.03), way.z));
	// Drops throw light forward: it glows toward the sun.
	float toward = max(dot(way, anka_sun_dir), 0.0);
	float glow = 0.05 + 0.22 * pow(toward, 5.0) + 0.30 * pow(toward, 24.0);
	float slant = max(anka_sun_dir.y, 0.0);
	vec3 colour = mix(anka_atmosphere(level), sky_light * 0.62, 0.55) * mix(0.85, 1.0, lit);
	// Light that has come through a deck is white and even, not dark.
	lit = mix(0.42, 1.0, lit);
	colour += sun_light * lit * (0.20 * slant + 0.08 * smoothstep(-0.02, 0.12, anka_sun_dir.y) + glow * 0.5);
	// By day drops scatter all colours alike. A low sun keeps its own.
	colour = mix(colour, vec3(dot(colour, vec3(0.2126, 0.7152, 0.0722))) * vec3(0.98, 1.0, 1.03), 0.75 * smoothstep(0.12, 0.45, slant));
	// The clear air between it and the eye.
	colour = anka_aerial(colour, level, away);
	ALBEDO = colour;
	ALPHA = gone;
}
