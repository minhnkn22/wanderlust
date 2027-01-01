shader_type spatial;
render_mode cull_disabled, depth_draw_never;
#include "bars.gdshaderinc"
// All bars and rails of one bay on one pane through their middles, out of Grounds.pane_of_bars(). A bar thinner than a pixel, drawn as steel, is hit by some lines of the picture and missed by
// others: it breaks into dashes, and they crawl when the eye moves. Here each pixel gets the share of it that square bars cover, seen from where the eye is: their front and the side
// that turns to it, each in its own light.
// UV: metres from the middle of the bay and up. UV2: from bar to bar, and their thickness. CUSTOM0: heights of the lower and the upper rail and of the bars' top, and half the bay.
// CUSTOM1: a third rail, below zero for none. How much higher the bars stand at the free end of a gate's leaf, with a rail on them, 0 for a level top without. How far from the middle there are bars, and rails.
const float RAIL_HIGH = 0.04, RAIL_DEEP = 0.03;
// Light that is thrown from the screen takes some of the sky from thin steel. A clear pane has none of it: how strong it is, 0 to 1, so that both look the same.
uniform float thrown = 0.0;
varying vec3 at;
varying flat float dice;
varying flat vec4 rails;
varying flat vec4 leaf;
varying flat vec3 from;
varying flat mat4 model;
// How much of what is seen here looks along the fence, up or down, and across it, and which way each of them looks.
varying vec3 shares;
varying vec3 sides;
varying mat3 axes;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	dice = anka_bar_dice(MODEL_MATRIX);
	rails = CUSTOM0;
	leaf = CUSTOM1;
	model = MODEL_MATRIX;
	from = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz;
	// While all bars of the bay are near, there is no pane.
	if (!anka_bar_far(MODEL_MATRIX, CUSTOM0.w, UV2.y, CAMERA_POSITION_WORLD, PROJECTION_MATRIX, VIEWPORT_SIZE) && !anka_bar_far(MODEL_MATRIX, -CUSTOM0.w, UV2.y, CAMERA_POSITION_WORLD, PROJECTION_MATRIX, VIEWPORT_SIZE)) VERTEX = vec3(0.0);
}

// How much of all bars lies left of x, in metres. `half_`: half of what one covers.
float before(float x, float every, float half_) {
	float u = x / every;
	return floor(u) * 2.0 * half_ + clamp((fract(u) - 0.5) * every + half_, 0.0, 2.0 * half_);
}

float covered(float x, float wide, float every, float half_) {
	half_ = min(half_, every * 0.5);
	return mix((before(x + wide * 0.5, every, half_) - before(x - wide * 0.5, every, half_)) / wide, 2.0 * half_ / every, smoothstep(0.7, 1.4, wide / every));
}

float band(float y, float wide, float middle, float half_) {
	return clamp((min(y + wide * 0.5, middle + half_) - max(y - wide * 0.5, middle - half_)) / wide, 0.0, 1.0);
}

