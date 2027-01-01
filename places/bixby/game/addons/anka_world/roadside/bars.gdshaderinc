// Thin upright bars and their rails, twice: near by as steel (bars.gdshader), and from where one is hardly wider than a pixel as one pane for each bay (bars_far.gdshader), whose
// shader works out how much of a pixel they cover. Both ask the same question of the same place, so each bar is drawn by one of them and never by both or none.
#include "../lamplight.gdshaderinc"
#include "../environment/field.gdshaderinc"
// A bar becomes a pane where it is less than this many pixels wide. 0: never.
uniform float thinnest = 0.7;

// `along`: metres from the middle of the bay. `thick`: metres.
bool anka_bar_far(mat4 model, float along, float thick, vec3 eye, mat4 projection, vec2 size) {
	return thick * abs(projection[1][1]) * size.y * 0.5 < thinnest * distance(eye, (model * vec4(along, 1.3, 0.0, 1.0)).xyz);
}

// As ware.gdshader paints metal, plastic and wood.
float anka_bar_dice(mat4 model) { return fract(sin(dot(floor(model[3].xz * 4.0), vec2(12.99, 78.23))) * 43758.5); }

float anka_bar_low(float y) { return (1.0 - smoothstep(0.0, 0.6, fract(y / 50.0) * 50.0 - 0.1)); }

vec3 anka_bar_paint(vec3 colour, float dice, float up, float low) { return mix(colour * mix(0.93, 1.05, dice), vec3(0.24, 0.21, 0.17), 0.16 * up + 0.14 * low); }
