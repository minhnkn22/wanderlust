shader_type spatial;
// A pavement of concrete cast in place and scored into squares, as American cities lay it: for the finish `pavement` of a
// town by streets/town.gd, whose layout is the town's own metres east and south.
//
// The squares run along the street: `along` is its direction on the map, `kerb` how far from the town's zero the first score
// lies across it. Each square has a tone of its own, for they were cast in different years, and some were cast anew.
// The concrete itself is a scanned surface.
uniform sampler2D surface : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float metres = 3.0;
uniform vec3 tint : source_color = vec3(1.0);
uniform vec2 along = vec2(1.0, 0.0);
uniform float kerb = 0.0;
// Across and along, metres.
uniform vec2 square = vec2(0.91, 0.91);
// How different the squares are, 0 to 1, and how much has been spilled and trodden in.
uniform float patched : hint_range(0.0, 1.0) = 0.5;
uniform float dirt : hint_range(0.0, 1.0) = 0.5;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 dir = normalize(along);
	vec2 at = vec2(dot(UV, dir), dot(UV, vec2(-dir.y, dir.x)) - kerb);
	vec2 cell = at / square.yx;
	vec2 id = floor(cell);
	vec2 f = fract(cell);
	// Scores: a groove a centimetre wide, thinner far off instead of flickering.
	vec2 wide = fwidth(cell);
	vec2 d = min(f, 1.0 - f) * square.yx;
	vec2 line = 1.0 - smoothstep(vec2(0.004), vec2(0.009) + wide * square.yx, d);
	float score = max(line.x, line.y) * clamp(1.2 - max(wide.x, wide.y) * 2.0, 0.0, 1.0);
	vec3 colour = texture(surface, UV / metres).rgb * tint;
	// A square cast later is lighter, an old one darker; a run of several was cast together.
	float own = hash(id);
	float run = noise(id * vec2(0.23, 0.6) + 3.1);
	colour *= 1.0 + patched * ((own - 0.5) * 0.14 + (run - 0.5) * 0.3);
	// Spills and what feet carry: broad stains, and small dark spots of gum.
	colour *= 1.0 - dirt * 0.28 * smoothstep(0.45, 0.8, noise(UV * 0.9));
	vec2 spot = fract(UV * 2.3) - 0.5 - (vec2(hash(floor(UV * 2.3)), hash(floor(UV * 2.3) + 7.0)) - 0.5) * 0.7;
	float gum = (1.0 - smoothstep(0.012, 0.02, length(spot) / 2.3)) * step(0.7, hash(floor(UV * 2.3) + 3.0));
	colour *= 1.0 - dirt * 0.5 * gum;
	colour *= 1.0 - 0.6 * score;
	ALBEDO = colour;
	NORMAL_MAP = texture(relief, UV / metres).rgb;
	ROUGHNESS = 0.9;
	SPECULAR = 0.3;
}
