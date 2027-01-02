shader_type spatial;
render_mode cull_disabled, world_vertex_coords, diffuse_lambert;
// Leaves of a plant grown by tools/planting: pictures of twigs or fronds, lit through and shaded by their depth in the crown.
#include "sway.gdshaderinc"
#include "../lamplight.gdshaderinc"
#include "../environment/foliage.gdshaderinc"
#include "../smaller.gdshaderinc"

uniform sampler2D map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float cutoff = 0.42;
uniform vec3 through = vec3(0.38, 0.46, 0.12);
uniform float rough = 0.5;
// A leaf has a skin of wax: 0.45 is what its refraction gives, and less here, since most leaves at the rim of a crown do not lie
// along it. The sheen of the sky on them is what makes a crown greyer than one of plastic.
uniform float shine = 0.25;
// Where a scan tells it, ID.leaf_n.bin beside the picture of the leaves: red to its right and green to its top, which way each spot leans, 0.5 for not at all. Blue, how much light gets
// through the leaves that lie there, 1 for a single one.
uniform sampler2D slopes : hint_default_white, filter_linear_mipmap_anisotropic, repeat_disable;
uniform bool sloped = false;
// How much of that is laid on the round of the crown.
uniform float tilt = 0.7;
// Light on level ground outside, for what of it comes through the leaves above. See grove.gd, light().
uniform vec3 daylight = vec3(0.0);
// Each plant brings its own tone in INSTANCE_CUSTOM.rgb, as thicket.gd reads it from a photograph.
uniform bool toned = false;
// What a place's photographs say of all its plants against the pictures they were grown with: grove.gd, "tone".
uniform vec3 hue = vec3(1.0);
// One long body, such as a hedge: its tone, and 1. It changes its form and moves by where a leaf is, not by where the plant is rooted.
uniform vec4 whole = vec4(0.0);
varying vec2 share;
varying float sky;
varying vec3 tint;
varying vec3 at;
#ifdef ANKA_RICH_FOLIAGE
uniform bool hedge = false;
varying flat float box;
#endif

void vertex() {
	vec3 root = whole.a > 0.0 ? VERTEX : MODEL_MATRIX[3].xyz;
	share = anka_share(root);
	sky = COLOR.b;
#ifdef ANKA_RICH_FOLIAGE
	box = hedge && COLOR.r + COLOR.a < 0.004 ? 1.0 : 0.0;
	if (hedge) {
		vec2 hg = VERTEX.xz + anka_origin;
		VERTEX += vec3(sin(hg.x * 2.9 - hg.y * 3.7), sin(hg.x * 4.1 + hg.y * 2.7 + 1.0) + 0.6 * sin(hg.x * 1.3 - hg.y * 1.7), sin(hg.x * 3.1 + hg.y * 4.3 + 2.0)) * vec3(0.02, 0.028, 0.02) * smoothstep(0.5, 0.9, COLOR.b);
	}
#endif
	VERTEX = anka_bend(VERTEX, root, COLOR, length(MODEL_MATRIX[1].xyz) * 10.0, anka_cloud_clock);
	at = VERTEX;
	// No two plants are the same green.
	vec4 dice = anka_plant_dice(root);
#ifdef ANKA_RICH_FOLIAGE
	vec2 grows = root.xz + vec2(anka_origin);
	float young = 0.5 + 0.25 * (sin(grows.x * 0.31 + 1.7 * sin(grows.y * 0.13)) + sin(grows.y * 0.37 + 1.3 * sin(grows.x * 0.11 + 2.0)));
	tint = mix(vec3(0.68, 0.82, 0.86), vec3(1.5, 1.24, 0.8), clamp(young * 0.85 + dice.x * 0.15, 0.0, 1.0)) * mix(0.9, 1.08, dice.y);
#else
	tint = mix(vec3(0.86, 0.9, 0.84), vec3(1.14, 1.08, 1.02), dice.x) * mix(0.9, 1.08, dice.y);
#endif
	if (toned) tint = mix(vec3(1.0), tint, 0.5) * INSTANCE_CUSTOM.rgb;
	if (whole.a > 0.0) tint = whole.rgb;
#ifdef ANKA_RICH_FOLIAGE
	tint *= hue * mix(vec3(1.0), vec3(0.72, 0.86, 1.4), min(anka_lamp_tone.r, 1.0));
#else
	tint *= hue;
#endif
}

