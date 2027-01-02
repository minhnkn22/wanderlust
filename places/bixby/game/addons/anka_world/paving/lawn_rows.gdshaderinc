// Grazing-angle lawn tuft rows evaluated procedurally from the existing scan array (paving/laid.gdshader).
// Avoids flat smeared scans along a lawn at 12..95 m without adding geometry or texture samplers.
const float ANKA_LAWN_ROW = 0.27;

float anka_lawn_rows(sampler2DArray lr_blades, float lr_layer, vec2 lr_p, vec3 lr_way, float lr_high, float lr_fine) {
	bool lr_turn = abs(lr_way.x) < abs(lr_way.z);
	vec2 lr_at = lr_turn ? lr_p.yx : lr_p;
	vec2 lr_run = (lr_turn ? lr_way.zx : lr_way.xz) / max(lr_way.y, 0.008);
	float lr_ahead = lr_run.x > 0.0 ? 1.0 : -1.0;
	float lr_each = ANKA_LAWN_ROW / max(abs(lr_run.x), 1.0e-4);
	float lr_number = floor(lr_at.x / ANKA_LAWN_ROW);
	float lr_in = lr_at.x / ANKA_LAWN_ROW - lr_number;
	float lr_first = lr_ahead > 0.0 ? 1.0 - lr_in : lr_in;
	float lr_size = max(log2(max(lr_fine, 1.0e-5) / 0.9 * float(textureSize(lr_blades, 0).x)), 0.0);
	float lr_soft = max(lr_fine * 0.8, 0.004);
	float lr_i = floor(lr_high / lr_each - lr_first);
	float lr_left = 1.0, lr_light = 0.0;
	for (int lr_n = 0; lr_n < 4; lr_n++) {
		if (lr_i < 0.0 || lr_left < 0.08) {
			break;
		}
		float lr_rise = (lr_first + lr_i) * lr_each;
		float lr_k = lr_number + (lr_ahead > 0.0 ? 1.0 + lr_i : -lr_i);
		float lr_s = lr_at.y + lr_run.y * lr_rise;
		float lr_told = textureLod(lr_blades, vec3(vec2(lr_s / 0.9 + lr_k * 0.618, lr_k * 0.377), lr_layer), lr_size).b;
		float lr_top = lr_high * clamp(0.62 + (lr_told - 0.5) * 3.2, 0.12, 1.0);
		float lr_much = lr_left * smoothstep(-lr_soft, lr_soft, lr_top - lr_rise);
		lr_light += lr_much * mix(0.72, 1.42, clamp(lr_rise / max(lr_top, 1.0e-4), 0.0, 1.0)) * (0.82 + 0.36 * fract(lr_k * 0.754 + floor(lr_s * 3.1) * 0.569));
		lr_left -= lr_much;
		lr_i -= 1.0;
	}
	return lr_light + lr_left * 0.68;
}
