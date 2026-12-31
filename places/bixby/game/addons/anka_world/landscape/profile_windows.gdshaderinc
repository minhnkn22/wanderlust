#include "../lighting/window_tones.gdshaderinc"

// A visual estimate for surveyed shells. Actual interiors set their own lights.
uniform float window_light = 0.0;

vec3 anka_window_glow(vec2 cell, vec2 wall, vec2 facing, bool shop, float glass) {
	float dusk = 1.0 - smoothstep(-0.10, 0.13, anka_sun_dir.y);
	if (window_light <= 0.0 || dusk <= 0.0 || glass <= 0.0) return vec3(0.0);
	// Use the building's own columns, tint and face. Translating the survey
	// origin or drawing the section again must not change the occupied rooms.
	vec2 key = cell + round(wall * 128.0) + round(facing * 8.0);
	float roll = anka_wet_dice(key + vec2(8.91, 1.63));
	float chance = (shop ? 0.70 : 0.36) * dusk;
	float on = 1.0 - smoothstep(chance - 0.03, chance + 0.03, roll);
	float lamp = anka_wet_dice(key.yx + vec2(3.75, 29.1));
	float level = anka_wet_dice(key + vec2(17.1, 5.18));
	vec3 tint = anka_window_tone(lamp < 0.54 ? 0 : (lamp < 0.89 ? 1 : 2), 1.0);
	return tint * (on * dusk * glass * (0.24 + level * level * 0.75) * window_light);
}
