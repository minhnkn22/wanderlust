// A plant from afar: one pane that turns to the eye and one that lies flat for whoever looks down. In the shadow pass it turns to the sun.
#include "sway.gdshaderinc"
#include "../smaller.gdshaderinc"
#include "../lamplight.gdshaderinc"
#include "../environment/foliage.gdshaderinc"

uniform sampler2D map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// The way each spot faces, and in alpha 1 for a leaf and 0.5 for wood.
uniform sampler2D faces : filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec2 cells = vec2(6.0, 8.0);
uniform vec3 through = vec3(0.34, 0.42, 0.12);
uniform vec3 daylight = vec3(0.0);
// Each plant brings its own tone in INSTANCE_CUSTOM.w: three bytes, 128 for a share of one.
uniform bool toned = false;
// As in leaf.gdshader.
uniform vec3 hue = vec3(1.0);
// How far each spot is lit like level ground instead of like a ball. Plants that close into a cover shade each other's sides.
uniform float level = 0.0;
varying vec2 share;
varying vec3 tint;
varying vec3 right;
varying vec3 up;
varying vec3 out_;
// Sky over the street that it stands in, asked once at its middle.
varying float street;
#ifdef ANKA_ROUND_CROWNS
// First cell of this plant's pictures, view azimuth in quarter-turns, and 1.0 for the upright pane.
varying flat vec4 anka_turns;
varying flat float anka_size;
#endif

// INSTANCE_CUSTOM: number of the plant's picture, its side in metres, how many plants lie beside each other in the picture.
void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	share = anka_share(root);
	float side = INSTANCE_CUSTOM.y * length(MODEL_MATRIX[1].xyz);
	// Without what the slope adds: thicket.gd, _lean().
	vec3 to_x = MODEL_MATRIX[0].xyz;
	vec3 to_z = MODEL_MATRIX[2].xyz;
	float turn = to_x.x * to_z.z - to_x.z * to_z.x;
	float broad = sqrt(max(abs(turn), 1e-8));
	float wide = INSTANCE_CUSTOM.y * broad;
	vec3 to = CAMERA_POSITION_WORLD - root;
	// A light far away has no place, only a direction.
	if (PROJECTION_MATRIX[3][3] > 0.5) to = INV_VIEW_MATRIX[2].xyz * 100.0;
	vec3 ahead = normalize(vec3(to.x, 0.0, to.z) + vec3(1e-4, 0.0, 0.0));
	float picture = 0.0;
	street = anka_crown_sky(root + vec3(0.0, side * 0.5, 0.0), 1.0);
	vec2 at = UV;
	// A bush is as round from above as from the side: its one pane turns up to the eye and no other is needed. A tree has a stem, which stays upright.
	float above = level > 0.0 ? clamp(to.y / length(to), 0.0, 1.0) : 0.0;
	if (UV2.x < 0.5) {
		right = normalize(vec3(ahead.z, 0.0, -ahead.x));
		up = normalize(vec3(0.0, sqrt(1.0 - above * above) + 1e-3, 0.0) - ahead * above);
		out_ = normalize(ahead * sqrt(1.0 - above * above) + vec3(0.0, above, 0.0));
		vec3 own = normalize(vec3(to_x.x, 0.0, to_x.z) + vec3(1e-6, 0.0, 0.0));
#ifdef ANKA_ROUND_CROWNS
		anka_turns = vec4(0.0, 0.0, fract(atan(dot(ahead, own), dot(ahead, vec3(to_z.x, 0.0, to_z.z) / broad)) / 6.2831853) * 4.0, 1.0);
		anka_size = wide;
#else
		picture = abs(dot(own, right)) > 0.7071 ? 0.0 : 1.0;
		if (dot(own, right) + dot(vec3(to_z.x, 0.0, to_z.z) / broad, right) < 0.0) { at.x = 1.0 - at.x; right = -right; }
#endif
		float lean = (1.0 - UV.y) * (1.0 - UV.y) * side * 0.1 * breeze * sin(anka_cloud_clock * 1.21 + dot(root.xz + anka_origin, vec2(0.24, 0.39)));
		VERTEX = root + right * (at.x - 0.5) * wide + up * (1.0 - UV.y) * side + right * lean;
		vec2 climbs = vec2(to_x.y * to_z.z - to_z.y * to_x.z, to_z.y * to_x.x - to_x.y * to_z.x) / (abs(turn) < 1e-8 ? 1.0 : turn);
		VERTEX.y += dot(climbs, VERTEX.xz - root.xz);
	} else {
		right = normalize(MODEL_MATRIX[0].xyz);
		up = -normalize(MODEL_MATRIX[2].xyz);
		out_ = vec3(0.0, 1.0, 0.0);
		picture = 2.0;
#ifdef ANKA_ROUND_CROWNS
		anka_turns = vec4(0.0);
		anka_size = 0.0;
#endif
		// Seen along its edge it is a plate that floats in the crown. It grows as the eye rises above it.
		wide *= smoothstep(0.1, 0.3, (to.y - side * 0.62) / length(to));
		VERTEX = root + (right * (UV.x - 0.5) + up * (0.5 - UV.y)) * wide + vec3(0.0, side * 0.62, 0.0);
	}
	NORMAL = out_;
	float n = floor(INSTANCE_CUSTOM.x + 0.5);
	float across = floor(INSTANCE_CUSTOM.z + 0.5);
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	float blue = floor(across / 64.0);
	across = mod(across, 64.0);
