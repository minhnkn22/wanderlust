shader_type spatial;
render_mode cull_disabled;
// Paint, planks, glass, lamps, signs, flag and palms of Malibu Pier in one material, so that each piece of the pier is one draw.
// CUSTOM0 is the paint, as the root of its light, with the kind of surface in its last byte. CUSTOM1 is the normal. After src/pierKit.js.
#include "res://addons/anka_world/lighting/air.gdshaderinc"
#include "res://addons/anka_world/weather/wet.gdshaderinc"

uniform sampler2D planks : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D signs : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// From the scan, oak indoors, to what the deck gives back in photographs: godot/regions/malibu_waterfront.json.
uniform vec3 plank_gain = vec3(3.08, 1.97, 1.51);
uniform vec3 plank_mean = vec3(0.2, 0.12, 0.08);
uniform float night = 0.0;
uniform float sea = -1000.0; // the level of still water, in the scene's own height

const int PAINT = 0;
const int DECK = 1;
const int GLASS = 2;
const int LAMP = 3;
const int SIGN = 4;
const int FLAG = 5;
const int LEAF = 6;
const int BARK = 7;

varying flat int what;
varying vec3 paint;
varying vec3 place;
varying vec3 local;
varying vec3 facing;
varying vec2 wood;

void vertex() {
	what = int(CUSTOM0.a * 255.0 + 0.5) / 32;
	paint = CUSTOM0.rgb * CUSTOM0.rgb;
	NORMAL = normalize(CUSTOM1.xyz);
	if (what == FLAG) {
		// From the hoist, at the right edge of its picture, out along the wind.
		float u = 1.0 - (UV.x * 1024.0 - 0.5) / 255.0;
		float gust = 1.65 * (0.23 + 0.044 * cos(TIME * 1.8));
		float phase = u * 8.7 - UV.y * 4.0 - TIME * 5.38;
		VERTEX += vec3(-2.31 * u, -u * (0.232 + 0.097 * sin(phase)), u * (0.71 + gust * sin(phase)));
		NORMAL = normalize(vec3(0.71 + gust * (sin(phase) + 8.7 * u * cos(phase)), 0.0, 2.31));
	}
	// Palms are a metre high here: the tip of a frond gives a hand's breadth.
	if (what == LEAF) VERTEX.xz += 0.05 * length(VERTEX.xz) * vec2(sin(TIME * 1.7 + MODEL_MATRIX[3].x), cos(TIME * 1.3 + MODEL_MATRIX[3].z));
	local = VERTEX;
	vec3 side = abs(NORMAL);
	float along = side.x > side.z ? VERTEX.z : VERTEX.x;
	wood = (side.y < 0.75 ? vec2(VERTEX.y, along) : VERTEX.xz) * vec2(0.813, 0.467);
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	facing = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
	vec3 base = paint;
	vec3 glow = vec3(0.0);
	float rough = 0.8;
	float shine = 0.35;
	vec3 out_ = normalize(facing);
	// Every picture is asked outside of the branches, where a neighbour's kind cannot spoil its mipmap.
	vec2 grain = what == DECK ? UV : wood;
	vec3 scan = texture(planks, grain).rgb;
	vec3 sheet = texture(signs, UV).rgb;
	float step_ = fwidth(local.y) * 5.0;
	if (what == PAINT) {
		float h = local.y;
		float pale = smoothstep(0.35, 0.72, paint.b);
		float upright = 1.0 - smoothstep(0.3, 0.6, abs(out_.y));
		// Shiplap five to the metre on the pale walls, gone before it can shimmer.
		float lap = 1.0 - smoothstep(0.04, 0.07 + step_, abs(fract(h * 5.0) - 0.5));
		base *= 1.0 - 0.22 * lap * (1.0 - smoothstep(0.04, 0.35, step_)) * step(1.21, h) * pale * upright;
		base *= 0.853 + min(0.264, scan.r * 1.58);
		base *= 0.62 + 0.38 * smoothstep(0.0, 0.32, abs(h - 4.87)); // under the eaves and the gallery
		glow = base * night * vec3(0.15, 0.084, 0.037) * exp(-0.39 * (h - 1.95) * (h - 1.95)) * step(-0.4, h);
		// Piles: dark where the swell keeps them wet, with a pale belt of barnacles above still water.
		float tide = place.y - sea;
		float under = step(h, -0.55);
		float speck = anka_wet_noise(vec2(place.x * 9.0 + place.z * 7.0, place.y * 15.0));
		base = mix(base, vec3(0.022, 0.026, 0.016), under * (1.0 - smoothstep(0.9, 1.9, tide + speck * 0.5)) * 0.85);
		base = mix(base, vec3(0.23, 0.22, 0.18), under * smoothstep(0.35, 0.7, speck) * smoothstep(0.0, 0.5, tide) * (1.0 - smoothstep(0.7, 1.5, tide)) * 0.55);
		rough = mix(rough, 0.42, under * (1.0 - smoothstep(0.9, 1.6, tide)));
	} else if (what == DECK) {
		base *= UV.x < 0.0 ? plank_mean : scan * plank_gain;
		rough = 0.88;
		shine = 0.25;
	} else if (what == GLASS) {
		float room = anka_wet_dice(floor(local.xz * 0.5) + 3.0);
		base = mix(vec3(0.02, 0.034, 0.042), vec3(0.075, 0.11, 0.125), room);
		glow = vec3(1.0, 0.62, 0.27) * night * (0.35 + 0.75 * room) * (1.0 - 0.45 * smoothstep(1.0, 3.2, mod(local.y, 4.4)));
		rough = 0.14;
		shine = 0.62;
	} else if (what == LAMP) {
		glow = paint * vec3(1.0, 0.82, 0.55) * (0.12 + 3.4 * night);
		rough = 0.4;
	} else if (what == SIGN) {
		base = sheet;
		// Enamel that its own bulbs light after dark, the letters most.
		glow = sheet * (0.05 + night * (0.32 + 1.37 * smoothstep(0.3, 0.72, sheet.r))) * vec3(0.77, 0.945, 1.0);
		rough = 0.45;
	} else if (what == FLAG) {
		base = sheet;
		rough = 0.9;
		glow = sheet * 0.06 * (1.0 - night);
	} else if (what == LEAF) {
		rough = 0.62;
	} else {
		base *= 0.78 + 0.3 * anka_wet_noise(vec2(place.x * 3.0 + place.z * 5.0, place.y * 11.0));
		rough = 0.95;
	}
	vec2 water = anka_wet_water(place, out_, scan.r * 4.0);
	anka_wet_look(vec2(water.x, what == DECK ? water.y : 0.0), base, rough, shine);
	ALBEDO = base;
	EMISSION = glow;
	ROUGHNESS = rough;
	SPECULAR = shine;
	FOG = anka_air(place, CAMERA_POSITION_WORLD);
}
