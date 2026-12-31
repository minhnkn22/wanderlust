shader_type spatial;
render_mode cull_back;
// Simple filled windows for measured envelopes. UV runs down from the eaves. UV2 carries
// the pitch of the bays and the occupied height. Foundations exposed by a slope stay solid.
#include "../lighting/air.gdshaderinc"
#include "../weather/wet.gdshaderinc"
#include "profile_windows.gdshaderinc"
uniform vec4 albedo : source_color = vec4(1.0);
uniform sampler2D cladding : source_color, filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform vec2 repeats = vec2(0.5);
varying vec3 place;
varying vec3 facing;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec2 pitch = vec2(UV2.x, UV2.y / max(1.0, round(UV2.y / 3.1)));
	vec2 across = UV / pitch;
	vec2 panes = abs(fract(across) - 0.5) * pitch;
	float pixel = max(length(fwidth(UV)) * 0.45, 0.001);
	float clear = (1.0 - smoothstep(1.0, 3.0, pixel)) * step(UV.y, UV2.y);
	vec2 frame = panes - min(vec2(0.84, 0.71), 0.33 * pitch);
	float edge = max(frame.x, frame.y);
	float outline = (1.0 - smoothstep(0.05 - pixel, 0.05 + pixel, edge)) * clear;
	float light = (1.0 - smoothstep(-0.05 - pixel, -0.05 + pixel, edge)) * clear;
	light *= smoothstep(0.024 - pixel, 0.024 + pixel, panes.x);
	vec3 wall = texture(cladding, UV * repeats).rgb * albedo.rgb;
	float tint = COLOR.r;
	wall *= mix(vec3(0.73, 0.83, 0.88), vec3(1.37, 1.26, 1.08), tint);
	wall *= 0.64 + 0.36 * smoothstep(0.0, 0.35, UV.y);
	vec3 base = mix(wall, vec3(0.40, 0.36, 0.30), outline);
	float shade = anka_wet_dice(floor(across) + tint * 19.0);
	vec3 glass = mix(vec3(0.017, 0.035, 0.049), vec3(0.092, 0.154, 0.19), shade);
	base = mix(base, glass, light);
	float rough = mix(0.83, 0.19, light);
	float shine = mix(0.27, 0.7, light);
	anka_wet_look(anka_wet_water(place, normalize(facing), 0.0), base, rough, shine);
	ALBEDO = base;
	ROUGHNESS = rough;
	SPECULAR = shine;
	EMISSION = anka_window_glow(floor(across), COLOR.rg, facing.xz, false, light);
	FOG = anka_air(place, CAMERA_POSITION_WORLD);
}
