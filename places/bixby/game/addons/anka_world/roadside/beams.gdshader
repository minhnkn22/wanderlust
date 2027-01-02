shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled, cull_disabled;
// Night headlight beams, tail-lamp ground glow and lamp halos for passing traffic (roadside/beams.gd).
// Colour and strength arrive in COLOR.rgb; INSTANCE_CUSTOM.x selects shape:
//   0 = camera-facing lamp halo, 1 = road low-beam patch ahead, 2 = tail-lamp patch behind.
uniform float damp = 1.0;
uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;
varying flat vec3 tone;
varying flat float lies;

void vertex() {
	lies = INSTANCE_CUSTOM.x;
	tone = COLOR.rgb;
	if (lies < 0.5) {
		VERTEX = inverse(mat3(MODEL_MATRIX)) * (INV_VIEW_MATRIX * vec4(VERTEX.xy * length(MODEL_MATRIX[0].xyz), 0.0, 0.0)).xyz;
	}
}

void fragment() {
	if (lies > 1.5) {
		// Tail-lamp glow on the road right behind the vehicle, fading out over ~3 m.
		ALBEDO = tone * smoothstep(0.0, 0.16, UV.y) * exp(-UV.y * UV.y * 4.0) * (1.0 - smoothstep(0.6, 1.0, UV.y)) * (1.0 - smoothstep(0.1, 0.5, abs(UV.x - 0.5)));
	} else if (lies > 0.5) {
		// Low-beam pool ahead of the bumper (UV.y == 0 at bumper).
		float far = UV.y * 17.0 + 0.6;
		float side = abs(UV.x - 0.5) * 9.0;
		float wide = 0.75 + far * 0.2;
		float side_off = max(side - 0.4, 0.0) / wide;
		ALBEDO = tone * smoothstep(0.6, 3.5, far) / (1.0 + far * far * 0.02) * exp(-(side_off * side_off)) * (1.0 - smoothstep(0.5, 1.0, UV.y));
	} else {
		float r = length(UV - 0.5) * 2.0;
		float d = textureLod(depth, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		vec4 behind = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, d) * 2.0 - 1.0, 1.0);
#else
		vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
#endif
		float room = clamp((VERTEX.z - behind.z / behind.w) / 0.6 + 1.0, 0.0, 1.0);
		ALBEDO = tone * damp * (1.0 / (r + 0.05) - 1.0 / 1.05) * (1.0 - smoothstep(0.4, 1.0, r)) * room;
	}
}
