shader_type canvas_item;
render_mode blend_disabled, unshaded;
// Opposite-building skyline steepness for narrow-street shade (environment/canyon.gd).
// Drawn once from the town height map (blue channel = building height over ground in metres).
// Left half (UV.x < 0.5): steepness at street level facing +X, -X, +Z, -Z (R, G, B, A).
// Right half (UV.x >= 0.5): steepness drop per metre of elevation between 0 m and 12 m.
uniform sampler2D heights : filter_linear, repeat_disable;
uniform float metres = 1.0;
const float FAR[12] = float[12](4.5, 7.0, 10.0, 14.0, 19.0, 26.0, 35.0, 47.0, 63.0, 84.0, 112.0, 150.0);
const float ASIDE[5] = float[5](-1.1, -0.55, 0.0, 0.55, 1.1);

float canyon_seen(vec2 from, float facing, float up_m) {
	float sum = 0.0, all = 0.0;
	for (int i = 0; i < 5; i++) {
		vec2 way = vec2(cos(facing + ASIDE[i]), sin(facing + ASIDE[i]));
		float steep = -1.0e3;
		bool out_wall = false;
		for (int k = 0; k < 12; k++) {
			float h_val = textureLod(heights, from + way * FAR[k] / metres, 0.0).b;
			// Skip the building the wall itself belongs to until the ray exits into open air.
			out_wall = out_wall || h_val < 1.0;
			if (out_wall) {
				steep = max(steep, (h_val - up_m) / FAR[k]);
			}
		}
		steep = max(steep, -up_m / 150.0);
		float much = cos(ASIDE[i]);
		sum += much * steep / sqrt(1.0 + steep * steep);
		all += much;
	}
	float s = clamp(sum / all, -0.98, 0.98);
	return s / sqrt(1.0 - s * s);
}

void fragment() {
	vec2 from = vec2(fract(UV.x * 2.0), UV.y);
	vec4 low_s = vec4(0.0);
	vec4 high_s = vec4(0.0);
	for (int i = 0; i < 4; i++) {
		float facing = float[4](0.0, PI, PI * 0.5, -PI * 0.5)[i];
		low_s[i] = canyon_seen(from, facing, 0.0);
		if (UV.x > 0.5) {
			high_s[i] = canyon_seen(from, facing, 12.0);
		}
	}
	COLOR = UV.x > 0.5 ? max(low_s - high_s, vec4(0.0)) / 12.0 : low_s;
}
