shader_type spatial;
#include "../dressing/bent.gdshaderinc"

uniform bool mounted = false;
uniform mat4 unit_pose;

// Follow the car's crush and interpolation. No exterior sheet creases
// on a casting, and the bonnet's upward fold should leave the bay behind.
void vertex() {
	if (mounted && UV.x > 0.5) {
		// The support solver has already sampled the crush field. A rigid
		// block must never also receive per-vertex sheet deformation.
		VERTEX = (unit_pose * vec4(VERTEX, 1.0)).xyz;
		NORMAL = mat3(unit_pose) * NORMAL;
	} else if (bends) {
		vec3 by = bent_by(VERTEX).xyz;
		by.y = clamp(by.y, -.035, mix(.16, .055, smoothstep(.45,.82,VERTEX.y)));
		VERTEX += by;
	}
}

void fragment() {
	vec3 c = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) c = pow(c, vec3(2.2));
	ALBEDO = c;
	METALLIC = COLOR.a;
	ROUGHNESS = mix(.79, .33, COLOR.a);
}