#endif
	UV = (vec2(mod(n, across) * 3.0 + picture, floor(n / across)) + clamp(at, 0.004, 0.996)) / cells;
#ifdef ANKA_ROUND_CROWNS
	anka_turns.xy = vec2(mod(n, across) * 3.0, floor(n / across));
#endif
	vec4 dice = anka_plant_dice(root);
#ifdef ANKA_RICH_FOLIAGE
	vec2 grows = root.xz + vec2(anka_origin);
	float young = 0.5 + 0.25 * (sin(grows.x * 0.31 + 1.7 * sin(grows.y * 0.13)) + sin(grows.y * 0.37 + 1.3 * sin(grows.x * 0.11 + 2.0)));
	tint = mix(vec3(0.68, 0.82, 0.86), vec3(1.5, 1.24, 0.8), clamp(young * 0.85 + dice.x * 0.15, 0.0, 1.0)) * mix(0.9, 1.08, dice.y);
#else
	tint = mix(vec3(0.86, 0.9, 0.84), vec3(1.14, 1.08, 1.02), dice.x) * mix(0.9, 1.08, dice.y);
#endif
	if (toned) {
		float told = INSTANCE_CUSTOM.w;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
		// It keeps numbers of half the length: thicket.gd, _grow().
		tint = mix(vec3(1.0), tint, 0.5) * vec3((floor(told / 64.0) + 0.5) / 16.0, (mod(told, 64.0) + 0.5) / 32.0, (blue + 0.5) / 16.0);
#else
		tint = mix(vec3(1.0), tint, 0.5) * vec3(floor(told / 65536.0), mod(floor(told / 256.0), 256.0), mod(told, 256.0)) / 128.0;
#endif
	}
#ifdef ANKA_RICH_FOLIAGE
	tint *= hue * mix(vec3(1.0), vec3(0.72, 0.86, 1.4), min(anka_lamp_tone.r, 1.0));
#else
	tint *= hue;
#endif
	// Another form draws all of it: no pane needs to be filled.
	if (share.x <= 0.0 || share.y >= 1.0 || level > 0.0 && UV2.x > 0.5) VERTEX = root;
}