void fragment() {
	// Where a leaf covers a sliver of a pixel, what its corners bring is carried on far beyond them: one such pixel lights up the picture.
#ifdef ANKA_RICH_FOLIAGE
	float open = clamp(sky, 0.0, 1.0);
	if (box > 0.5) open = min(open, 0.7);
#else
	float open = clamp(sky, 0.0, 1.0);
#endif
#if defined(ANKA_FOLIAGE_BUNCHES) && defined(ANKA_TEMPORAL_DITHER)
	float f_bias = anka_dither_turn > 0.0 && !IN_SHADOW_PASS ? mix(1.6 * smoothstep(0.0, 1.4, ANKA_SMALLER(map, UV)), -0.7, anka_dither_calm) : 0.0;
	vec4 leaf = texture(map, UV, f_bias);
#else
	vec4 leaf = texture(map, UV);
#endif
#ifdef ANKA_RICH_FOLIAGE
	float smaller = max(ANKA_SMALLER(map, UV), 0.0);
	float close = PROJECTION_MATRIX[3][3] < 0.5 ? (1.0 - smoothstep(5.0, 14.0, -VERTEX.z)) : 0.0;
	vec3 plane = cross(dFdx(VERTEX), dFdy(VERTEX));
	plane = dot(plane, plane) > 1.0e-24 ? normalize(plane) : NORMAL;
	float along = abs(dot(plane, normalize(VERTEX)));
#else
	float smaller = max(ANKA_SMALLER(map, UV), 0.0);
#endif
	// Only after the pictures are read: a pixel given up earlier leaves its neighbours without the step from which the size of the copy is found.
	if (!anka_mine(share, FRAGCOORD.xy)) discard;
#ifdef ANKA_FOLIAGE_BUNCHES
	float afar = smoothstep(0.8, 2.8, smaller);
	float usual = dot(textureLod(map, vec2(0.5), 12.0).rgb, vec3(0.3, 0.6, 0.1));
	vec3 colour = leaf.rgb * tint * mix(mix(0.72, 0.42, afar), mix(1.1, 1.08, afar), open);
	colour *= mix(1.0, clamp(dot(leaf.rgb, vec3(0.3, 0.6, 0.1)) / max(usual, 0.004), 0.35, 1.7), 0.85 * afar);
	colour = mix(vec3(dot(colour, vec3(0.3, 0.6, 0.1))), colour, 0.8 - 0.34 * min(anka_lamp_tone.r, 1.0));
#else
	vec3 colour = leaf.rgb * tint * mix(0.72, 1.1, open);
#endif
#ifdef ANKA_RICH_FOLIAGE
	if (box > 0.5 && PROJECTION_MATRIX[3][3] < 0.5 && dot(leaf.rgb, vec3(0.3, 0.6, 0.1)) < 0.22 * (1.0 - smoothstep(0.05, 0.45, abs(dot(NORMAL, VIEW))))) discard;
#endif
	ALBEDO = colour;
	// A smaller copy of a leafy picture is thinner than the leaves. This gives them their width back.
	ALPHA = clamp(leaf.a * (1.0 + 0.22 * smaller), 0.0, 1.0);
	// Not ALPHA_ANTIALIASING_EDGE: that would draw all leaves among the transparent things, at twice the price. README.md has the numbers.
#ifdef ANKA_TEMPORAL_DITHER
	bool gathers = anka_dither_turn > 0.0 && PROJECTION_MATRIX[3][3] < 0.5;
	if (gathers) ALPHA = clamp(leaf.a * (1.0 + 0.1 * smaller), 0.0, 1.0);
	ALPHA_SCISSOR_THRESHOLD = gathers ? mix(cutoff, 0.5 + 0.76 * anka_dither_calm * (anka_dither(FRAGCOORD.xy + 41.0) - 0.5), clamp(smaller * 0.7, 0.0, 1.0)) : cutoff;
#else
	ALPHA_SCISSOR_THRESHOLD = cutoff;
#endif
#ifdef ANKA_RICH_FOLIAGE
	ALPHA *= mix(1.0, smoothstep(0.06, 0.28, along), close);
#endif
	// NORMAL is already that of the crown. The engine turned it round on the far side of a pane: turn it back halfway.
	// Between two corners that look opposite ways it may have no length at all.
	NORMAL = normalize((FRONT_FACING ? NORMAL : -NORMAL) + vec3(0.0, 1e-4, 1e-4));
#ifdef ANKA_RICH_FOLIAGE
	float thin = 1.0;
	if (!sloped && close > 0.0) {
		NORMAL = normalize(NORMAL + (dot(plane, NORMAL) < 0.0 ? -plane : plane) * 1.4 * close);
		colour *= mix(1.0, 0.75 + 0.5 * along, close);
		ALBEDO = colour;
	}
#else
	float thin = 1.0;
#endif
	if (sloped) {
		vec3 slope = texture(slopes, UV).rgb;
		thin = slope.b;
#ifdef ANKA_RICH_FOLIAGE
		vec2 lean = (slope.rg * 2.0 - 1.0) * tilt * (1.0 + 1.1 * close);
		colour *= 1.0 + clamp(1.1 * (slope.r - slope.g) + 0.7 * (slope.r + slope.g - 1.0), -0.4, 0.4) * close;
		ALBEDO = colour;
#else
		vec2 lean = (slope.rg * 2.0 - 1.0) * tilt;
#endif
		// The directions in which the picture runs, from its neighbours on the screen: the meshes carry none.
		vec3 x = dFdx(VERTEX), y = dFdy(VERTEX), a = cross(y, NORMAL), b = cross(NORMAL, x);
		vec2 u = dFdx(UV), v = dFdy(UV);
		vec3 across = a * u.x + b * v.x, down = a * u.y + b * v.y;
		float most = max(dot(across, across), dot(down, down));
		// Laid on the direction of the crown, so that it stays round.
		if (most > 1e-20) NORMAL = normalize(NORMAL + sign(dot(x, a)) * (across * lean.x - down * lean.y) / sqrt(most));
	}
#ifdef ANKA_RICH_FOLIAGE
	BACKLIGHT = colour * through * vec3(1.1, 1.0, 0.9) * mix(2.6, 0.7, min(anka_lamp_tone.r, 1.0)) * mix(0.6, 1.5, open) * thin;
#else
	BACKLIGHT = colour * through * mix(0.4, 1.5, open) * thin;
#endif
	// Street lamps stand below most of a crown: its underside is bright, its top is not.
	float under = 0.5 - 0.5 * (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	EMISSION = colour * (vec3(0.8) + 4.0 * through) * mix(0.25, 1.0, open) * mix(0.3, 1.0, under) * anka_lamplight((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
	float street = anka_crown_sky(at, 1.0);
#ifdef ANKA_RICH_FOLIAGE
	EMISSION += 2.2 * anka_through_leaves(colour, through, daylight * street * thin, under);
	ROUGHNESS = rough * mix(1.0, 0.72, close);
	float front = mix(1.0, smoothstep(0.05, 0.5, dot(NORMAL, VIEW)), close);
	SPECULAR = shine * (1.0 - 0.8 * box) * (1.0 + 0.7 * close) * front * (1.0 - 0.9 * min(anka_lamp_tone.r, 1.0)) * open * mix(open, 1.0, 0.25 * close) * (1.0 - smoothstep(0.2, 0.55, under));
	AO = mix(0.2, 1.0, open) * street;
#else
	EMISSION += anka_through_leaves(colour, through, daylight * street * thin, under);
	ROUGHNESS = rough;
	// What looks up mirrors the sky. What looks to the side or down has its own crown before it, and grey patches in its shade otherwise.
	SPECULAR = shine * open * open * (1.0 - smoothstep(0.2, 0.55, under));
	// tools/planting reckons it for each corner. Held against light through a round crown, it is right to 0.06.
	AO = open * street;
#endif
#ifdef ANKA_FOLIAGE_BUNCHES
	AO_LIGHT_AFFECT = mix(0.15, 0.45, afar);
	SPECULAR *= 1.0 - 0.75 * afar;
#else
	AO_LIGHT_AFFECT = 0.15;
#endif
}
