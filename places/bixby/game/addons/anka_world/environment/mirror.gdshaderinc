// What environment/mirror.gd has drawn from under a level surface, read where a ripple or film throws the eye.
// Include in fragment() of a level spatial shader (paving/laid.gdshader, lagoon/still.gdshader).
uniform sampler2D anka_mirror_picture : filter_linear, repeat_disable, hint_default_black;
uniform float anka_mirror_on = 0.0;
// Per-frame phase for temporal upscalers (0 when static).
uniform float anka_mirror_turn = 0.0;
const int ANKA_MIRROR_RAYS = 20;

// `n` is the surface normal and `eye` the unit vector toward the camera, both in world space.
// `hidden` is the RMS slope of sub-pixel ripples or grain: it stretches lights toward the eye.
// `dice` is a per-pixel value in [0, 1).
vec3 anka_mirror_seen(vec3 n, vec3 eye, float hidden, float dice, mat4 view, mat4 projection) {
	vec2 m_toward = normalize(eye.xz + 1e-5);
	vec3 m_sum = vec3(0.0);
	float m_all = 0.0;
	for (int m_i = 0; m_i < ANKA_MIRROR_RAYS; m_i++) {
		float m_t = (float(m_i) + dice) / float(ANKA_MIRROR_RAYS) * 2.0 - 1.0;
		vec3 m_tilted = normalize(n + vec3(m_toward.x, 0.0, m_toward.y) * hidden * m_t * 2.2);
		vec3 m_r = reflect(-eye, m_tilted);
		// A ray that would dip below the surface meets the next wave and bounces upward.
		m_r.y = max(abs(m_r.y), 0.002);
		vec4 m_proj = projection * vec4((view * vec4(m_r.x, -m_r.y, m_r.z, 0.0)).xyz, 1.0);
		vec2 m_uv = m_proj.xy / max(m_proj.w, 1e-4) * 0.5 + 0.5;
		// Projection counts downward like textures; left and right match the mirrored camera.
		m_uv = clamp(vec2(1.0 - m_uv.x, m_uv.y), vec2(0.002), vec2(0.998));
		float m_weight = exp(-2.4 * m_t * m_t);
		// Clamp HDR spikes so a single bright point does not break into a row of dots.
		m_sum += min(textureLod(anka_mirror_picture, m_uv, 0.0).rgb, vec3(9.0)) * m_weight;
		m_all += m_weight;
	}
	return m_sum / m_all;
}
