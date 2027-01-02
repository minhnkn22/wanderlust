shader_type spatial;
render_mode diffuse_lambert, shadows_disabled;
// Far village buildings drawn in one MultiMeshInstance3D: configurable painted walls,
// roof silhouettes (flat, gable, hip, shed, parapet/stairhead via INSTANCE_CUSTOM when
// ANKA_FC_SILHOUETTES is defined), side faces, facade window rows and warm night emission.
#define ANKA_SKY_NO_CLOUDS
#include "res://addons/anka_world/lighting/sky.gdshaderinc"
#ifdef ANKA_FC_AIR
#include "res://addons/anka_world/landscape/far_air.gdshaderinc"
#endif

uniform vec3 anka_vlg_roof_a = vec3(0.22, 0.09, 0.06);
uniform vec3 anka_vlg_roof_b = vec3(0.10, 0.16, 0.24);
uniform vec3 anka_vlg_roof_c = vec3(0.30, 0.29, 0.27);
uniform vec2 anka_vlg_roof_split = vec2(0.45, 0.72);
uniform vec3 anka_vlg_side_col = vec3(0.30, 0.27, 0.24);
uniform vec2 anka_vlg_window_grid = vec2(2.2, 3.2);
uniform float anka_vlg_night : hint_range(0.0, 1.0) = 0.0;
uniform float anka_vlg_glow = 1.4;
uniform float anka_vlg_lit_share : hint_range(0.0, 1.0) = 0.42;
uniform vec3 anka_vlg_lamp_col = vec3(1.0, 0.74, 0.38);

#ifdef ANKA_FC_WET
uniform float wet = 0.0;
#endif

#ifdef ANKA_FC_SILHOUETTES
// Data-driven per-kind house tables (up to 16 kinds, 16 roof tones, 4 night lamp hues).
uniform vec3 anka_vlg_roof_pal[16];
// xy = window_grid (col_m, row_m), z = sides (0 none, 1 front ±Z, 2 long ±X, 3 all 4), w = lit_share.
uniform vec4 anka_vlg_kind_win[16];
// rgb = linear side wall tone, w = side mix share (0..1).
uniform vec4 anka_vlg_kind_side[16];
uniform vec3 anka_vlg_lamps[4];
varying float anka_vlg_is_roof;
varying flat int anka_vlg_kind;
varying flat int anka_vlg_roof_idx;
varying flat float anka_vlg_seed;
#endif

varying vec3 anka_vlg_local;
varying vec3 anka_vlg_size;
varying vec3 anka_vlg_face;
varying flat vec2 anka_vlg_house;

