// Close-up blade-and-clover sward for lawns at one's feet (paving/laid.gdshader).
// Packed into one RG8 texture (`anka_sward`: R = blades, G = clover) so paved grounds stay within 11 samplers in Compatibility.
uniform sampler2D anka_sward : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
// How much close-up sward is drawn (0 = off / low-cost tier).
uniform float anka_sward_strength = 0.0;

float anka_sward_dice(vec2 sw_cell) {
	sw_cell = fract(sw_cell * vec2(0.1031, 0.1030) + 0.37);
	sw_cell += dot(sw_cell, sw_cell.yx + 33.33);
	return fract((sw_cell.x + sw_cell.y) * sw_cell.x);
}

float anka_sward_soft(vec2 sw_p, float sw_wide) {
	sw_p /= sw_wide;
	vec2 sw_i = floor(sw_p), sw_f = fract(sw_p);
	sw_f = sw_f * sw_f * (3.0 - 2.0 * sw_f);
	return mix(mix(anka_sward_dice(sw_i), anka_sward_dice(sw_i + vec2(1.0, 0.0)), sw_f.x), mix(anka_sward_dice(sw_i + vec2(0.0, 1.0)), anka_sward_dice(sw_i + 1.0), sw_f.x), sw_f.y);
}

// `sw_plain`: mean lawn colour. `sw_way`: unit vector to eye. `sw_seen`: metres per pixel. `sw_place`: 0..1 wear noise.
vec3 anka_sward_look(vec3 sw_plain, vec2 sw_p, vec3 sw_way, float sw_seen, float sw_place, mat2 sw_pixel) {
	vec2 sw_leans = sw_way.xz / max(sw_way.y, 0.05);
	sw_leans /= max(1.0, length(sw_leans) * 0.35);
	const mat2 SW_TURN = mat2(vec2(0.88, 0.475), vec2(-0.475, 0.88));
	vec2 sw_q = SW_TURN * sw_p / 1.28, sw_lean = SW_TURN * sw_leans / 1.28;
	mat2 sw_grad = SW_TURN * sw_pixel * (1.0 / 1.28);
	float sw_usual = textureLod(anka_sward, sw_q, 10.0).r;
	float sw_tip = max(textureGrad(anka_sward, sw_q + sw_lean * 0.022, sw_grad[0], sw_grad[1]).r, textureGrad(anka_sward, sw_q * 1.13 + 0.37, sw_grad[0] * 1.13, sw_grad[1] * 1.13).r * 0.62) / max(sw_usual, 0.05);
	float sw_thin = smoothstep(0.56, 0.78, sw_place);
	vec3 sw_grass = sw_plain * mix(vec3(0.84, 0.92, 0.8), vec3(1.12, 1.04, 0.92), clamp(sw_tip - 0.4, 0.0, 1.0)) * clamp(pow(max(sw_tip, 0.0), 1.25) * 0.98, 0.14, 2.6);
	sw_grass *= mix(vec3(1.0), vec3(1.85, 1.32, 1.05), smoothstep(0.7, 0.82, anka_sward_soft(sw_p, 0.021)) * (0.25 + 0.75 * sw_thin) * (1.0 - smoothstep(0.002, 0.006, sw_seen)));
	sw_grass = mix(sw_grass, vec3(0.135, 0.098, 0.062) * (0.7 + 0.5 * sw_tip), sw_thin * (1.0 - smoothstep(0.55, 1.25, sw_tip)) * 0.85);
	float sw_grows = smoothstep(0.57, 0.7, anka_sward_soft(sw_p + 31.0, 1.7) * 0.62 + anka_sward_soft(sw_p, 0.38) * 0.38) * (1.0 - sw_thin);
	float sw_leaf = textureGrad(anka_sward, sw_q * 0.91 + sw_lean * 0.03, sw_grad[0] * 0.91, sw_grad[1] * 0.91).g;
	sw_grass = mix(sw_grass * mix(1.0, 0.75, sw_grows), sw_plain * vec3(0.8, 1.03, 0.82) * clamp(sw_leaf * 2.1, 0.0, 1.9), sw_grows * smoothstep(0.1, 0.3, sw_leaf));
	return sw_grass * mix(0.95, 1.2, 1.0 - sw_way.y) * mix(vec3(0.94, 0.98, 0.96), vec3(1.16, 1.08, 1.02), smoothstep(0.45, 0.75, sw_place));
}

// Older callers supply only metres per pixel. Use that footprint in both directions.
vec3 anka_sward_look(vec3 sw_plain, vec2 sw_p, vec3 sw_way, float sw_seen, float sw_place) {
	return anka_sward_look(sw_plain, sw_p, sw_way, sw_seen, sw_place, mat2(vec2(sw_seen, 0.0), vec2(0.0, sw_seen)));
}
