shader_type spatial;
render_mode world_vertex_coords, diffuse_lambert, shadows_disabled;
// Far country dykes (raised earthen embankments with crest tracks) and major canals
// (banked waterways with sky sheen). Optional 0-or-1 draw call per layer.
#define ANKA_SKY_NO_CLOUDS
#include "res://addons/anka_world/vegetation/vegetation.gdshaderinc"
#include "res://addons/anka_world/lighting/sky.gdshaderinc"
#include "res://addons/anka_world/finite.gdshaderinc"
#include "res://addons/anka_world/landscape/far_air.gdshaderinc"

uniform float wet = 0.0;

varying vec3 at;
varying vec3 anka_bnd_nrm;

void vertex() {
	at = VERTEX;
	anka_bnd_nrm = normalize(NORMAL);
}

void fragment() {
	vec3 pos3 = anka_finite(at);
	vec2 pos = pos3.xz;
	float px_m = anka_bounded(length(fwidth(pos)));
	float is_water = COLOR.a;
	vec3 col = COLOR.rgb;
	float rough = 0.92;
	float spec = 0.22;
	vec3 emit = vec3(0.0);
	vec3 n_world = normalize(anka_bnd_nrm);

	if (is_water > 0.5) {
		float ripple_fade = 1.0 - smoothstep(0.6, 4.5, px_m);
		float r1 = sin(pos.x * 0.45 + pos.y * 0.31 + anka_cloud_clock * 1.1);
		float r2 = sin(pos.x * 0.27 - pos.y * 0.53 + anka_cloud_clock * 0.85);
		vec2 rip = vec2(r1 * 0.025 + r2 * 0.018, r2 * 0.025 - r1 * 0.016) * ripple_fade;
		n_world = normalize(vec3(rip.x, 1.0, rip.y));
		float murk = mix(0.88, 1.12, anka_patch(pos, 55.0, 31u));
		col = col * murk;
		rough = mix(0.32, 0.24, wet);
		spec = 0.42;
	} else {
		float var_m = mix(0.86, 1.14, anka_patch(pos, 32.0, 29u));
		float grain = mix(0.92, 1.08, anka_patch(pos, 6.0, 37u)) * (1.0 - smoothstep(1.5, 6.0, px_m));
		col *= var_m * mix(1.0, grain, 0.5);
		col *= 1.0 - 0.30 * wet;
		rough = mix(rough, 0.32, wet * 0.7);
		spec = mix(spec, 0.44, wet * 0.6);
	}

	ALBEDO = col;
	EMISSION = emit;
	ROUGHNESS = rough;
	SPECULAR = spec;
	FOG = anka_fc_fog((INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz, length(VERTEX));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);
}
