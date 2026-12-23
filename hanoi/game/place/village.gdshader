shader_type spatial;
render_mode diffuse_lambert, shadows_disabled;
// A far house: painted front, bare sides, dark windows in rows, a roof of its own colour. Never seen from nearer than 300 m.
#include "res://addons/anka_world/lighting/sky.gdshaderinc"
varying vec3 at;
varying vec3 size;
varying vec3 face;
void vertex() {
	at = VERTEX + 0.5;
	size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	face = NORMAL;
}
void fragment() {
	vec3 m = at * size;
	vec3 wall = COLOR.rgb * COLOR.rgb;
	if (face.y > 0.5) wall = fract(size.x * 7.3) < 0.45 ? vec3(0.22, 0.09, 0.06) : fract(size.x * 7.3) < 0.7 ? vec3(0.1, 0.16, 0.24) : vec3(0.3, 0.29, 0.27);
	else if (abs(face.z) > 0.5) {
		vec2 w = vec2(fract(m.x / 2.2), fract((m.y - 0.3) / 3.2));
		if (w.x > 0.25 && w.x < 0.75 && w.y > 0.25 && w.y < 0.75) wall *= 0.25;
	} else wall = mix(wall, vec3(0.3, 0.27, 0.24), 0.6);
	ALBEDO = wall;
	ROUGHNESS = 0.9;
	FOG = anka_distance((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz, length(VERTEX));
}
