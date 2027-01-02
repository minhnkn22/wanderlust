shader_type spatial;
// Coastal marine layer / sea mist: water-laden air between a soft base and cloud top,
// seen from above, below or inside. One full-screen triangle reads scene depth and
// integrates 4 quadratic steps through the slab, blending with light_rig.gd's clear
// and overcast sky and aerial fog. Works in both Forward+ and Compatibility (WebGL 2).
render_mode unshaded, blend_mix, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
#define ANKA_SKY_NO_CLOUDS
#include "res://addons/anka_world/lighting/sky.gdshaderinc"

uniform sampler2D anka_mist_depth : hint_depth_texture, filter_nearest, repeat_disable;
// Tileable low-frequency billow noise.
uniform sampler2D anka_mist_lumps : filter_linear_mipmap, repeat_enable, hint_default_white;
// x: sea level (world Y), y: layer base above sea (m), z: layer top above sea (m), w: soft edge thickness (m).
uniform vec4 anka_mist_heights = vec4(0.0, 0.0, 220.0, 24.0);
// Extinction coefficient inside the bank (m^-1). Koschmieder visibility V = 2.996 / sigma.
uniform float anka_mist_thick = 0.0;
// xy: unit inland direction in world XZ, z: eye's signed metres inland of shore, w: reach inland (m; negative = offshore).
uniform vec4 anka_mist_shore = vec4(1.0, 0.0, 0.0, 0.0);
// World-origin offset into the drifting billow map (metres), shifted by wind.
uniform vec2 anka_mist_anchor = vec2(0.0);
// Diffuse sky light and sun radiance arriving at the top of the bank (linear).
uniform vec3 anka_mist_sky_light = vec3(0.5);
uniform vec3 anka_mist_sun_light = vec3(1.0);
// Metres immediately in front of the eye left clear so near surfaces stay readable.
uniform float anka_mist_clear = 60.0;
// x: half-width of the ragged inland edge (m), y: spatial scale of billows (1.0 = regional coast).
uniform vec2 anka_mist_edge = vec2(1300.0, 1.0);

const int ANKA_MIST_STEPS = 4;
const float ANKA_MIST_FAR = 60000.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
	// Reflection probe cubemap faces are 90-degree squares without valid scene depth.
	if (abs(abs(PROJECTION_MATRIX[0][0]) - 1.0) < 0.001 && abs(abs(PROJECTION_MATRIX[1][1]) - 1.0) < 0.001) {
		POSITION = vec4(2.0, 2.0, 2.0, 1.0);
	}
}

// Integral of the soft slab occupancy from -inf to height h_val.
float anka_mist_below(float h_val, float foot_h, float head_h) {
	vec2 softness = vec2(max(anka_mist_heights.w * 0.6, 1.0), max(anka_mist_heights.w, 1.0));
	vec2 u_val = clamp((vec2(h_val) - vec2(foot_h, head_h)) / softness, vec2(-30.0), vec2(30.0));
	vec2 soft_val = softness * log(1.0 + exp(u_val)) + max(vec2(h_val) - vec2(foot_h, head_h) - 30.0 * softness, vec2(0.0));
	return soft_val.x - soft_val.y;
}

void fragment() {
	if (anka_mist_thick <= 1.0e-6) {
		discard;
	}
	float raw_depth = textureLod(anka_mist_depth, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	bool hit_sky = raw_depth >= 0.99999;
	vec4 seen_view = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, raw_depth) * 2.0 - 1.0, 1.0);
#else
	bool hit_sky = raw_depth <= 0.00001;
	vec4 seen_view = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw_depth, 1.0);
