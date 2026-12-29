// Gravel beside a road: streets/roadside.gd. It lies close at the asphalt and thins out, grain by grain, to the ground beyond.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D gravel : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform bool pictured = false;
uniform vec3 tone = vec3(1.0);
uniform float metres = 2.0;

void fragment() {
	// Coarse lumps and fine grains decide together where it ends: a ragged rim near by, an even one far off.
	float lump = texture(grain, UV / 3.1).r * 0.6 + texture(grain, UV * 2.3).r * 0.4;
	if (COLOR.a + (lump - 0.5) * 0.9 < 0.5) discard;
	ALBEDO = tone * (pictured ? texture(gravel, UV / metres).rgb : vec3(0.75 + 0.5 * texture(grain, UV * 1.7).r));
	ROUGHNESS = 0.95;
}
