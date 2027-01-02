// Shared graded air, depth-fog continuity and outer horizon melt for far_country shaders.
// Included after lighting/sky.gdshaderinc when ANKA_FC_AIR is defined.
uniform float anka_fc_air_scale = 1.0;
// Optional LightRig depth-fog match: x = begin (m), y = end (m), z = curve, w = density (0 = off).
uniform vec4 anka_fc_depth_fog = vec4(70.0, 1600.0, 0.6, 0.0);
// Linear colour matching LightRig environment.fog_light_color when depth fog is active.
uniform vec3 anka_fc_depth_col = vec3(0.0);
// Optional outer horizon melt distance in metres (start_m, end_m). y <= x disables.
uniform vec2 anka_fc_horizon_fade = vec2(0.0, 0.0);

vec4 anka_fc_fog(vec3 fc_view, float fc_path) {
	vec4 fc_far = anka_graded_distance(fc_view, fc_path * anka_fc_air_scale);
	vec3 fc_haze = anka_graded_haze(fc_view);
	if (anka_fc_depth_fog.w > 0.0) {
		float fc_t = clamp((fc_path - anka_fc_depth_fog.x) / max(anka_fc_depth_fog.y - anka_fc_depth_fog.x, 1.0), 0.0, 1.0);
		float fc_da = pow(fc_t, max(anka_fc_depth_fog.z, 0.05)) * anka_fc_depth_fog.w;
		float fc_blend = smoothstep(anka_fc_depth_fog.y * 0.65, anka_fc_depth_fog.y * 2.2, fc_path);
		vec3 fc_dcol = mix(anka_fc_depth_col, fc_haze, fc_blend);
		float fc_a = max(fc_da, fc_far.a);
		float fc_use_far = smoothstep(fc_da, fc_da + 0.15, fc_far.a);
		fc_far = vec4(mix(fc_dcol, fc_far.rgb, fc_use_far), fc_a);
	}
	if (anka_fc_horizon_fade.y > anka_fc_horizon_fade.x) {
		float fc_melt = smoothstep(anka_fc_horizon_fade.x, anka_fc_horizon_fade.y, fc_path);
		fc_far.rgb = mix(fc_far.rgb, fc_haze, fc_melt);
		fc_far.a = mix(fc_far.a, 1.0, fc_melt);
	}
	return fc_far;
}
