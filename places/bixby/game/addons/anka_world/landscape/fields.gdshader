shader_type spatial;
render_mode world_vertex_coords, diffuse_lambert, shadows_disabled;
// Far fields to the horizon: warped agricultural blocks split into crop parcels,
// ditches/waterways and farm tracks, with optional pass-through of an unloaded town plan
// inside `anka_fld_town`. Guarded by anka_finite() and anka_bounded() for horizon slivers.
#define ANKA_SKY_NO_CLOUDS
#include "res://addons/anka_world/vegetation/vegetation.gdshaderinc"
#include "res://addons/anka_world/lighting/sky.gdshaderinc"
#include "res://addons/anka_world/paving/lies.gdshaderinc"
#include "res://addons/anka_world/finite.gdshaderinc"
#ifdef ANKA_FC_FIELD
#include "res://addons/anka_world/environment/field.gdshaderinc"
#endif
#ifdef ANKA_FC_AIR
#include "res://addons/anka_world/landscape/far_air.gdshaderinc"
#endif

// Optional town-plan pass-through (disabled when anka_fld_town.z <= 0.0).
uniform sampler2D anka_fld_land : filter_nearest, repeat_disable, hint_default_black;
uniform sampler2D anka_fld_drifts : hint_default_white, filter_linear, repeat_disable;
uniform vec4 anka_fld_town = vec4(0.0, 0.0, 0.0, 0.0);
// Where a place draws ground of its own (x, z, wide, deep). Nothing of the fields is drawn there.
uniform vec4 anka_fld_hole = vec4(0.0, 0.0, 0.0, 0.0);
uniform vec3 anka_fld_tones[16];
uniform vec4 anka_fld_drift[16];
uniform int anka_fld_row_of[11];

// Field layout: block size (m), warp (scale m, amplitude m), parcel size (min_w, span_w, min_l, span_l).
uniform vec2 anka_fld_block = vec2(330.0, 250.0);
uniform vec2 anka_fld_warp = vec2(700.0, 260.0);
uniform vec4 anka_fld_parcel = vec4(11.0, 14.0, 62.0, 30.0);

// Four linear crop/ground tones and three cumulative share thresholds (0..1).
uniform vec3 anka_fld_crop_a = vec3(0.115, 0.100, 0.052);
uniform vec3 anka_fld_crop_b = vec3(0.062, 0.108, 0.030);
uniform vec3 anka_fld_crop_c = vec3(0.070, 0.075, 0.065);
uniform vec3 anka_fld_crop_d = vec3(0.130, 0.105, 0.070);
uniform vec3 anka_fld_shares = vec3(0.16, 0.80, 0.89);

// Parcel borders, tracks and ditches/water channels (linear colours + widths in metres).
uniform vec3 anka_fld_border_col = vec3(0.060, 0.075, 0.030);
uniform vec3 anka_fld_track_col = vec3(0.160, 0.145, 0.115);
uniform vec3 anka_fld_water_col = vec3(0.030, 0.055, 0.062);
// x: parcel border width, y: track half-width at block edge, z: water ditch half-width (<= 0 disables water).
uniform vec3 anka_fld_widths = vec3(0.5, 6.0, 3.0);

#ifdef ANKA_FC_WET
uniform float wet = 0.0;
#endif
#ifdef ANKA_FC_DETAIL
// Dynamic loaded town section cutout box (x, z, w, d) and circle (cx, cz, r, 0) to prevent Z-fighting.
uniform vec4 anka_fld_loaded = vec4(0.0, 0.0, 0.0, 0.0);
uniform vec4 anka_fld_loaded_circle = vec4(0.0, 0.0, 0.0, 0.0);
// 1.0 discards ANKA_WATER inside town_rect (when lagoon draws it); 0.0 shades water directly.
uniform float anka_fld_water_cutout = 1.0;
// Soft town-edge transition width in metres (0.0 = sharp rectangle).
uniform float anka_fld_town_blend = 0.0;
// Furrow/crop-row striation strength (0..1) and grassy ditch bank tint.
uniform float anka_fld_furrows = 0.55;
uniform vec3 anka_fld_bank_col = vec3(0.048, 0.074, 0.028);
// Optional procedural arterial canals across multiple blocks: x=spacing(m), y=warp_amp(m), z=half_width(m), w=bank_width(m).
uniform vec4 anka_fld_canal = vec4(1800.0, 320.0, 0.0, 8.0);
#endif

