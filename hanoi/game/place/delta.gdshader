shader_type spatial;
render_mode world_vertex_coords, diffuse_lambert, shadows_disabled;
// The plan of the town for sections that are not loaded, and beyond the map the fields of the Red River delta:
// long narrow plots of one family each, in blocks between ditches.
#include "res://addons/anka_world/vegetation/vegetation.gdshaderinc"
#include "res://addons/anka_world/lighting/sky.gdshaderinc"
#include "res://addons/anka_world/paving/lies.gdshaderinc"
#include "res://addons/anka_world/finite.gdshaderinc"
// Which kind of plain ground lies there: written by tools/green.py for this sheet and for the paving, row by row of the finish.
uniform sampler2D land : filter_nearest, repeat_disable;
uniform vec4 town;
uniform vec3 tones[16];
// Stretches of a lawn that are yellower than others: Paving.drift_of() of each row.
uniform vec4 drift[16];
uniform sampler2D drifts : hint_default_white, filter_linear, repeat_disable;
uniform int row_of[11];
varying vec3 at;

void vertex() { at = VERTEX; }

void fragment() {
	vec2 p = anka_finite(at).xz;
	vec2 where = (p - town.xy) / town.zw;
	vec3 colour;
	if (all(greaterThan(where, vec2(0.0))) && all(lessThan(where, vec2(1.0)))) {
		int finish = anka_lies(p);
		if (finish == ANKA_WATER) discard;
		// 1 road, 2 pavement, 3 path, 4 kerb, 5 plain ground, 6 grass, 7 wood, 8 sand, 10 house.
		int row = finish == ANKA_GROUND ? int(texture(land, where).r * 255.0 + 0.5) : row_of[clamp(finish, 0, 10)];
		if (row > 15) row = row_of[6];
		colour = tones[row] * mix(0.85, 1.15, anka_patch(p, 23.0, 5u)) * anka_lawn_tint(p, drift[row], texture(drifts, where).r);
	} else {
		// Blocks of about 300 m, each turned its own way.
		vec2 warp = vec2(anka_patch(p, 700.0, 1u), anka_patch(p, 700.0, 2u)) * 260.0;
		vec2 q = (p + warp) / vec2(330.0, 250.0);
		vec4 block = anka_cell_hash(ivec2(floor(q)), 7u);
		vec2 in_ = fract(q) * vec2(330.0, 250.0);
		float turn = block.x < 0.5 ? 0.0 : 1.0;
		vec2 plot = turn > 0.5 ? in_.yx : in_;
		vec2 size = vec2(11.0 + 14.0 * block.y, 62.0 + 30.0 * block.z);
		vec4 dice = anka_cell_hash(ivec2(floor(q)) * 64 + ivec2(floor(plot / size)), 9u);
		vec3 stubble = vec3(0.115, 0.10, 0.052), green = vec3(0.062, 0.108, 0.03), wet = vec3(0.07, 0.075, 0.065), bare = vec3(0.13, 0.105, 0.07);
		// On the drone pictures of the place two plots in three are green, also in the dry months.
		colour = dice.x < 0.16 ? stubble : dice.x < 0.80 ? green : dice.x < 0.89 ? wet : bare;
		colour *= mix(0.8, 1.2, dice.y);
		float seen = anka_bounded(length(fwidth(p)));
		vec2 e = min(mod(plot, size), size - mod(plot, size));
		colour = mix(colour, vec3(0.06, 0.075, 0.03), smoothstep(0.5 + seen, 0.2, min(e.x, e.y)) * min(1.0, 0.8 / max(seen, 0.01)));
		vec2 f = min(in_, vec2(330.0, 250.0) - in_);
		// Ditches and the tracks beside them.
		float d = min(f.x, f.y);
		colour = mix(colour, vec3(0.16, 0.145, 0.115), smoothstep(6.0 + seen, 5.0, d));
		colour = mix(colour, vec3(0.035, 0.045, 0.03), smoothstep(3.0 + seen, 2.0, d));
		colour *= mix(0.9, 1.1, anka_patch(p, 90.0, 5u));
	}
	ALBEDO = colour;
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	FOG = anka_distance((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz, length(VERTEX));
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
}
