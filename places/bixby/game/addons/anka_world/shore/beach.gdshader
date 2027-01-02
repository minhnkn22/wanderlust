shader_type spatial;
render_mode world_vertex_coords;
// Level trodden beach sand using shore/sand_relief.gd, optionally transitioning smoothly into
// adjacent lawn edges (using a lawn distance map and close-up paving/sward.gdshaderinc).
#include "sand.gdshaderinc"
#include "../lamplight.gdshaderinc"
#include "../environment/field.gdshaderinc"
#include "../finite.gdshaderinc"
#include "../paving/sward.gdshaderinc"
uniform vec3 sand_low = vec3(0.45, 0.42, 0.36);
uniform vec3 sand_high = vec3(0.75, 0.72, 0.64);
uniform vec3 sun = vec3(0.0, 1.0, 0.0);
uniform float wet = 0.0;
// Optional lawn-edge mask (red = metres into lawn / 2.55) and lawn tones (linear).
uniform sampler2D lawn : hint_default_black, filter_linear, repeat_disable;
uniform vec4 lawn_town = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec3 grass_low = vec3(0.03, 0.06, 0.01);
uniform vec3 grass_high = vec3(0.12, 0.17, 0.03);
varying vec3 at;

void vertex() { at = VERTEX; }

void fragment() {
	vec3 here = anka_finite(at);
	vec3 to_eye = CAMERA_POSITION_WORLD - here;
	float far = length(to_eye);
	float near = 1.0 - smoothstep(18.0, 45.0, far);
	AnkaSand sand = anka_sand(here.xz, 1.0, 0.0, vec2(1.0, 0.0), sun, to_eye / max(far, 1e-4), near);
	vec3 n = normalize(vec3(-sand.slope.x, 1.0, -sand.slope.y));
	n = normalize(n - sun * dot(n, sun) * (1.0 - sand.shade) * step(0.0, sun.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float patch_ = anka_sand_patch(here.xz, 6.0) * 0.5 + anka_sand_patch(here.xz + 71.0, 0.35) * 0.3 + anka_sand_hash(floor(here.xz * 180.0)) * 0.2 * near + 0.1 * (1.0 - near);
	vec3 colour = mix(sand_low, sand_high, clamp(patch_ + sand.height * 4.0, 0.0, 1.0));
	float into = texture(lawn, (here.xz - lawn_town.xy) / lawn_town.zw).r * 2.55;
	mat2 lawn_pixel = mat2(dFdx(here.xz), dFdy(here.xz));
	float lawn_seen = min(length(fwidth(here.xz)), 1.0);
	if (into > 0.02) {
		float tufts = anka_sand_patch(here.xz + 13.0, 0.5) * 0.5 + anka_sand_patch(here.xz + 5.0, 0.13) * 0.32 + anka_sand_patch(here.xz, 0.035) * 0.18;
		float green = smoothstep(-0.12, 0.12, into / 0.7 - tufts);
		vec3 grass = mix(grass_low, grass_high, anka_sand_patch(here.xz, 0.05) * 0.6 + 0.2);
		float feet = anka_sward_strength * (1.0 - smoothstep(8.0, 15.0, far));
		if (feet > 0.0 && green > 0.0) grass = mix(grass, anka_sward_look(mix(grass_low, grass_high, 0.5), here.xz, to_eye / max(far, 1e-4), lawn_seen, 0.3, lawn_pixel), feet);
		colour = mix(colour, grass, green);
	}
	ALBEDO = colour * mix(1.0, 0.62, wet);
	ROUGHNESS = mix(0.96, 0.7, wet);
	SPECULAR = 0.3;
	AO = sand.open * anka_field(here).x;
	AO_LIGHT_AFFECT = 0.0;
	EMISSION = ALBEDO * anka_lamplight(here, CAMERA_POSITION_WORLD);
}
