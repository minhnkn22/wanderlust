shader_type spatial;
// The glass of a row house and what is behind it, by tools/houses/terrace.py: one quad a window, one draw for a street.
//
// UV      metres across the window and up
// UV2     its size in metres
// COLOR   r: a seed. g: 1 where a lamp burns after dark. b: 0 a sash of two panes, 0.5 a shop or a parlour, 1 the glass of a door
//
// Behind the pane hang curtains, a blind or slats, each by the window's own dice, 12 cm in, and behind them is a room of the
// window's width. Nothing of it is a picture. The glass mirrors the sky it is told of, or the street where it looks down.
#include "pane.gdshaderinc"

// What the sky sends from overhead and from low down, and what the street across sends, in the scene's own units.
uniform vec3 sky_top = vec3(0.25, 0.42, 0.8);
uniform vec3 sky_low = vec3(0.75, 0.82, 0.9);
uniform vec3 street = vec3(0.14, 0.135, 0.13);
// 1 by day, 0 at night. `lamps` is how brightly lit rooms show, 0 by day.
uniform float day_share = 1.0;
uniform float lamps = 0.0;
uniform vec3 lamp_colour : source_color = vec3(1.0, 0.8, 0.52);

// One seed per window. A subpixel change to the seed reshuffles the blinds.
varying flat vec4 dice;
varying vec3 world_normal;

float hash(float n) {
	return fract(sin(n * 127.1 + 311.7) * 43758.5453);
}