void fragment() {
#ifdef ANKA_ROUND_CROWNS
	vec2 rc_spot = UV;
	vec3 rc_right = right;
	vec3 rc_ahead = out_;
	float rc_deep = 0.0;
	if (anka_turns.w > 0.5) {
		vec2 rc_in = UV * cells - anka_turns.xy;
		float rc_u = rc_in.x - 0.5;
		float rc_turned = fract(anka_turns.z);
		float rc_first = floor(anka_turns.z);
		vec2 rc_sides = rc_first > 2.5 ? vec2(-1.0, 1.0) : rc_first > 1.5 ? vec2(-1.0) : rc_first > 0.5 ? vec2(1.0, -1.0) : vec2(1.0);
		float rc_odd = mod(rc_first, 2.0);
		float rc_next = step(0.5, rc_turned);
		float rc_shift = 0.0;
		if (!IN_SHADOW_PASS) {
			vec2 rc_lump = rc_in * anka_size * 1.1 + anka_turns.xy * 1.7;
			rc_lump += 0.35 * vec2(sin(rc_lump.y * 2.3), sin(rc_lump.x * 2.9 + 1.0));
			vec2 rc_mid = mix(rc_in, rc_in + (floor(rc_lump) + 0.5 - rc_lump) / max(anka_size * 1.1, 1.0e-3), 1.0 - smoothstep(0.85, 1.0, rc_in.y));
			float rc_thick = mix(textureLod(map, (anka_turns.xy + vec2(rc_odd + 0.5 + (rc_mid.x - 0.5) * rc_sides.x, rc_mid.y)) / cells, 6.0).a, textureLod(map, (anka_turns.xy + vec2(1.5 - rc_odd + (rc_mid.x - 0.5) * rc_sides.y, rc_mid.y)) / cells, 6.0).a, smoothstep(0.2, 0.8, rc_turned));
			rc_deep = smoothstep(0.1, 0.75, rc_thick);
			float rc_goes = 0.24 * rc_deep * (1.0 - smoothstep(0.5, 0.95, rc_in.y));
			rc_deep *= 0.34;
			float rc_bunch = 2.0 * fract(sin(dot(floor(rc_lump), vec2(12.99, 78.23))) * 43758.5) - 1.0;
#ifdef ANKA_TEMPORAL_DITHER
			float rc_jitter = anka_dither_turn > 0.0 ? 0.1 * anka_dither_calm * (anka_dither(FRAGCOORD.xy + 17.0) - 0.5) : 0.0;
#else
			float rc_jitter = 0.0;
#endif
			float rc_bar = 0.5 + 0.17 * rc_bunch * smoothstep(0.25, 0.5, rc_thick) + rc_jitter;
			rc_next = step(rc_bar, rc_turned);
			rc_shift = rc_goes;
		}
		float rc_side = rc_next > 0.5 ? rc_sides.y : rc_sides.x;
		float rc_off = (rc_turned - rc_next) * 1.5707963;
		rc_spot = (anka_turns.xy + vec2(rc_next > 0.5 ? 1.0 - rc_odd : rc_odd, 0.0) + clamp(vec2(0.5 + (rc_u + rc_shift * sin(rc_off)) * rc_side, rc_in.y), 0.004, 0.996)) / cells;
		rc_right = (right * cos(rc_off) + out_ * sin(rc_off)) * rc_side;
		rc_ahead = out_ * cos(rc_off) - right * sin(rc_off);
		LIGHT_VERTEX = VERTEX + (VIEW_MATRIX * vec4(out_, 0.0)).xyz * rc_deep * anka_size;
	}
#ifdef ANKA_TEMPORAL_DITHER
	float rc_bias = anka_dither_turn > 0.0 && !IN_SHADOW_PASS ? mix(1.6 * smoothstep(0.0, 1.4, ANKA_SMALLER(map, UV)), -1.3, anka_dither_calm) : 0.0;
#else
	float rc_bias = 0.0;
#endif
	vec4 leaf = textureLod(map, rc_spot, max(ANKA_SMALLER(map, UV) + rc_bias, 0.0));
	float smaller = max(ANKA_SMALLER(map, UV), 0.0);
	vec4 facing = textureLod(faces, rc_spot, ANKA_SMALLER(faces, UV));
#else
#if defined(ANKA_FOLIAGE_BUNCHES) && defined(ANKA_TEMPORAL_DITHER)
	float f_bias = anka_dither_turn > 0.0 && !IN_SHADOW_PASS ? mix(1.6 * smoothstep(0.0, 1.4, ANKA_SMALLER(map, UV)), -0.8, anka_dither_calm) : 0.0;
	vec4 leaf = texture(map, UV, f_bias);
#else
	vec4 leaf = texture(map, UV);
#endif
	float smaller = max(ANKA_SMALLER(map, UV), 0.0);
	vec4 facing = texture(faces, UV);
#endif
	// Only after the pictures are read: a pixel given up earlier leaves its neighbours without the step from which the size of the copy is found.
	if (!anka_mine(share, FRAGCOORD.xy)) discard;
	float green = clamp(facing.a * 2.0 - 1.0, 0.0, 1.0);
#ifdef ANKA_FOLIAGE_BUNCHES
	vec3 colour = leaf.rgb * mix(vec3(1.0), tint, green);
#ifdef ANKA_ROUND_CROWNS
	float around = dot(textureLod(map, rc_spot, smaller + 3.0).rgb, vec3(0.3, 0.6, 0.1));
#else
	float around = dot(textureLod(map, UV, smaller + 3.0).rgb, vec3(0.3, 0.6, 0.1));
#endif
	float bunch = clamp(dot(leaf.rgb, vec3(0.3, 0.6, 0.1)) / max(around, 0.004), 0.3, 2.0);
	float tree = green * (1.0 - level);
	colour *= mix(1.0, bunch * bunch * 1.2, tree);
	ALBEDO = mix(colour, mix(vec3(dot(colour, vec3(0.3, 0.6, 0.1))), colour, 0.8 - 0.34 * min(anka_lamp_tone.r, 1.0)), green);
#else
	ALBEDO = leaf.rgb * mix(vec3(1.0), tint, green);
#endif
	ALPHA = clamp(leaf.a * (1.0 + 0.3 * smaller), 0.0, 1.0);
	// Not ALPHA_ANTIALIASING_EDGE: that would draw all leaves among the transparent things, at twice the price. README.md has the numbers.
#ifdef ANKA_TEMPORAL_DITHER
	bool gathers = anka_dither_turn > 0.0 && PROJECTION_MATRIX[3][3] < 0.5;
	if (gathers) ALPHA = clamp(leaf.a * (0.94 + 0.05 * smaller), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = gathers ? 0.5 + 0.76 * anka_dither_calm * (anka_dither(FRAGCOORD.xy + 41.0) - 0.5) : 0.4;
#else
	ALPHA_SCISSOR_THRESHOLD = 0.4;
#endif
	vec3 n = facing.rgb * 2.0 - 1.0;
	vec3 passes = through * green;
#ifdef ANKA_ROUND_CROWNS
	NORMAL = normalize((VIEW_MATRIX * vec4(mix(normalize(rc_right * n.x + up * n.y + rc_ahead * (n.z + 1e-3)), vec3(0.0, 1.0, 0.0), level), 0.0)).xyz);
#else
	NORMAL = normalize((VIEW_MATRIX * vec4(mix(normalize(right * n.x + up * n.y + out_ * (n.z + 1e-3)), vec3(0.0, 1.0, 0.0), level), 0.0)).xyz);
#endif
#ifdef ANKA_RICH_FOLIAGE
	BACKLIGHT = ALBEDO * passes * vec3(1.1, 1.0, 0.9) * mix(2.6, 0.7, min(anka_lamp_tone.r, 1.0));
#else
	BACKLIGHT = ALBEDO * passes;
#endif
#ifdef ANKA_ROUND_CROWNS
	float under = 0.5 - 0.5 * normalize(rc_right * n.x + up * n.y + rc_ahead * (n.z + 1e-3)).y;
#else
	float under = 0.5 - 0.5 * normalize(right * n.x + up * n.y + out_ * (n.z + 1e-3)).y;
#endif
	EMISSION = ALBEDO * (vec3(0.8) + 4.0 * passes) * 0.55 * mix(0.3, 1.0, under) * anka_lamplight((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
#ifdef ANKA_RICH_FOLIAGE
	EMISSION += 2.2 * anka_through_leaves(ALBEDO, passes, daylight * street, under);
#else
	EMISSION += anka_through_leaves(ALBEDO, passes, daylight * street, under);
#endif
#ifdef ANKA_FOLIAGE_BUNCHES
	AO = street * mix(1.0, mix(0.35, 1.0, 1.0 - smoothstep(0.25, 1.0, under)) * min(bunch, 1.0), tree);
	AO_LIGHT_AFFECT = 0.45 * tree;
#else
	AO = street;
#endif
	ROUGHNESS = mix(0.6, 1.0, level);
	SPECULAR = 0.2 * (1.0 - level);
#ifdef ANKA_AIR_BEFORE
	FOG = anka_air((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
#endif
}