void fragment() {
	float every = UV2.x, thick = UV2.y, half_ = thick * 0.5;
	vec3 to = from - vec3(UV, 0.0);
	vec2 lean = to.xy / max(abs(to.z), 0.001);
	vec2 wide = max(abs(dFdx(UV)) + abs(dFdy(UV)), vec2(1e-5));
	sides = sign(to);
	// Bars. Seen from the side, the one before hides what lies behind it, but never its front.
	float x = UV.x + rails.w;
	float own = (floor(x / every) + 0.5) * every - rails.w;
	float u = clamp(UV.x / max(leaf.w * 2.0, 0.01) + 0.5, 0.0, 1.0), top = rails.z + leaf.y * u * (2.0 - u);
	float bars = 0.0, front = 0.0;
	if (abs(UV.x) < leaf.z && anka_bar_far(model, own, thick, CAMERA_POSITION_WORLD, PROJECTION_MATRIX, VIEWPORT_SIZE)) {
		float ends = clamp((top - UV.y) / wide.y + 0.5, 0.0, 1.0);
		front = covered(x + lean.x * half_, wide.x, every, half_) * ends;
		bars = max(covered(x, wide.x, every, half_ * (1.0 + abs(lean.x))) * ends, front);
	}
	// Rails.
	float rail = 0.0, face = 0.0;
	if (abs(UV.x) < leaf.w && anka_bar_far(model, UV.x, RAIL_HIGH, CAMERA_POSITION_WORLD, PROJECTION_MATRIX, VIEWPORT_SIZE)) {
		vec4 heights = vec4(rails.xy, leaf.x, leaf.y > 0.0 ? top : -1.0);
		for (int i = 0; i < 4; i++) {
			if (heights[i] < 0.0) continue;
			rail += band(UV.y, wide.y, heights[i], (RAIL_HIGH + RAIL_DEEP * abs(lean.y)) * 0.5);
			face += band(UV.y + lean.y * RAIL_DEEP * 0.5, wide.y, heights[i], RAIL_HIGH * 0.5);
		}
		rail = min(rail, 1.0);
		face = min(face, rail);
	}
	float left = 1.0 - rail;
	shares = vec3((bars - front) * left, rail - face, face + front * left);
	float all = shares.x + shares.y + shares.z;
	if (all < 0.004) discard;
	shares /= all;
	ALPHA = min(all, 1.0);
	axes = mat3(normalize((VIEW_MATRIX * vec4(model[0].xyz, 0.0)).xyz) * sides.x, normalize((VIEW_MATRIX * vec4(model[1].xyz, 0.0)).xyz) * sides.y, normalize((VIEW_MATRIX * vec4(model[2].xyz, 0.0)).xyz) * sides.z);
	NORMAL = normalize(axes * shares);
	// The bars stand before and behind the pane and throw shadows. A little before them there is none of their own.
	LIGHT_VERTEX = VERTEX + axes[2] * 0.04;
	AO = anka_field_surface(at, (INV_VIEW_MATRIX * vec4(axes[2], 0.0)).xyz).x * (1.0 - 0.24 * thrown * all * all);
	float low = anka_bar_low(at.y);
	ALBEDO = anka_bar_paint(COLOR.rgb, dice, shares.y * step(0.0, sides.y), low);
	ROUGHNESS = clamp(COLOR.a + 0.15 * low, 0.2, 1.0);
	EMISSION = ALBEDO * anka_lamplight(at, CAMERA_POSITION_WORLD);
}

// The engine's own light, for each of the three faces.
void light() {
	vec3 h = normalize(VIEW + LIGHT);
	float lh = clamp(dot(LIGHT, h), 0.0, 1.0), more = 2.0 * lh * lh * ROUGHNESS - 0.5, a = ROUGHNESS * ROUGHNESS, a2 = a * a;
	float back = 0.04 + 0.96 * pow(1.0 - lh, 5.0);
	float dull = 0.0, shine = 0.0;
	for (int i = 0; i < 3; i++) {
		float nl = dot(axes[i], LIGHT);
		if (nl <= 0.0 || shares[i] <= 0.0) continue;
		float nv = max(dot(axes[i], VIEW), 0.0001), nh = clamp(dot(axes[i], h), 0.0, 1.0), d = (nh * a2 - nh) * nh + 1.0;
		dull += shares[i] * nl * (1.0 + more * pow(1.0 - nv, 5.0)) * (1.0 + more * pow(1.0 - nl, 5.0)) / PI;
		shine += shares[i] * nl * a2 / (PI * d * d) * 0.5 / mix(2.0 * nl * nv, nl + nv, a) * back;
	}
	DIFFUSE_LIGHT += dull * ATTENUATION * LIGHT_COLOR;
	SPECULAR_LIGHT += shine * ATTENUATION * LIGHT_COLOR * SPECULAR_AMOUNT;
}