void vertex() {
	dice = COLOR;
	vec3 level = cross(vec3(0.0, 1.0, 0.0), NORMAL);
	TANGENT = length(level) > 0.01 ? normalize(level) : vec3(1.0, 0.0, 0.0);
	BINORMAL = normalize(cross(NORMAL, TANGENT));
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	float seed = dice.r;
	bool lit = dice.g > 0.5;
	float kind = dice.b;
	vec2 size = UV2;
	// The ray of sight in the window's own frame: x to the right, y up, z out of the room.
	vec3 ray = vec3(dot(VIEW, TANGENT), dot(VIEW, BINORMAL), dot(VIEW, NORMAL));
	vec2 slide = ray.xy / max(ray.z, 0.08);
	float h1 = hash(seed * 61.0 + 1.0), h2 = hash(seed * 61.0 + 2.0), h3 = hash(seed * 61.0 + 3.0), h4 = hash(seed * 61.0 + 4.0), h5 = hash(seed * 61.0 + 5.0);

	// The room: a back wall some metres in, side walls, a ceiling. By day it gets a little of the sky, after dark its lamp.
	float deep = kind > 0.25 && kind < 0.75 ? 5.0 : 3.2;
	vec2 far = UV - slide * deep;
	vec3 wall_tone = mix(vec3(0.62, 0.58, 0.5), vec3(0.5, 0.56, 0.6), h5);
	float into = clamp(min(min(far.x + 0.6, size.x + 0.6 - far.x), min(far.y + 0.9, size.y + 0.5 - far.y)) * 2.0, 0.0, 1.0);
	// Past its side walls or ceiling the ray has met them nearer to the glass: they are in more light.
	// A room gets a few hundredths of the day outside: seen from the street it is dark, darkest at its back.
	vec3 room = wall_tone * mix(0.11, 0.035, into);
	bool shop = kind > 0.25 && kind < 0.75;
	// What stands in it: shelves across a shop, the dark shapes of furniture along the floor of a home.
	float things = 1.0;
	if (shop) {
		things = mix(0.72, 1.0, step(0.32, fract(far.y / 0.42)) * step(far.y, size.y * 0.62)) * mix(0.7, 1.0, step(0.06, fract(far.x / 1.1 + h1)));
		things *= 0.8 + 0.4 * hash(floor(far.x / 0.55) + floor(far.y / 0.42) * 13.0 + seed * 7.0);
	} else {
		things = mix(0.45, 1.0, smoothstep(0.0, 0.25, far.y - size.y * (0.1 + 0.35 * hash(floor(far.x * 1.7) + seed * 31.0))));
	}
	room *= things;
	float glow = 0.0;
	if (lit) {
		// A lamp somewhere under the ceiling, brightest on the wall beside it; a shop has a row of them.
		vec2 lamp_at = vec2(size.x * (0.25 + 0.5 * h4), size.y * 0.85);
		glow = shop ? 0.55 + 0.45 * smoothstep(0.0, size.y, far.y) : 0.3 + 0.9 * exp(-length(far - lamp_at) * 0.9);
		glow *= mix(1.0, 0.7, into) * things;
	}

	// What hangs in the window.
	vec2 at = UV - slide * 0.12;
	bool inside = at.x > 0.0 && at.x < size.x && at.y > 0.0 && at.y < size.y;
	vec3 cloth = vec3(0.0);
	float cover = 0.0;
	float thin = 0.0;      // how much light a cloth lets through from a lit room
	if (inside && kind < 0.25) {
		vec3 tone = h5 < 0.45 ? vec3(0.86, 0.85, 0.8) : (h5 < 0.7 ? vec3(0.83, 0.76, 0.6) : (h5 < 0.85 ? vec3(0.62, 0.6, 0.58) : vec3(0.72, 0.52, 0.47)));
		if (h3 < 0.3) {
			// A blind let down from the top.
			float down = size.y * (1.0 - (0.2 + 0.6 * h4));
			if (at.y > down) {
				cover = 1.0;
				cloth = vec3(0.86, 0.83, 0.74) * (0.9 + 0.1 * smoothstep(0.0, 0.05, at.y - down));
				thin = 0.5;
			}
		} else if (h3 < 0.45) {
			// Slats, turned so that one sees between them from below.
			float s = fract(at.y / 0.03);
			cover = smoothstep(0.25, 0.4, s);
			cloth = vec3(0.8, 0.79, 0.75) * (0.7 + 0.3 * s);
			thin = 0.15;
		} else if (h3 < 0.9) {
			// A curtain at each side, drawn as far as whoever lives there likes, and sometimes a thin one over all of it.
			float left = size.x * (0.14 + 0.3 * h1), right = size.x * (0.14 + 0.3 * h2);
			float edge = min(at.x - left, size.x - right - at.x);
			if (edge < 0.0) {
				cover = 1.0;
				float fold = sin(at.x * 70.0 + 2.5 * sin(at.y * 2.3 + seed * 9.0));
				cloth = tone * (0.66 + 0.18 * fold);
				thin = 0.3;
			} else if (h4 < 0.4) {
				cover = 0.75;
				cloth = vec3(0.9, 0.9, 0.87) * (0.85 + 0.1 * sin(at.x * 45.0));
				thin = 0.8;
			}
		}
	}
	float facing = clamp(ray.z, 0.0, 1.0);
	// Most lamps are warm, some rooms have a cold tube or a screen.
	vec3 lamp_light = mix(lamp_colour, vec3(0.82, 0.9, 1.0), step(0.82, h2) * 0.7) * lamps * glow * (0.6 + 0.8 * h1);
	vec3 through = mix(room, cloth, cover);
	// Light behind: on the room's walls, and through cloth.
	vec3 shine = lit ? mix(wall_tone * lamp_light, cloth * lamp_light * thin * 1.6, cover) : vec3(0.0);

	// The mirror: each pane a little off true, the sky by how high the mirrored ray looks, the street below the roofs.
	float pane = floor(UV.y / size.y * (kind < 0.25 ? 2.0 : 1.0)) + floor(UV.x / max(size.x, 0.01) * (kind > 0.25 && kind < 0.75 ? 3.0 : 1.0)) * 7.0;
	vec3 n = anka_pane_normal(NORMAL, TANGENT, BINORMAL, UV - size * 0.5, fract(seed * 13.0 + pane * 0.37));
	vec3 mirrored = reflect(-VIEW, n);
	float up = (INV_VIEW_MATRIX * vec4(mirrored, 0.0)).y;
	vec3 mirror = mix(street * day_share, mix(sky_low, sky_top, clamp(up * 1.6, 0.0, 1.0)), smoothstep(-0.02, 0.12, up));
	float f = 1.0 - facing;
	float fresnel = 0.08 + 0.92 * f * f * f * f * f;

	// What is behind the glass is lit as any wall is, less what the glass turns back.
	ALBEDO = through * (1.0 - fresnel);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = mirror * fresnel + shine * (1.0 - fresnel);
}
