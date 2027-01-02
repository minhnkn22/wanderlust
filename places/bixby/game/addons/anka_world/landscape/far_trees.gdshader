shader_type spatial;
render_mode diffuse_lambert, shadows_disabled;
// Far tree lines, windbreaks and village groves in one MultiMeshInstance3D draw call.
#define ANKA_SKY_NO_CLOUDS
#include "res://addons/anka_world/lighting/sky.gdshaderinc"
#ifdef ANKA_FC_AIR
#include "res://addons/anka_world/landscape/far_air.gdshaderinc"
#endif

#ifdef ANKA_FC_WET
uniform float wet = 0.0;
#endif

varying float anka_tr_height;
varying vec3 anka_tr_world;
#ifdef ANKA_FC_TREES_RICH
varying vec3 anka_tr_nrm;
varying flat float anka_tr_seed;
#endif

float anka_tr_hash(vec2 q) {
	vec3 p = fract(vec3(q.xyx) * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	anka_tr_height = clamp(VERTEX.y, 0.0, 1.0);
#ifdef ANKA_FC_TREES_RICH
	// INSTANCE_CUSTOM: x = form (0 broad dome, 1 upright/conical, 2 wide low bush/hedgerow),
	// y = lean/asymmetry, z = clumpiness, w = per-tree seed.
	float form = INSTANCE_CUSTOM.x;
	float asym = INSTANCE_CUSTOM.y;
	float clump = INSTANCE_CUSTOM.z;
	anka_tr_seed = INSTANCE_CUSTOM.w;

	vec3 v = VERTEX;
	float own = anka_tr_hash(MODEL_MATRIX[3].xz * 0.37 + v.xz * 7.1 + v.y * 3.3);
	// Shape profile modulation by species form.
	if (form > 0.5 && form < 1.5) {
		// Upright / conical tree: narrower top, fuller lower cone.
		float taper = mix(1.05, 0.35, smoothstep(0.15, 0.98, anka_tr_height));
		v.xz *= taper;
	} else if (form >= 1.5) {
		// Wide low hedgerow / bush clump: fuller base, flatter broad top.
		v.xz *= mix(1.25, 0.92, anka_tr_height);
		v.y *= 0.85;
	}
	// Multi-lobe organic irregularity so no two crowns share a silhouette.
	float lobe = 0.72 + 0.52 * own + 0.18 * sin(atan(v.z, v.x) * 3.0 + anka_tr_seed * 6.2831853) * clump;
	v.xz *= lobe;
	v.x += asym * anka_tr_height * 0.28;
	v.y *= 0.88 + 0.24 * own;
	VERTEX = v;
	anka_tr_world = (MODEL_MATRIX * vec4(v, 1.0)).xyz;
	anka_tr_nrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
#else
	// No two trees of a row are alike: every corner is pulled in or out by a quarter, other for every tree.
	float own = anka_tr_hash(MODEL_MATRIX[3].xz * 0.37 + VERTEX.xz * 7.1 + VERTEX.y * 3.3);
	VERTEX *= vec3(0.78 + 0.44 * own, 0.9 + 0.2 * own, 0.78 + 0.44 * own);
	anka_tr_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
#endif
}

void fragment() {
#ifdef ANKA_FC_TREES_RICH
	float shade = mix(0.28, 1.14, smoothstep(0.0, 0.78, anka_tr_height));
	float leaf_a = anka_tr_hash(floor(anka_tr_world.xz * 0.55) + vec2(anka_tr_seed * 13.0));
	float leaf_b = anka_tr_hash(floor(anka_tr_world.xz * 0.18 + vec2(7.3, 11.1)));
	float mottle = mix(0.82, 1.18, leaf_a * 0.6 + leaf_b * 0.4);
	// Warm sunlit top crown vs cooler understory shadow, fading cleanly at dusk/night.
	float day_sun = smoothstep(0.02, 0.25, anka_sun_dir.y) * (1.0 - anka_overcast * 0.7);
	float sun_dot = clamp(dot(normalize(anka_tr_nrm), anka_sun_dir), 0.0, 1.0);
	vec3 tint = mix(vec3(0.90, 0.97, 1.04), vec3(1.12, 1.06, 0.92), sun_dot * anka_tr_height * day_sun);
	vec3 col = clamp(COLOR.rgb * shade * mottle * tint, vec3(0.0), vec3(1.0));
	float rough = 0.94;
	float spec = 0.12;
#else
	// Dark at the foot, where undergrowth and the crown's own shade are.
	float shade = mix(0.34, 1.12, smoothstep(0.0, 0.75, anka_tr_height));
	float mottle = 0.88 + 0.24 * anka_tr_hash(floor(anka_tr_world.xz * 0.45));
	vec3 col = clamp(COLOR.rgb * shade * mottle, vec3(0.0), vec3(1.0));
	float rough = 0.94;
	float spec = 0.12;
#endif
#ifdef ANKA_FC_WET
	if (wet > 0.001) {
		col *= 1.0 - 0.15 * wet;
		rough = mix(rough, 0.52, wet * 0.6);
		spec = mix(spec, 0.28, wet * 0.5);
	}
#endif
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = spec;
#ifdef ANKA_FC_AIR
	FOG = anka_fc_fog((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz, length(VERTEX));
#else
	FOG = anka_distance((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz, length(VERTEX));
#endif
}
