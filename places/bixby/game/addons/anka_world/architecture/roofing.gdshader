shader_type spatial;
// Roofs of small houses, by tools/houses/homes.py: one draw for every roof of a street, and no picture.
//
// UV      metres along the eaves and up the slope
// COLOR   rgb: the root of its colour in linear light, for eight bits are few for what is dark. a: 0 asphalt shingles, 0.25 clay tiles, 0.5 gravel, 0.75 felt, 1 sheet metal
//
// What is laid by rule is drawn by rule and gone before it could flicker: shingles in courses of 143 mm, tiles 23 cm wide in courses of 38 cm, felt in lanes of 0.9 m, ribs of metal every 0.4 m.
#include "wall.gdshaderinc"

// 0 a new roof, 1 one of thirty years.
uniform float age : hint_range(0.0, 1.0) = 0.6;

void vertex() {
	vec3 level = cross(vec3(0.0, 1.0, 0.0), NORMAL);
	TANGENT = length(level) > 0.01 ? normalize(level) : vec3(1.0, 0.0, 0.0);
	BINORMAL = normalize(cross(NORMAL, TANGENT));
}

void fragment() {
	vec3 colour = COLOR.rgb * COLOR.rgb;
	float kind = COLOR.a;
	vec2 lean = vec2(0.0);
	float shade = 1.0;
	float rough = 0.95;
	if (kind < 0.12) {
		vec2 q = vec2(UV.x / 0.305, UV.y / 0.143);
		float fine = clamp(1.2 - max(fwidth(q.x), fwidth(q.y)) * 1.7, 0.0, 1.0);
		float row = floor(q.y);
		q.x += anka_wall_hash(vec2(row, 3.0));
		float tab = anka_wall_hash(vec2(floor(q.x), row));
		// Each tab was cut from another part of the roll, and every few have a double thickness that throws a line of shadow.
		shade = 1.0 + fine * 0.42 * (tab - 0.5);
		shade *= 1.0 - fine * 0.45 * smoothstep(0.86, 1.0, fract(q.y));
		shade *= 1.0 - fine * 0.35 * (1.0 - smoothstep(0.0, 0.035, fract(q.x))) * step(0.35, tab);
		lean.y = -0.05 * fine;
	} else if (kind < 0.37) {
		vec2 q = vec2(UV.x / 0.23, UV.y / 0.38);
		float across = clamp(1.25 - fwidth(q.x) * 1.8, 0.0, 1.0), up = clamp(1.25 - fwidth(q.y) * 1.8, 0.0, 1.0);
		float row = floor(q.y);
		float wave = sin(q.x * TAU);
		lean.x = -cos(q.x * TAU) * 0.62 * across;
		float one = anka_wall_hash(vec2(floor(q.x + 0.25), row));
		shade = mix(0.8, 1.0 + 0.4 * (one - 0.5), max(across, 0.4));
		shade *= mix(1.0, 0.5 + 0.5 * smoothstep(-1.0, 0.1, wave), across);
		shade *= 1.0 - 0.5 * up * smoothstep(0.86, 1.0, fract(q.y + 0.1 * wave));
		colour = mix(colour, colour * vec3(0.72, 0.8, 0.86), anka_wall_hash(vec2(floor(q.x + 0.25) + 9.0, row)) * 0.6 * across);
		rough = 0.8;
	} else if (kind < 0.62) {
		float fine = clamp(1.2 - fwidth(UV.x) * 30.0, 0.0, 1.0);
		shade = 1.0 + 0.5 * fine * (anka_wall_noise(UV * 55.0) - 0.5);
	} else if (kind < 0.87) {
		float v = UV.y / 0.9;
		float fine = clamp(1.2 - fwidth(v) * 12.0, 0.0, 1.0);
		shade = 1.0 - 0.25 * fine * (1.0 - smoothstep(0.0, 0.03, fract(v)));
		shade *= 1.0 + 0.06 * (anka_wall_hash(vec2(floor(v), 5.0)) - 0.5);
		rough = 0.85;
	} else {
		float v = UV.x / 0.4;
		float fine = clamp(1.2 - fwidth(v) * 6.0, 0.0, 1.0);
		lean.x = fine * 0.7 * (smoothstep(0.03, 0.0, abs(fract(v) - 0.03)) - smoothstep(0.03, 0.0, abs(fract(v) - 0.09)));
		rough = 0.45;
	}
	// Sun and rain: broad pale patches, and dark runs down the slope.
	float broad = anka_wall_noise(UV * 0.45) * 0.6 + anka_wall_noise(UV * 1.7 + 11.0) * 0.4;
	float run = anka_wall_noise(vec2(UV.x * 3.1, UV.y * 0.35));
	shade *= 1.0 + age * (0.3 * (broad - 0.5) - 0.18 * smoothstep(0.55, 0.95, run));
	NORMAL = normalize(NORMAL + TANGENT * lean.x + BINORMAL * lean.y);
	ALBEDO = clamp(colour * shade, 0.0, 1.0);
	ROUGHNESS = rough;
	SPECULAR = 0.25;
}
