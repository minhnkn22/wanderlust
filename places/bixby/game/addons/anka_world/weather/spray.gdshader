shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, cull_disabled, world_vertex_coords;
// Wet-road tyre spray: mist plumes and larger water drops thrown behind rolling wheels (weather/spray.gd).
// One MultiMesh draw call for all nearby vehicles; each quad derives position, spread and opacity from its age.
// INSTANCE_CUSTOM: x = speed (m/s), y = water amount, z = side (+1 left, -1 right, 0 single wheel), w = seed.
#include "../lamplight.gdshaderinc"
const float ANKA_SPRAY_LIFE = 0.85;
const int ANKA_SPRAY_CARS = 12;
uniform float seconds = 0.0;
// Light on a level white card outside, linear.
uniform vec3 day = vec3(0.0);
uniform sampler2D cloud : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth : hint_depth_texture, filter_nearest, repeat_disable;
// Nearby vehicle headlights and tail lamps illuminating the spray (roadside/beams.gd).
uniform int anka_spray_cars = 0;
uniform vec4 anka_spray_car_lamps[ANKA_SPRAY_CARS];
uniform vec3 anka_spray_car_tones[ANKA_SPRAY_CARS];
uniform vec3 anka_spray_car_ways[ANKA_SPRAY_CARS];
varying vec4 tone;
varying vec4 look;

float spray_dice(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

void vertex() {
	float speed = INSTANCE_CUSTOM.x;
	float water = INSTANCE_CUSTOM.y;
	float side = INSTANCE_CUSTOM.z;
	float own = UV2.x + INSTANCE_CUSTOM.w * 7.0;
	bool drops = UV2.y > 0.5;
	float turn = seconds / ANKA_SPRAY_LIFE + (UV2.x + 0.8 * spray_dice(own)) / (drops ? 9.0 : 16.0) + INSTANCE_CUSTOM.w;
	float age = fract(turn);
	own += floor(turn) * 0.37;
	vec4 d = vec4(spray_dice(own + 1.3), spray_dice(own + 2.7), spray_dice(own + 4.1), spray_dice(own + 5.9));
	float t = age * ANKA_SPRAY_LIFE * (drops ? 0.6 : 1.0);
	float back = speed * t * mix(0.45, 0.95, smoothstep(0.0, 0.5, t)) + d.x * 0.35;
	float high = drops ? 0.12 + (0.8 + 2.4 * d.y * min(speed / 12.0, 1.3)) * t - 4.9 * t * t : 0.1 + (0.1 + 0.035 * speed) * pow(max(age, 1.0e-4), 0.6) * (0.35 + 0.9 * d.y);
	float out_m = side * (0.05 + (0.35 + 0.6 * d.z) * age) + (d.w - 0.5) * (0.24 + 0.9 * age);
	mat3 turned_m = mat3(MODEL_MATRIX);
	vec3 at = MODEL_MATRIX[3].xyz + turned_m[2] * back - turned_m[0] * out_m + vec3(0.0, max(high, 0.03), 0.0);
	float wide = drops ? 0.3 + 0.6 * age : mix(0.2, 0.8 + 0.03 * speed, sqrt(age)) * mix(0.8, 1.2, d.z);
	vec2 corner = UV - 0.5;
	VERTEX = at + INV_VIEW_MATRIX[0].xyz * corner.x * wide - INV_VIEW_MATRIX[1].xyz * corner.y * wide * (drops ? 0.8 : 0.72);
	look = vec4(d.xy * 7.0, drops ? 1.0 : 0.0, wide);
	vec3 from = CAMERA_POSITION_WORLD - at;
	float away = max(length(from), 1.0e-4);
	from /= away;
	float thick = water * smoothstep(0.0, 0.06, age) * pow(max(1.0 - age, 0.0), 1.4) * smoothstep(3.0, 14.0, speed) * smoothstep(0.7, 2.2, away) * (1.0 - smoothstep(35.0, 52.0, away));
	vec3 light = day + 1.6 * anka_lamplight(at, CAMERA_POSITION_WORLD);
	for (int i = 0; i < anka_spray_cars; i++) {
		vec3 to = at - anka_spray_car_lamps[i].xyz;
		float far = dot(to, to);
		to *= inversesqrt(far + 1.0e-3);
		light += anka_spray_car_tones[i] * anka_spray_car_lamps[i].w / (far + 1.5) * smoothstep(0.1, 0.85, dot(to, anka_spray_car_ways[i])) * (0.35 + 2.6 * pow(max(dot(to, from), 0.0), 5.0));
	}
	tone = vec4(light, thick * (drops ? 0.9 : 0.22 * mix(0.35, 1.0, smoothstep(0.0, 0.4, age))));
	if (thick < 0.004) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float thick = tone.a;
	if (look.z > 0.5) {
		float grain = textureLod(cloud, look.xy + UV * vec2(1.5, 0.75), 0.0).r;
		thick *= smoothstep(0.72, 0.86, grain) * (1.0 - smoothstep(0.35, 1.0, r));
	} else {
		float grain = textureLod(cloud, look.xy + UV * 0.11, 0.0).r * 0.6 + textureLod(cloud, look.yx + UV * 0.31, 0.0).r * 0.4;
		thick *= 1.0 - smoothstep(0.1, 1.0, r + (0.5 - grain) * 0.9);
	}
	float d = textureLod(depth, SCREEN_UV, 0.0).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	vec4 behind = INV_PROJECTION_MATRIX * vec4(vec3(SCREEN_UV, d) * 2.0 - 1.0, 1.0);
#else
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, d, 1.0);
#endif
	thick *= clamp((VERTEX.z - behind.z / behind.w) / 0.35 + 0.25, 0.0, 1.0);
	ALBEDO = tone.rgb;
	ALPHA = clamp(thick, 0.0, 0.92);
}
