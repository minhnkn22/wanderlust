shader_type spatial;
render_mode world_vertex_coords;
// The white sand of the lagoon and of Ngọc Trai lake, trodden all over: relief from Atum World's shore/, tones from data/surfaces.json.
#include "res://addons/anka_world/shore/sand.gdshaderinc"
#include "res://addons/anka_world/roadside/lamplight.gdshaderinc"
#include "res://addons/anka_world/environment/field.gdshaderinc"
#include "res://addons/anka_world/finite.gdshaderinc"
uniform vec3 low;
uniform vec3 high;
uniform vec3 sun = vec3(0.0, 1.0, 0.0);
uniform float wet = 0.0;
// Where a lawn runs out thin into the sand: data/ground/lawn.bin (red: metres into the lawn over 2.55, a fringe on the sand counted in), what it covers, and the two tones of the lawn, linear.
uniform sampler2D lawn : hint_default_black, filter_linear, repeat_disable;
uniform vec4 lawn_town = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec3 grass_low;
uniform vec3 grass_high;
varying vec3 at;

void vertex() { at = VERTEX; }

void fragment() {
	vec3 here = anka_finite(at);
	vec3 to_eye = CAMERA_POSITION_WORLD - here;
	float far = length(to_eye);
	float near = 1.0 - smoothstep(18.0, 45.0, far);
	AnkaSand sand = anka_sand(here.xz, 1.0, 0.0, vec2(1.0, 0.0), sun, to_eye / far, near);
	vec3 n = normalize(vec3(-sand.slope.x, 1.0, -sand.slope.y));
	// The shadow of a rim keeps its light from the sky.
	n = normalize(n - sun * dot(n, sun) * (1.0 - sand.shade) * step(0.0, sun.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float patch_ = anka_sand_patch(here.xz, 6.0) * 0.5 + anka_sand_patch(here.xz + 71.0, 0.35) * 0.3 + anka_sand_hash(floor(here.xz * 180.0)) * 0.2 * near + 0.1 * (1.0 - near);
	vec3 colour = mix(low, high, clamp(patch_ + sand.height * 4.0, 0.0, 1.0));
	// First single tufts, then grass with sand between, then lawn.
	float into = texture(lawn, (here.xz - lawn_town.xy) / lawn_town.zw).r * 2.55;
	if (into > 0.02) {
		float tufts = anka_sand_patch(here.xz + 13.0, 0.5) * 0.5 + anka_sand_patch(here.xz + 5.0, 0.13) * 0.32 + anka_sand_patch(here.xz, 0.035) * 0.18;
		float green = smoothstep(-0.12, 0.12, into / 0.7 - tufts);
		colour = mix(colour, mix(grass_low, grass_high, anka_sand_patch(here.xz, 0.05) * 0.6 + 0.2), green);
	}
	// Damp sand is a third darker.
	ALBEDO = colour * mix(1.0, 0.62, wet);
	ROUGHNESS = mix(0.96, 0.7, wet);
	SPECULAR = 0.3;
	AO = sand.open * anka_field(here).x;
	AO_LIGHT_AFFECT = 0.0;
	EMISSION = ALBEDO * anka_lamplight(here, CAMERA_POSITION_WORLD);
}
