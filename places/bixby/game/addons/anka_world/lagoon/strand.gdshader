shader_type spatial;
render_mode world_vertex_coords, diffuse_lambert, cull_disabled;
// The shore between the land and the bed: sand, stones or concrete. UV.x is metres from the land's edge toward the water.
#include "../vegetation/vegetation.gdshaderinc"
#include "../finite.gdshaderinc"
#ifdef ANKA_SHORE_BEACH
#include "../shore/sand.gdshaderinc"
#endif

uniform sampler2D scan : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float metres = 2.0;
uniform vec3 low = vec3(0.4, 0.36, 0.28);
uniform vec3 high = vec3(0.7, 0.66, 0.55);
uniform float relief = 1.0;
// How much stretches of some metres differ, as in paving/.
uniform float patches = 0.12;
uniform float level = -0.1;
// Metres above the water that stay wet.
uniform float soaked = 0.05;
#ifdef ANKA_SHORE_BEACH
// 1 for trodden sand beaches, 0 for stones or grass shores.
uniform float beach = 0.0;
uniform vec3 beach_low = vec3(0.45);
uniform vec3 beach_high = vec3(0.78);
uniform vec3 sun = vec3(0.0, 1.0, 0.0);
#endif
varying vec3 at;
varying vec3 up;

void vertex() { at = VERTEX; up = NORMAL; }

void fragment() {
	vec3 here = anka_finite(at);
	vec3 a = texture(scan, here.xz / metres).rgb;
	vec3 b = texture(scan, vec2(here.x * 0.51 + here.z * 0.86, here.z * 0.51 - here.x * 0.86) / (metres * 1.31) + 0.37).rgb;
	vec3 got = mix(a, b, smoothstep(0.35, 0.65, anka_patch(here.xz, metres * 1.7, 11u)));
	vec3 colour = mix(low, high, clamp(got.b, 0.0, 1.0)) * mix(1.0 - patches, 1.0 + patches, anka_patch(here.xz, 7.0, 21u) * 0.6 + anka_patch(here.xz, 31.0, 22u) * 0.4);
#ifdef ANKA_SHORE_BEACH
	float s_span = anka_bounded(length(fwidth(here.xz)));
	float s_over = here.y - level;
	float s_reach = soaked * (0.75 + 0.9 * anka_patch(here.xz, 2.6, 23u) + 0.35 * anka_patch(here.xz, 0.7, 24u));
	float s_wet = 1.0 - smoothstep(s_reach * 0.75, s_reach * 1.35, s_over);
	float s_film = 1.0 - smoothstep(s_reach * 0.12, s_reach * 0.55, s_over);
	float s_show = 1.0 - smoothstep(0.006, 0.03, s_span);
	vec2 s_slope = vec2(0.5 - got.r, got.g - 0.5) * 2.0 * relief * s_show;
	float s_open = 1.0;
	if (beach > 0.5) {
		vec3 s_eye = normalize(CAMERA_POSITION_WORLD - here);
		float s_near = 1.0 - smoothstep(18.0, 45.0, distance(CAMERA_POSITION_WORLD, here));
		float s_trodden = 1.0 - smoothstep(0.3, 1.5, UV.x + 0.5 * (anka_patch(here.xz, 0.9, 25u) - 0.5));
		AnkaSand s_sand = anka_sand(here.xz, 1.0, 0.0, vec2(1.0, 0.0), sun, s_eye, s_near);
		float s_patch = anka_sand_patch(here.xz, 6.0) * 0.5 + anka_sand_patch(here.xz + 71.0, 0.35) * 0.3 + anka_sand_hash(floor(here.xz * 180.0)) * 0.2 * s_near + 0.1 * (1.0 - s_near);
		vec3 s_dry = mix(beach_low, beach_high, clamp(s_patch + s_sand.height * 4.0, 0.0, 1.0));
		colour = mix(colour, s_dry, 1.0 - smoothstep(0.6, 2.2, UV.x));
		s_slope = mix(s_slope * 0.35, s_sand.slope, s_trodden);
		s_open = mix(1.0, s_sand.open, s_trodden);
		float s_grit_d = (s_over - s_reach * 1.12) / 0.0045;
		float s_line = exp(-s_grit_d * s_grit_d);
		float s_grit = step(0.62, anka_sand_hash(floor(here.xz * 70.0))) * s_show + 0.38 * (1.0 - s_show);
		colour = mix(colour, vec3(0.82, 0.8, 0.75), s_line * s_grit * 0.55);
	}
	colour *= mix(vec3(1.0), vec3(0.42, 0.40, 0.38), s_wet);
	ALBEDO = colour;
	ROUGHNESS = mix(mix(0.95, 0.42, s_wet), 0.08, s_film);
	SPECULAR = mix(0.3, 0.5, s_wet);
	AO = s_open;
	AO_LIGHT_AFFECT = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(up + vec3(-s_slope.x, 0.0, -s_slope.y) * mix(1.0, 0.12, s_wet)), 0.0)).xyz);
#else
	float wet = 1.0 - smoothstep(soaked * 0.6, soaked * 1.6, here.y - level + 0.03 * (anka_patch(here.xz, 1.3, 23u) - 0.5));
	ALBEDO = colour * mix(1.0, 0.62, wet);
	ROUGHNESS = mix(0.93, 0.28, wet);
	SPECULAR = mix(0.3, 0.5, wet);
	float show = (1.0 - smoothstep(0.006, 0.03, anka_bounded(length(fwidth(here.xz)))));
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(up + vec3((got.r - 0.5) * 2.0, 0.0, (0.5 - got.g) * 2.0) * relief * show * (1.0 - 0.6 * wet)), 0.0)).xyz);
#endif
}
