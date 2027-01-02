shader_type spatial;
// Far merged city blocks built by tools/houses/far_blocks.py and addons/anka_world/architecture/blocks.gd.
// One surface per block (one draw call per block or fewer) carrying walls, roofs and cut-in window openings.
//
// UV       metres along and up the face
// UV2.x    surface slice index (>= 0 for walls/roofs, < 0 for window openings)
// UV2.y    finish gloss (-1..1 for walls/roofs) or deterministic window seed (0..1 for windows)
// COLOR    rgb linear reflectance (wall, roof or window glass), a baked sky visibility (0..1)
#define ANKA_SKY_NO_CLOUDS
#include "res://addons/anka_world/environment/field.gdshaderinc"
#include "res://addons/anka_world/lighting/air.gdshaderinc"

// How far night has fallen (0 day, 1 night) and radiance of lit windows.
uniform float anka_blocks_night : hint_range(0.0, 1.0) = 0.0;
uniform float anka_blocks_glow = 1.3;
// Share of windows that light up at night.
uniform float anka_blocks_lit_share : hint_range(0.0, 1.0) = 0.45;
// Warm interior lamp colour (linear).
uniform vec3 anka_blocks_lamp_color = vec3(1.0, 0.72, 0.36);

varying vec3 anka_blk_world;
varying vec3 anka_blk_normal;

float anka_blk_hash(vec2 q) {
	vec3 p = fract(vec3(q.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	anka_blk_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	anka_blk_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 base_col = COLOR.rgb;
	vec3 nrm = normalize(anka_blk_normal);
	float baked_sky = clamp(COLOR.a, 0.0, 1.0);
	vec2 field_occ = anka_field_surface(anka_blk_world, nrm);
	vec2 field_ao = anka_field_occlusion(field_occ.x, field_occ.y);
	float sky_ao = min(field_ao.x, baked_sky);

	if (UV2.x < -0.5) {
		// Window opening cut directly into the facade: zero coplanar overlap.
		float win_seed = fract(UV2.y);
		float is_lit = step(1.0 - anka_blocks_lit_share, win_seed);
		float tone_var = 0.75 + 0.5 * anka_blk_hash(vec2(win_seed * 97.0, 3.0));
		ALBEDO = base_col;
		ROUGHNESS = 0.18;
		SPECULAR = 0.65;
		METALLIC = 0.05;
		EMISSION = anka_blocks_lamp_color * (anka_blocks_glow * anka_blocks_night * is_lit * tone_var);
		AO = sky_ao;
		AO_LIGHT_AFFECT = field_ao.y;
	} else {
		// Wall or roof surface: subtle distance-safe micro-variation so large plains do not shimmer.
		vec2 tile_uv = UV * 0.45;
		float fw = max(fwidth(tile_uv.x), fwidth(tile_uv.y));
		float detail = clamp(1.0 - fw * 1.4, 0.0, 1.0);
		float grain = anka_blk_hash(floor(tile_uv * 2.0) + vec2(UV2.x * 13.0, 7.0)) - 0.5;
		ALBEDO = clamp(base_col * (1.0 + 0.06 * detail * grain), vec3(0.0), vec3(1.0));
		float gloss = clamp(UV2.y, 0.0, 1.0);
		float rough_boost = max(-UV2.y, 0.0) * 0.12;
		ROUGHNESS = clamp(mix(0.86, 0.22, gloss) + rough_boost, 0.08, 1.0);
		SPECULAR = mix(0.28, 0.55, gloss);
		METALLIC = 0.0;
		EMISSION = vec3(0.0);
		AO = sky_ao;
		AO_LIGHT_AFFECT = field_ao.y;
	}
	FOG = anka_air(anka_blk_world, CAMERA_POSITION_WORLD);
}