float anka_vlg_hash(vec2 q) {
	vec3 p = fract(vec3(q.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	anka_vlg_size = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
	anka_vlg_house = MODEL_MATRIX[3].xz;
#ifdef ANKA_FC_SILHOUETTES
	// Unified house mesh has base y in [0, 1], part id in UV2.x (0=wall, 1=roof slope, 2=end gable/hip, 3=stairhead)
	// and lift role in UV2.y (0=fixed, 1=ridge/apex/top, 2=shed high eave on +X).
	float rise = INSTANCE_CUSTOM.x;
	float form = INSTANCE_CUSTOM.y;
	anka_vlg_kind = clamp(int(INSTANCE_CUSTOM.z + 0.5), 0, 15);
	anka_vlg_seed = INSTANCE_CUSTOM.w;
	anka_vlg_roof_idx = clamp(int(COLOR.a * 15.0 + 0.5), 0, 15);

	int part = int(UV2.x + 0.5);
	int role = int(UV2.y + 0.5);
	vec3 v = VERTEX;
	vec3 n = NORMAL;
	float roof_mark = 0.0;

	bool is_shed = form >= 1.0 && form < 2.0 && rise > 0.001;
	bool is_parapet = form >= 2.0 && rise > 0.001;
	bool is_pitched = form < 1.0 && rise > 0.001;
	float hip = is_pitched ? clamp(form, 0.0, 0.45) : 0.0;

	if (part == 0) {
		// Main walls: for shed roofs, +X top vertices lift by rise.
		if (is_shed && role == 2) {
			v.y += rise;
		}
	} else if (part == 1) {
		roof_mark = 1.0;
		if (is_pitched) {
			// Pitched/hipped roof slopes: lift ridge (role == 1), pull ridge Z inward by hip, slight eave overhang.
			if (role == 1) {
				v.y = 1.0 + rise;
				v.z = sign(v.z) * (hip < 0.01 ? 0.52 : (0.5 - hip));
			} else {
				v.x *= 1.06;
				v.z *= 1.04;
			}
			float side_s = sign(UV.x - 0.5);
			n = normalize(vec3(side_s * rise, 0.5, 0.0));
		} else if (is_shed) {
			if (role == 2) {
				v.y = 1.0 + rise;
			} else if (role == 1) {
				v.x = 0.5;
				v.y = 1.0 + rise;
			}
			v.x *= 1.04;
			v.z *= 1.04;
			n = normalize(vec3(-rise, 1.0, 0.0));
		} else {
			// Flat or parapet main roof at y = 1.0.
			v.y = 1.0;
			n = vec3(0.0, 1.0, 0.0);
		}
	} else if (part == 2) {
		// End triangles on +Z and -Z: vertical wall gable when hip < 0.01, sloped hip roof otherwise.
		if (is_pitched) {
			if (role == 1) {
				v.y = 1.0 + rise;
				v.z = sign(v.z) * (0.5 - hip);
			} else {
				v.x *= hip >= 0.01 ? 1.06 : 1.0;
				v.z *= hip >= 0.01 ? 1.04 : 1.0;
			}
			if (hip >= 0.01) {
				roof_mark = 1.0;
				n = normalize(vec3(0.0, hip, sign(UV.x - 0.5) * rise));
			} else {
				roof_mark = 0.0;
				n = vec3(0.0, 0.0, sign(UV.x - 0.5));
			}
		} else {
			v = vec3(0.0, 1.0, 0.0);
			n = vec3(0.0, 1.0, 0.0);
		}
	} else {
		// Part 3: rooftop stairhead / terrace penthouse box when is_parapet, collapsed otherwise.
		if (is_parapet) {
			float z_off = (fract(form) - 0.5) * 0.35;
			float x_off = (anka_vlg_seed - 0.5) * 0.20;
			v.x = v.x * 0.52 + x_off;
			v.z = v.z * 0.44 + z_off;
			v.y = 1.0 + v.y * rise;
			roof_mark = n.y > 0.5 ? 1.0 : 0.0;
		} else {
			v = vec3(0.0, 1.0, 0.0);
			n = vec3(0.0, 1.0, 0.0);
		}
	}
	VERTEX = v;
	NORMAL = n;
	anka_vlg_local = vec3(v.x + 0.5, v.y, v.z + 0.5);
	anka_vlg_face = n;
	anka_vlg_is_roof = roof_mark;
#else
	anka_vlg_local = VERTEX + 0.5;
	anka_vlg_face = NORMAL;
#endif
}

void fragment() {
	vec3 m = anka_vlg_local * anka_vlg_size;
	vec3 wall = COLOR.rgb;
	vec3 emit = vec3(0.0);
	float rough = 0.9;
	float spec = 0.25;
#ifdef ANKA_FC_SILHOUETTES
	if (anka_vlg_is_roof > 0.5) {
		vec3 rcol = anka_vlg_roof_pal[anka_vlg_roof_idx];
		// Subtle roof tile / corrugated seam variation per building without shimmer.
		rcol *= mix(0.88, 1.12, anka_vlg_seed);
		wall = rcol;
		rough = 0.82;
		spec = 0.30;
	} else {
		vec4 k_win = anka_vlg_kind_win[anka_vlg_kind];
		vec4 k_side = anka_vlg_kind_side[anka_vlg_kind];
		bool is_z = abs(anka_vlg_face.z) > 0.5;
		bool is_x = abs(anka_vlg_face.x) > 0.5;
		int mode = int(k_win.z + 0.5);
		bool has_win = (mode == 1 && is_z) || (mode == 2 && is_x) || (mode == 3 && (is_z || is_x));
		if (is_x && mode == 1 && k_side.w > 0.001) {
			wall = mix(wall, k_side.rgb, k_side.w);
		} else if (is_z && mode == 2 && k_side.w > 0.001) {
			wall = mix(wall, k_side.rgb, k_side.w);
		}
		// Subtle darkening near the ground and under eaves for natural vertical depth.
		float v_ao = mix(0.76, 1.0, smoothstep(0.0, 2.5, m.y));
		float eave_ao = mix(1.0, 0.84, smoothstep(anka_vlg_size.y - 1.2, anka_vlg_size.y, m.y));
		wall *= v_ao * eave_ao;
		if (has_win && m.y > 0.8 && m.y < anka_vlg_size.y - 0.45) {
			vec2 grid = max(k_win.xy, vec2(0.9));
			float along = is_z ? m.x : m.z;
			vec2 cell_uv = vec2(along / grid.x, (m.y - 0.3) / grid.y);
			vec2 fw = clamp(fwidth(cell_uv), vec2(0.0), vec2(2.0));
			float fw_m = max(fw.x, fw.y);
			vec2 w = fract(cell_uv);
			float wx = smoothstep(0.24 - fw.x, 0.24 + fw.x, w.x) * (1.0 - smoothstep(0.76 - fw.x, 0.76 + fw.x, w.x));
			float wy = smoothstep(0.24 - fw.y, 0.24 + fw.y, w.y) * (1.0 - smoothstep(0.76 - fw.y, 0.76 + fw.y, w.y));
			float pane = mix(wx * wy, 0.24, smoothstep(0.35, 1.2, fw_m));
			wall = mix(wall, wall * 0.20, pane);
			rough = mix(rough, 0.22, pane * (1.0 - smoothstep(0.35, 1.2, fw_m)));
			if (anka_vlg_night > 0.001) {
				vec2 cell_id = floor(cell_uv) + floor(anka_vlg_house * 0.13) + vec2(is_z ? 0.0 : 37.0, anka_vlg_seed * 19.0);
				float w_seed = anka_vlg_hash(cell_id);
				float lit_prob = clamp(k_win.w * (anka_vlg_lit_share / 0.42), 0.0, 0.95);
				float lit = step(1.0 - lit_prob, w_seed);
				int l_idx = clamp(int(anka_vlg_hash(cell_id + vec2(11.3, 5.7)) * 4.0), 0, 3);
				vec3 l_col = anka_vlg_lamps[l_idx];
				// Keep distant lit windows visible instead of vanishing into sub-pixel filter.
				float glow_mask = mix(wx * wy, lit_prob * 0.32, smoothstep(0.45, 1.4, fw_m));
				emit = l_col * (anka_vlg_glow * anka_vlg_night * mix(lit, 1.0, smoothstep(0.65, 1.4, fw_m)) * glow_mask * (0.65 + 0.70 * w_seed));
			}
		}
	}
#else
	float roof_seed = COLOR.a;
	if (anka_vlg_face.y > 0.5) {
		wall = roof_seed < anka_vlg_roof_split.x ? anka_vlg_roof_a
			: roof_seed < anka_vlg_roof_split.y ? anka_vlg_roof_b
			: anka_vlg_roof_c;
	} else if (abs(anka_vlg_face.z) > 0.5) {
		vec2 grid = max(anka_vlg_window_grid, vec2(0.8));
		vec2 cell_uv = vec2(m.x / grid.x, (m.y - 0.3) / grid.y);
		vec2 w = fract(cell_uv);
		if (w.x > 0.25 && w.x < 0.75 && w.y > 0.25 && w.y < 0.75 && m.y > 0.8 && m.y < anka_vlg_size.y - 0.5) {
			wall *= 0.22;
			if (anka_vlg_night > 0.001) {
				float seed = anka_vlg_hash(floor(cell_uv) + floor(anka_vlg_house * 0.1));
				float lit = step(1.0 - anka_vlg_lit_share, seed);
				emit = anka_vlg_lamp_col * (anka_vlg_glow * anka_vlg_night * lit * (0.7 + 0.6 * seed));
			}
		}
	} else {
		wall = mix(wall, anka_vlg_side_col, 0.55);
	}
#endif
#ifdef ANKA_FC_WET
	if (wet > 0.001) {
#ifdef ANKA_FC_SILHOUETTES
		wall *= 1.0 - mix(0.14, 0.24, anka_vlg_is_roof) * wet;
		rough = mix(rough, mix(0.55, 0.30, anka_vlg_is_roof), wet * 0.75);
		spec = mix(spec, 0.45, wet * anka_vlg_is_roof);
#else
		wall *= 1.0 - 0.18 * wet;
		rough = mix(rough, 0.42, wet * 0.6);
#endif
	}
#endif
	ALBEDO = wall;
	EMISSION = emit;
	ROUGHNESS = rough;
	SPECULAR = spec;
#ifdef ANKA_FC_AIR
	FOG = anka_fc_fog((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz, length(VERTEX));
#else
	FOG = anka_distance((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz, length(VERTEX));
#endif
}