varying vec3 at;
varying vec3 anka_fld_nrm;

void vertex() {
	at = VERTEX;
	anka_fld_nrm = normalize(NORMAL);
}

void fragment() {
	vec3 pos3 = anka_finite(at);
	vec2 pos = pos3.xz;
	if (all(greaterThan(pos, anka_fld_hole.xy)) && all(lessThan(pos, anka_fld_hole.xy + anka_fld_hole.zw))) {
		discard;
	}
#ifdef ANKA_FC_DETAIL
	if (anka_fld_loaded.z > 0.0 && anka_fld_loaded.w > 0.0
			&& all(greaterThan(pos, anka_fld_loaded.xy))
			&& all(lessThan(pos, anka_fld_loaded.xy + anka_fld_loaded.zw))) {
		discard;
	}
	if (anka_fld_loaded_circle.z > 0.0
			&& distance(pos, anka_fld_loaded_circle.xy) < anka_fld_loaded_circle.z) {
		discard;
	}
#endif
	vec3 col;
	float rough = 0.95;
	float spec = 0.2;
#ifdef ANKA_FC_DETAIL
	float water_share = 0.0;
	float paved_share = 0.0;
	vec3 emit = vec3(0.0);
	float town_w = 0.0;
	vec3 town_col = vec3(0.0);
	float town_rough = 0.95;
	float town_spec = 0.2;
	float town_water = 0.0;
	float town_paved = 0.0;
#endif
	bool in_town = false;
	if (anka_fld_town.z > 0.0 && anka_fld_town.w > 0.0) {
		vec2 where = (pos - anka_fld_town.xy) / anka_fld_town.zw;
		if (all(greaterThan(where, vec2(0.0))) && all(lessThan(where, vec2(1.0)))) {
			in_town = true;
			int finish = anka_lies(pos);
			if (finish == ANKA_WATER) {
#ifdef ANKA_FC_DETAIL
				if (anka_fld_water_cutout > 0.5) {
					discard;
				}
				town_col = anka_fld_water_col;
				town_rough = 0.42;
				town_spec = 0.36;
				town_water = 1.0;
				town_w = 1.0;
#else
				discard;
#endif
			} else {
				int row = finish == ANKA_GROUND ? int(texture(anka_fld_land, where).r * 255.0 + 0.5) : anka_fld_row_of[clamp(finish, 0, 10)];
				if (row < 0 || row > 15) {
					row = clamp(anka_fld_row_of[6], 0, 15);
				}
				col = anka_fld_tones[row] * mix(0.85, 1.15, anka_patch(pos, 23.0, 5u)) * anka_lawn_tint(pos, anka_fld_drift[row], texture(anka_fld_drifts, where).r);
#ifdef ANKA_FC_DETAIL
				town_col = col;
				town_paved = (finish == ANKA_ROAD || finish == ANKA_PAVEMENT || finish == ANKA_PATH || finish == ANKA_KERB || finish == ANKA_HOUSE) ? 1.0 : 0.0;
				town_rough = mix(0.95, 0.84, town_paved);
				town_spec = mix(0.20, 0.34, town_paved);
				if (anka_fld_town_blend > 0.5 && finish == ANKA_NOTHING) {
					vec2 margin = min(pos - anka_fld_town.xy, anka_fld_town.xy + anka_fld_town.zw - pos);
					float warp_edge = (anka_patch(pos, 140.0, 13u) - 0.5) * anka_fld_town_blend * 0.7;
					town_w = smoothstep(0.0, anka_fld_town_blend, min(margin.x, margin.y) + warp_edge);
				} else {
					town_w = 1.0;
				}
				if (town_w < 0.999) {
					in_town = false;
				}
#endif
			}
		}
	}
	if (!in_town) {
		vec2 blk_sz = max(anka_fld_block, vec2(20.0));
		float warp_sc = max(anka_fld_warp.x, 10.0);
		vec2 warp_off = vec2(anka_patch(pos, warp_sc, 1u), anka_patch(pos, warp_sc, 2u)) * anka_fld_warp.y;
		vec2 q = (pos + warp_off) / blk_sz;
		ivec2 blk_id = ivec2(floor(q));
		vec4 blk_hash = anka_cell_hash(blk_id, 7u);
		vec2 in_blk = fract(q) * blk_sz;
		vec2 plot_xy = blk_hash.x < 0.5 ? in_blk : in_blk.yx;
		vec2 plot_sz = vec2(
			max(anka_fld_parcel.x + anka_fld_parcel.y * blk_hash.y, 2.0),
			max(anka_fld_parcel.z + anka_fld_parcel.w * blk_hash.z, 4.0)
		);
#ifdef ANKA_FC_DETAIL
		vec2 plot_jitter = (vec2(anka_patch(pos, 18.0, 17u), anka_patch(pos, 18.0, 19u)) - 0.5) * 1.4;
		vec2 plot_p = plot_xy + plot_jitter;
#else
		vec2 plot_p = plot_xy;
#endif
		vec4 plot_hash = anka_cell_hash(blk_id * 64 + ivec2(floor(plot_p / plot_sz)), 9u);
		col = plot_hash.x < anka_fld_shares.x ? anka_fld_crop_a
			: plot_hash.x < anka_fld_shares.y ? anka_fld_crop_b
			: plot_hash.x < anka_fld_shares.z ? anka_fld_crop_c
			: anka_fld_crop_d;
		col *= mix(0.80, 1.20, plot_hash.y);

		float px_m = anka_bounded(length(fwidth(pos)));
#ifdef ANKA_FC_DETAIL
		// Anti-aliased ploughing / crop rows along the parcel's long axis + organic soil moisture variation.
		if (anka_fld_furrows > 0.01) {
			float row_pitch = mix(1.4, 2.8, plot_hash.z);
			float row_vis = (1.0 - smoothstep(row_pitch * 0.35, row_pitch * 1.4, px_m)) * anka_fld_furrows;
			float row_wave = sin(plot_xy.x * (6.2831853 / row_pitch) + plot_hash.w * 6.2831853);
			col *= 1.0 + row_wave * 0.11 * row_vis;
		}
		float vigor = mix(0.84, 1.16, anka_patch(pos, 38.0, 23u)) * mix(0.90, 1.10, anka_patch(pos, 170.0, 27u));
		col *= vigor;
#endif
		vec2 plot_mod = mod(plot_p, plot_sz);
		vec2 edge_d = min(plot_mod, plot_sz - plot_mod);
		float border_w = max(anka_fld_widths.x, 0.0);
		if (border_w > 0.01) {
			float border_m = (1.0 - smoothstep(border_w * 0.4, border_w + px_m, min(edge_d.x, edge_d.y))) * min(1.0, 0.8 / max(px_m, 0.01));
			col = mix(col, anka_fld_border_col, border_m);
		}

		vec2 blk_edge = min(in_blk, blk_sz - in_blk);
		float edge_min = min(blk_edge.x, blk_edge.y);
		if (anka_fld_widths.y > 0.05) {
			float track_m = 1.0 - smoothstep(max(anka_fld_widths.y - 1.0, 0.0), anka_fld_widths.y + px_m, edge_min);
			col = mix(col, anka_fld_track_col, track_m);
#ifdef ANKA_FC_DETAIL
			paved_share = max(paved_share, track_m * 0.65);
#endif
		}
		if (anka_fld_widths.z > 0.05) {
#ifdef ANKA_FC_DETAIL
			float bank_m = 1.0 - smoothstep(anka_fld_widths.z, anka_fld_widths.z + 2.2 + px_m, edge_min);
			col = mix(col, anka_fld_bank_col, bank_m * 0.75);
			float water_m = 1.0 - smoothstep(max(anka_fld_widths.z - 1.0, 0.0), anka_fld_widths.z + px_m, edge_min);
			col = mix(col, anka_fld_water_col, water_m);
			// Narrow field ditches sit between crop banks and stay dark at grazing dusk angles.
			rough = mix(rough, 0.72, water_m);
			spec = mix(spec, 0.24, water_m);
			water_share = max(water_share, water_m);
#else
			float water_m = 1.0 - smoothstep(max(anka_fld_widths.z - 1.0, 0.0), anka_fld_widths.z + px_m, edge_min);
			col = mix(col, anka_fld_water_col, water_m);
			rough = mix(rough, 0.20, water_m);
			spec = mix(spec, 0.65, water_m);
#endif
		}
#ifdef ANKA_FC_DETAIL
		// Optional procedural arterial canals cutting across multiple field blocks.
		if (anka_fld_canal.z > 0.1 && anka_fld_canal.x > 50.0) {
			vec2 c_warp = vec2(anka_patch(pos, anka_fld_canal.x * 0.8, 41u) - 0.5, anka_patch(pos, anka_fld_canal.x * 0.8, 43u) - 0.5) * anka_fld_canal.y;
			vec2 cq = mod(pos + c_warp, vec2(anka_fld_canal.x));
			vec2 cd = min(cq, vec2(anka_fld_canal.x) - cq);
			float c_dist = min(cd.x, cd.y);
			float cb_m = 1.0 - smoothstep(anka_fld_canal.z, anka_fld_canal.z + max(anka_fld_canal.w, 1.0) + px_m, c_dist);
			col = mix(col, anka_fld_bank_col, cb_m * 0.85);
			float cw_m = 1.0 - smoothstep(max(anka_fld_canal.z - 1.5, 0.0), anka_fld_canal.z + px_m, c_dist);
			col = mix(col, anka_fld_water_col, cw_m);
			rough = mix(rough, 0.48, cw_m);
			spec = mix(spec, 0.34, cw_m);
			water_share = max(water_share, cw_m);
		}
#endif
		col *= mix(0.90, 1.10, anka_patch(pos, 90.0, 5u));
	}
#ifdef ANKA_FC_DETAIL
	if (town_w > 0.0) {
		col = mix(col, town_col, town_w);
		rough = mix(rough, town_rough, town_w);
		spec = mix(spec, town_spec, town_w);
		water_share = mix(water_share, town_water, town_w);
		paved_share = mix(paved_share, town_paved, town_w);
	}
#endif
#ifdef ANKA_FC_WET
	if (wet > 0.001) {
#ifdef ANKA_FC_DETAIL
		float dry_ground = 1.0 - water_share;
		col *= 1.0 - mix(0.28, 0.35, paved_share) * wet * dry_ground;
		rough = mix(rough, mix(0.52, 0.22, paved_share), wet * dry_ground);
		spec = mix(spec, mix(0.32, 0.48, paved_share), wet * dry_ground);
#else
		col *= 1.0 - 0.32 * wet;
		rough = mix(rough, 0.26, wet);
		spec = mix(spec, 0.45, wet);
#endif
	}
#endif
#ifdef ANKA_FC_DETAIL
	if (water_share > 0.01) {
		// Let Godot's sky radiance cubemap provide natural water reflection without double-counting into bright dusk stripes.
		col *= 1.0 - water_share * 0.18;
	}
#endif
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = spec;
#ifdef ANKA_FC_FIELD
	if (anka_field_far_frame.z > 0.0 || anka_field_near_frame.z > 0.0) {
		float f_ao = anka_field(pos3).x;
		AO = f_ao;
		AO_LIGHT_AFFECT = 0.0;
		if (anka_canyon_shade.x > 0.0) {
#ifdef ANKA_FC_DETAIL
			emit += ALBEDO * anka_canyon_thrown * length(anka_canyon_shade.zw) * 0.5 * (1.0 - f_ao);
#else
			EMISSION = ALBEDO * anka_canyon_thrown * length(anka_canyon_shade.zw) * 0.5 * (1.0 - f_ao);
#endif
		}
	}
#endif
#ifdef ANKA_FC_DETAIL
	EMISSION = emit;
#endif
#ifdef ANKA_FC_AIR
	FOG = anka_fc_fog((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz, length(VERTEX));
#else
	FOG = anka_distance((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz, length(VERTEX));
#endif
	NORMAL = normalize((VIEW_MATRIX * vec4(anka_fld_nrm, 0.0)).xyz);
}
