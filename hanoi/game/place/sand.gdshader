shader_type spatial;
render_mode world_vertex_coords;
// The white sand of the lagoon and of Ngọc Trai lake, trodden all over: relief from Atum World's shore/, tones from data/surfaces.json.
#include "res://addons/anka_world/shore/sand.gdshaderinc"
#include "res://addons/anka_world/roadside/lamplight.gdshaderinc"
#include "res://addons/anka_world/environment/field.gdshaderinc"
uniform vec3 low;
uniform vec3 high;
uniform vec3 sun = vec3(0.0, 1.0, 0.0);
uniform float wet = 0.0;
varying vec3 at;

void vertex() { at = VERTEX; }

void fragment() {
	vec3 to_eye = CAMERA_POSITION_WORLD - at;
	float far = length(to_eye);
	float near = 1.0 - smoothstep(18.0, 45.0, far);
	AnkaSand sand = anka_sand(at.xz, 1.0, 0.0, vec2(1.0, 0.0), sun, to_eye / far, near);
	vec3 n = normalize(vec3(-sand.slope.x, 1.0, -sand.slope.y));
	// The shadow of a rim keeps its light from the sky.
	n = normalize(n - sun * dot(n, sun) * (1.0 - sand.shade) * step(0.0, sun.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float patch_ = anka_sand_patch(at.xz, 6.0) * 0.5 + anka_sand_patch(at.xz + 71.0, 0.35) * 0.3 + anka_sand_hash(floor(at.xz * 180.0)) * 0.2 * near + 0.1 * (1.0 - near);
	vec3 colour = mix(low, high, clamp(patch_ + sand.height * 4.0, 0.0, 1.0));
	// Damp sand is a third darker.
	ALBEDO = colour * mix(1.0, 0.62, wet);
	ROUGHNESS = mix(0.96, 0.7, wet);
	SPECULAR = 0.3;
	AO = sand.open * anka_field(at).x;
	AO_LIGHT_AFFECT = 0.0;
	EMISSION = ALBEDO * anka_lamplight(at, CAMERA_POSITION_WORLD);
}
