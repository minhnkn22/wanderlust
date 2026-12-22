shader_type spatial;
render_mode cull_disabled;
// The rendered walls of the baked buildings. The same scanned stucco and
// world triplanar frame as before, standing in the environment field, with
// the architecture module's joints, runoff and splash laid over it from
// each block's own coordinates (godot/architecture.mjs). Dark trim keeps
// its paint and takes dust only.
#include "res://addons/anka_world/environment/field.gdshaderinc"
#include "res://addons/anka_world/architecture/wall.gdshaderinc"

uniform sampler2D texture_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2D texture_normal : hint_roughness_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 albedo : source_color = vec4(1.0);
uniform float normal_scale = 0.55;
uniform float roughness = 0.84;
uniform vec3 uv1_scale = vec3(0.28);
// Longest panel along a wall and the storey height, metres.
uniform vec2 joint_spacing = vec2(3.6, 3.21);
uniform float joint_width = 0.012;
uniform float runoff = 0.5;
uniform float foot = 0.45;
uniform float mottle = 0.06;
uniform float rain = 0.0;

varying vec3 anka_place;
varying vec3 tri_at;
varying vec3 tri_weight;
varying vec4 block;
varying vec2 seeds;

vec4 triplanar(sampler2D map, vec3 weight, vec3 at) {
	vec4 c = texture(map, at.xy) * weight.z;
	c += texture(map, at.xz) * weight.y;
	c += texture(map, at.zy * vec2(-1.0, 1.0)) * weight.x;
	return c;
}

void vertex() {
	anka_place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	block = CUSTOM0;
	seeds = UV;
	vec3 normal = MODEL_NORMAL_MATRIX * NORMAL;
	TANGENT = vec3(0.0, 0.0, -1.0) * abs(normal.x);
	TANGENT += vec3(1.0, 0.0, 0.0) * abs(normal.y);
	TANGENT += vec3(1.0, 0.0, 0.0) * abs(normal.z);
	TANGENT = inverse(MODEL_NORMAL_MATRIX) * normalize(TANGENT);
	BINORMAL = vec3(0.0, 1.0, 0.0) * abs(normal.x);
	BINORMAL += vec3(0.0, 0.0, -1.0) * abs(normal.y);
	BINORMAL += vec3(0.0, 1.0, 0.0) * abs(normal.z);
	BINORMAL = inverse(MODEL_NORMAL_MATRIX) * normalize(BINORMAL);
	tri_weight = abs(normal);
	tri_weight /= dot(tri_weight, vec3(1.0));
	tri_at = anka_place * uv1_scale;
	tri_at *= vec3(1.0, -1.0, 1.0);
}

void fragment() {
	vec3 world_normal = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	vec3 paint = COLOR.rgb;
	float light_paint = smoothstep(0.1, 0.24, dot(paint, vec3(0.2126, 0.7152, 0.0722)));
	vec3 scan = triplanar(texture_albedo, tri_weight, tri_at).rgb;
	// Trowelled patches and repaints: a slow change of tone over metres.
	float patch_tone = anka_wall_noise(anka_place.xz * 0.37 + anka_place.y * 0.21 + seeds.y * 31.0);
	float tone = 1.0 + mottle * light_paint * (patch_tone - 0.5) * 2.0 + 0.035 * (seeds.y - 0.5) * light_paint;
	vec3 colour = albedo.rgb * scan * paint * tone;

	float upright = 1.0 - smoothstep(0.35, 0.7, abs(world_normal.y));
	float wall = upright * step(0.0, block.w) * step(0.001, block.z);
	float joint = anka_wall_joints(block, joint_spacing, joint_width) * wall * light_paint;
	float streak = anka_wall_runoff(block, seeds.x) * wall * light_paint * runoff;
	// A foot on the ground, or on the deck a tall block stands on.
	vec4 field = anka_field(anka_place);
	float over_ground = anka_place.y - field.w;
	float over_deck = block.w > 1.8 ? block.y : 99.0;
	float splash = anka_wall_foot(min(over_ground, over_deck), block.x + anka_place.x * 0.31, seeds.x, foot) * upright;
	splash *= mix(0.55, 1.0, light_paint);

	colour = mix(colour, colour * vec3(0.5, 0.47, 0.42), streak * 0.62);
	colour = mix(colour, mix(colour * 0.6, vec3(0.29, 0.24, 0.18), 0.45), splash * 0.5);
	colour *= 1.0 - 0.55 * joint;
	// Rain wets what the sky can reach and leaves sheltered walls dry.
	vec2 light = anka_field_surface(anka_place, world_normal);
	float wet = rain * smoothstep(0.25, 0.8, light.x) * mix(0.35, 1.0, upright);
	colour *= 1.0 - 0.2 * wet * light_paint;

	ALBEDO = colour;
	METALLIC = 0.0;
	SPECULAR = 0.5;
	ROUGHNESS = mix(0.5, roughness, light_paint) - 0.25 * wet + 0.08 * splash;
	NORMAL_MAP = triplanar(texture_normal, tri_weight, tri_at).rgb;
	NORMAL_MAP_DEPTH = normal_scale * mix(0.35, 1.0, light_paint);
	vec2 cover = anka_field_occlusion(light.x, light.y);
	AO = cover.x * (1.0 - 0.45 * joint);
	AO_LIGHT_AFFECT = cover.y;
}
