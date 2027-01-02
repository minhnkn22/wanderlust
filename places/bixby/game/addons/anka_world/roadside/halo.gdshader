shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
// Soft halo thrown back by damp/hazy air around each street lamp (roadside/lamps.gd).
// One camera-facing quad per lamp, soft-faded where it meets walls or ground.
// Complements roadside/star.gdshader, which keeps the lamp head crisp at long distance.
uniform vec3 tone : source_color = vec3(1.0, 0.85, 0.65);
uniform float night = 0.0;
// Air dampness multiplier: 1.0 on a hazy evening, 2.0+ in rain.
uniform float damp = 1.0;
uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;
varying float share;

void vertex() {
	vec3 head = MODEL_MATRIX[3].xyz;
	vec3 view_mid = (VIEW_MATRIX * vec4(head, 1.0)).xyz;
	float away = length(view_mid);
	float wide = 5.2 + away * 0.012;
	share = smoothstep(1.5, 7.0, away) * exp(-away / 420.0);
	VERTEX = inverse(mat3(MODEL_MATRIX)) * (INV_VIEW_MATRIX * vec4(VERTEX.xy * wide, 0.0, 0.0)).xyz;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float d = textureLod(depth, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 behind = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, d) * 2.0 - 1.0, 1.0);
#else
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
#endif
	float room = clamp((VERTEX.z - behind.z / behind.w) / 2.5 + 0.35, 0.0, 1.0);
	// Inverse-square point light integrated along a line of sight falls off as 1/r.
	float glow = (1.0 / (r + 0.035) - 1.0 / 1.035) * (1.0 - smoothstep(0.45, 1.0, r));
	ALBEDO = tone * night * damp * share * glow * room;
}