#endif
	vec4 clip_mid = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, 0.5, 1.0);
	vec3 ray_dir = normalize(mat3(INV_VIEW_MATRIX) * (clip_mid.xyz / clip_mid.w));
	vec3 eye_pos = CAMERA_POSITION_WORLD;
	float far_dist = hit_sky ? ANKA_MIST_FAR : min(length(seen_view.xyz / seen_view.w), ANKA_MIST_FAR);
	float eye_up = eye_pos.y - anka_mist_heights.x;
	// Clamp downward rays to the level sea surface where depth precision is coarse.
	if (ray_dir.y < -1.0e-5 && eye_up > 0.0) {
		far_dist = min(far_dist, eye_up / -ray_dir.y);
	}
	float soft_w = max(anka_mist_heights.w, 1.0);
	float slab_low = anka_mist_heights.y - 4.0 * soft_w;
	float slab_high = anka_mist_heights.z + 5.0 * soft_w;
	float t_from = max(anka_mist_clear, 0.0);
	float t_to = far_dist;
	float climb = abs(ray_dir.y) < 1.0e-5 ? (ray_dir.y < 0.0 ? -1.0e-5 : 1.0e-5) : ray_dir.y;
	vec2 slab_cut = (vec2(slab_low, slab_high) - eye_up) / climb;
	t_from = max(t_from, min(slab_cut.x, slab_cut.y));
	t_to = min(t_to, max(slab_cut.x, slab_cut.y));
	if (t_to <= t_from) {
		discard;
	}

	float edge_hw = max(anka_mist_edge.x, 20.0);
	float lump_scale = max(anka_mist_edge.y, 0.05);
	float big_span = 7300.0 * lump_scale;
	float small_span = 1900.0 * lump_scale;
	float opt_depth = 0.0;
	float lit_sum = 0.0;
	float weight_sum = 0.0;
	float dist_sum = 0.0;
	float seg_a = t_from;
	float seg_total = t_to - t_from;

	// Quadratic step spacing: fine detail near the eye, broad bank toward the horizon.
	for (int idx = 0; idx < ANKA_MIST_STEPS; idx++) {
		float frac = float(idx + 1) / float(ANKA_MIST_STEPS);
		float seg_b = t_from + seg_total * frac * frac;
		float seg_len = seg_b - seg_a;
		float seg_mid = 0.5 * (seg_a + seg_b);
		vec2 xz_pos = eye_pos.xz + ray_dir.xz * seg_mid;
		vec2 map_pos = xz_pos + anka_mist_anchor;
		// Filter billow noise to the segment length to avoid horizon banding.
		float big_n = textureLod(anka_mist_lumps, map_pos / big_span, log2(1.0 + seg_len / (200.0 * lump_scale))).r;
		float small_n = textureLod(anka_mist_lumps, map_pos.yx / small_span + 0.37, log2(1.0 + seg_len / (60.0 * lump_scale))).r;
		float far_smooth = smoothstep(1800.0 * lump_scale, 10000.0 * lump_scale, seg_mid);
		float lump_val = mix(big_n * 0.65 + small_n * 0.35, 0.56, 0.96 * far_smooth);

		float inland_m = anka_mist_shore.z + dot(xz_pos - eye_pos.xz, anka_mist_shore.xy);
		float torn_shift = (lump_val - 0.5) * (edge_hw * 4.0);
		float present = 1.0 - smoothstep(-edge_hw, edge_hw, inland_m - anka_mist_shore.w - torn_shift);
		float sea_boost = 1.0 - smoothstep(-edge_hw * 6.9, 0.0, inland_m);
		present *= smoothstep(0.33, 0.64, lump_val + 0.10 * sea_boost);

		if (present > 0.001) {
			float head_h = anka_mist_heights.z + (lump_val - 0.5) * 2.6 * soft_w;
			float h_a = eye_up + ray_dir.y * seg_a;
			float h_b = eye_up + ray_dir.y * seg_b;
			float occupancy;
			if (abs(h_b - h_a) < 0.5) {
				float h_m = 0.5 * (h_a + h_b);
				occupancy = (anka_mist_below(h_m + 1.0, anka_mist_heights.y, head_h) - anka_mist_below(h_m - 1.0, anka_mist_heights.y, head_h)) * 0.5;
			} else {
				occupancy = (anka_mist_below(h_b, anka_mist_heights.y, head_h) - anka_mist_below(h_a, anka_mist_heights.y, head_h)) / (h_b - h_a);
			}
			float piece_tau = clamp(occupancy, 0.0, 1.0) * present * anka_mist_thick * seg_len;
			float seg_w = exp(-opt_depth) * (1.0 - exp(-piece_tau));
			float sample_h = clamp(eye_up + ray_dir.y * (ray_dir.y < 0.0 ? max(seg_a, t_from) : seg_mid), anka_mist_heights.y, head_h);
			float top_reach = exp(-(head_h - sample_h) * anka_mist_thick * 1.6) * (0.72 + 0.56 * small_n);
			lit_sum += seg_w * top_reach;
			dist_sum += seg_w * seg_mid;
			weight_sum += seg_w;
			opt_depth += piece_tau;
		}
		seg_a = seg_b;
	}

	float alpha_out = 1.0 - exp(-opt_depth);
	if (alpha_out < 0.002) {
		discard;
	}
	float top_lit = lit_sum / max(weight_sum, 1.0e-4);
	float mean_dist = dist_sum / max(weight_sum, 1.0e-4);
	vec3 level_dir = normalize(vec3(ray_dir.x, max(ray_dir.y, 0.03), ray_dir.z));

	// Forward Mie scattering around the sun; dims automatically under weather overcast.
	float open_sky = (1.0 - anka_overcast) * (1.0 - anka_overcast);
	float toward_sun = max(dot(ray_dir, anka_sun_dir), 0.0);
	float fwd_glow = (0.05 + 0.22 * pow(toward_sun, 5.0) + 0.30 * pow(toward_sun, 24.0)) * open_sky;
	float sun_slant = max(anka_sun_dir.y, 0.0);

	vec3 horizon_col = mix(anka_atmosphere(level_dir), anka_overcast_light * 0.43, 1.0 - open_sky);
	vec3 mist_col = mix(horizon_col, anka_mist_sky_light * 0.62, 0.55) * mix(0.85, 1.0, top_lit);
	float diffuse_lit = mix(0.42, 1.0, top_lit);
	mist_col += anka_mist_sun_light * diffuse_lit * (0.20 * sun_slant + 0.08 * smoothstep(-0.02, 0.12, anka_sun_dir.y) + fwd_glow * 0.5);

	// Water droplets scatter neutrally under high sun or overcast; low sun keeps warm gold/peach tones.
	float neutral = mix(0.75 * smoothstep(0.12, 0.45, sun_slant), 0.90, anka_overcast);
	float luma_val = dot(mist_col, vec3(0.2126, 0.7152, 0.0722));
	mist_col = mix(mist_col, vec3(luma_val) * vec3(0.98, 1.0, 1.03), neutral);

	// Foreground air between eye and bank uses the same clear/overcast distance fog as the scene.
	vec4 air_fog = anka_distance(level_dir, mean_dist);
	mist_col = mix(mist_col, air_fog.rgb, air_fog.a);

	ALBEDO = mist_col;
	ALPHA = alpha_out;
}
