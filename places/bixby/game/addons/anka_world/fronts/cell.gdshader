shader_type spatial;
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;
// A cell of a front as geometry. Vertices are shares of the cell's size plus metres: see cells.gd.
#include "front.gdshaderinc"
#include "../lamplight.gdshaderinc"

// A card keeps room for the longest way through a program in every pixel that runs it, and the rooms behind glass are far longer than paint. With `Fronts.apart` walls
// and panes are surfaces of their own, and each program leaves out what the other one draws.
#ifdef ANKA_WALLS
#define HAS_PANES false
#else
#define HAS_PANES true
#endif
#ifdef ANKA_PANES
#define HAS_WALLS false
#else
#define HAS_WALLS true
#endif

varying vec3 v_cell;          // where in the cell, metres
varying vec3 v_size;
varying flat ivec3 v_what;    // slot, palette, kind
varying flat float v_seed;
varying vec2 v_along;         // metres along the wall and up
varying vec3 v_world;
varying flat int v_beside;      // which shop of its row this is
varying flat ivec2 v_near;     // the word of what stands beside this cell, and 1 where it throws no shadow of its own
varying float v_sunny;
varying vec3 v_hung;
varying flat vec3 v_right;      // along the wall, in the world. In a fragment MODEL_MATRIX lacks the instance's turn

void vertex() {
	vec3 size = INSTANCE_CUSTOM.xyz;
	int what = int(CUSTOM0.w + 0.5), option = what / 32;
	int kind = int(COLOR.r + 0.5);
	vec4 last = texelFetch(anka_front_kinds, ivec2(7, kind), 0);
	v_seed = INSTANCE_CUSTOM.w;
	v_what = ivec3(what - option * 32, int(COLOR.g + 0.5), kind);
	VERTEX += CUSTOM0.xyz * size;
	v_cell = VERTEX;
	v_size = size;
	vec3 along = normalize(MODEL_MATRIX[0].xyz);
	v_world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_along = vec2(dot(v_world - vec3(anka_front_zero.x, 0.0, anka_front_zero.y), along), v_world.y);
	v_near = ivec2(int(COLOR.a + 0.5), 0);
	v_beside = int(floor(dot(MODEL_MATRIX[3].xyz - vec3(anka_front_zero.x, 0.0, anka_front_zero.y), along) / max(size.x, 0.1) + 0.5));
	if (last.z < 0.5) {
		// Cells far from the eye are drawn by the shell.
		vec3 foot = (MODEL_MATRIX * vec4(size.x * 0.5, 0.0, 0.0, 1.0)).xyz;
		float away = distance(foot.xz, MAIN_CAM_INV_VIEW_MATRIX[3].xz);
		v_near.y = int(away > anka_front_shade);
		bool gone = away > (IN_SHADOW_PASS ? min(anka_front_near, anka_front_shade) : anka_front_near);
		gone = gone || (option == 1 && anka_dice(vec2(v_seed * 771.0, 4.0)) > last.y);
		if (option > 1) gone = gone || !anka_added(kind, option, v_seed);
		if (gone) VERTEX = vec3(0.0);
	}
	v_right = normalize(MODEL_MATRIX[0].xyz);
	COLOR = vec4(1.0);
}

void fragment() {
#ifdef ANKA_HOLES
	if (anka_hole(v_world)) discard;
#endif
	int slot = v_what.x, palette = v_what.y;
	v_sunny = 1.0;
	vec3 hung = vec3(0.0);
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec3 n = NORMAL;
	float level = abs(dot(n, up));
	vec3 own = v_world - vec3(anka_front_zero.x, 0.0, anka_front_zero.y);
	vec2 m = level > 0.75 ? own.xz : vec2(dot(own, normalize(cross((INV_VIEW_MATRIX * vec4(up, 0.0)).xyz, (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz) + vec3(1e-5))), v_world.y);
	float pixel = max(length(dFdx(v_world)), length(dFdy(v_world)));
	vec3 wall_right = normalize(v_right), wall_out = cross(wall_right, vec3(0.0, 1.0, 0.0));
	vec3 sun = vec3(dot(anka_front_sun, wall_right), anka_front_sun.y, dot(anka_front_sun, wall_out));
	vec2 pixels = vec2(fwidth(v_cell.x), fwidth(v_cell.y));
	vec4 t0 = texelFetch(anka_front_kinds, ivec2(0, v_what.z), 0), t4 = texelFetch(anka_front_kinds, ivec2(4, v_what.z), 0), t1 = texelFetch(anka_front_kinds, ivec2(1, v_what.z), 0), t6 = texelFetch(anka_front_kinds, ivec2(6, v_what.z), 0), t7 = texelFetch(anka_front_kinds, ivec2(7, v_what.z), 0);
	// A shutter that is up shows the shop behind it, without a pane.
	bool rolled = HAS_PANES && slot == 8 && t4.x > 1.5 && t4.x < 2.5 && t4.w > 7.0 && v_cell.z < -0.02 && anka_dice(vec2(v_seed * 431.0, 6.0)) < anka_front_open;
	if (rolled && abs(dot(n, normalize((VIEW_MATRIX * vec4(v_right, 0.0)).xyz))) < 0.5 && level < 0.5) {
		vec3 T = normalize((VIEW_MATRIX * vec4(v_right, 0.0)).xyz);
		vec3 d = vec3(-dot(VIEW, T), -dot(VIEW, up), dot(VIEW, n));
		// The curtain hangs rolled up under the lintel.
		float under = v_size.y - t0.w - v_cell.y;
		vec4 t9 = texelFetch(anka_front_kinds, ivec2(9, v_what.z), 0);
		if (under < 0.28) {
			AnkaPaint p = anka_paint(8, palette, m, pixel);
			ALBEDO = p.color * (0.55 + 0.45 * fract(under / 0.07));
			ROUGHNESS = p.rough;
		} else {
			ALBEDO = vec3(0.0);
			SPECULAR = 0.0;
			ROUGHNESS = 1.0;
			EMISSION = anka_shop(v_cell.xy, d, vec3(v_size.xy, t4.w), v_seed, max(anka_front_lit * t6.z, 0.0) + step(0.02, anka_front_lit) * 0.6, t9.w, pixel, v_beside) * mix(1.25, 0.6, smoothstep(0.02, 0.3, anka_front_lit));
		}
	} else if (HAS_WALLS && slot == 18) {
		ALBEDO = vec3(0.70, 0.70, 0.68);
		vec2 c = v_cell.xy - vec2(t0.x + 0.12, 0.0);
		// The fan's grille, wherever the unit hangs.
		if (n.z > 0.5 || abs(dot(n, up)) < 0.2) {
			float around = length(vec2(c.x - 0.32, fract((v_cell.y - (t0.z > 0.3 ? max(t0.z - 0.85, 0.25) : t0.z + 0.08)) / 0.6) * 0.6 - 0.28));
			ALBEDO *= mix(1.0, 0.25 + 0.35 * step(0.5, fract(around * 28.0)), step(around, 0.23));
		}
		ROUGHNESS = 0.45;
	} else if (HAS_WALLS && slot == 27) {
		// An awning: stripes of the shop's own colour and white, with a scalloped edge that the light comes through.
		float stripe = step(0.5, fract(v_cell.x / 0.42)), dice = anka_dice(vec2(v_seed * 733.0, 4.0));
		vec3 own = texelFetch(anka_front_paint, ivec2(1, palette), 0).rgb;
		vec3 c = mix(dice < 0.4 ? own : (dice < 0.6 ? vec3(0.30, 0.03, 0.03) : (dice < 0.8 ? vec3(0.03, 0.12, 0.07) : vec3(0.05, 0.08, 0.20))), vec3(0.62, 0.60, 0.55), dice < 0.75 ? stripe : 0.0);
		if (texelFetch(anka_front_kinds, ivec2(14, v_what.z), 0).z > 0.5) c = own;
		ALBEDO = c;
		ROUGHNESS = 0.9;
		BACKLIGHT = c * 0.5;
		EMISSION = c * anka_lamplight(v_world, CAMERA_POSITION_WORLD);
	} else if (HAS_WALLS && slot >= 23 && slot <= 26) {
		// Pots, cloths, leaves and blinds, each in a colour of its own.
		float piece = slot == 26 ? 0.0 : floor(v_cell.x / 0.31 + 0.5);
		float a = anka_dice(vec2(v_seed * 389.0 + piece, 2.0)), b = anka_dice(vec2(v_seed * 389.0 + piece, 7.0));
		vec3 c = slot == 23 ? mix(vec3(0.36, 0.15, 0.08), vec3(0.42, 0.41, 0.38), step(0.55, a)) : (slot == 25 ? mix(vec3(0.045, 0.11, 0.03), vec3(0.13, 0.22, 0.05), a) * (0.7 + 0.6 * b) : (slot == 26 ? anka_blind(a, b) : mix(vec3(a, b, anka_dice(vec2(v_seed * 389.0 + piece, 12.0))) * 0.45 + 0.03, vec3(0.62, 0.61, 0.58), step(0.6, b))));
		if (slot == 26) c *= mix(0.88, 0.7 + 0.3 * smoothstep(0.0, 0.4, fract(v_cell.y / 0.035)), 1.0 - smoothstep(0.01, 0.03, pixel));
		if (slot == 24) c *= 0.82 + 0.18 * sin(v_cell.x * 46.0 + v_seed * 60.0);
		ALBEDO = c;
		ROUGHNESS = 0.85;
		EMISSION = c * anka_lamplight(v_world, CAMERA_POSITION_WORLD);
	} else if (HAS_WALLS && slot == 19) {
		vec4 lamp = texelFetch(anka_front_paint, ivec2(19, palette), 0);
		ALBEDO = vec3(0.6);
#ifdef ANKA_CALM_STRIPS
		EMISSION = lamp.rgb * mix(min(lamp.a, anka_front_strip_near), lamp.a, smoothstep(0.03, 0.3, pixel)) * mix(0.45, 1.0, abs(dot(n, VIEW))) * anka_front_show;
#else
		EMISSION = lamp.rgb * lamp.a * anka_front_show;
#endif
	} else if (HAS_PANES && slot == 10) {
		vec3 T = normalize((VIEW_MATRIX * vec4(v_right, 0.0)).xyz);
		vec3 d = vec3(-dot(VIEW, T), -dot(VIEW, up), dot(VIEW, n));
		vec4 tint = texelFetch(anka_front_paint, ivec2(10, palette), 0);
		vec4 t3 = texelFetch(anka_front_kinds, ivec2(3, v_what.z), 0);
		vec4 t9 = texelFetch(anka_front_kinds, ivec2(9, v_what.z), 0), t2 = texelFetch(anka_front_kinds, ivec2(2, v_what.z), 0);
		vec2 fold = t9.x > 0.0 ? anka_facet(v_along, t9.x, t9.yz) : vec2(0.0);
		bool dark = v_cell.y < t0.z + t7.x && t7.x > 0.0;
		float share = anka_front_lit * t6.z * texelFetch(anka_front_paint, ivec2(15, palette), 0).r * anka_floor_in(v_along - v_cell.xy + v_size.xy * 0.5);
#ifdef ANKA_SHOPS
		if (t6.z > 1.35) share = max(share, anka_front_trading);
#endif
		vec3 room = t4.w > 7.0 ? anka_shop(v_cell.xy, d, vec3(v_size.xy, t4.w), v_seed, share, t9.w, pixel, v_beside) : anka_room(v_cell.xy, d, vec3(v_size.xy, t4.w), v_seed, share, texelFetch(anka_front_paint, ivec2(15, palette), 0).a, vec2(min(t0.x, t0.y) + min(t2.x, t2.y), t0.w + t2.w), pixel, hung);
		hung *= anka_through(tint) * 0.55 * float(!dark);
		// A mirror as strong as the glass and its coating are, seen straight on. What passes comes back from the room.
		float mirror;
		// No two panes hang quite alike.
		vec2 pane = floor(vec2((v_cell.x - t0.x) / max((v_size.x - t0.x - t0.y) / max(t3.x, 1.0), 0.3), dark ? 1.0 : 0.0)) + v_seed * 97.0;
		vec2 hangs = (vec2(anka_dice(pane), anka_dice(pane + 3.0)) - 0.5) * 0.03;
		float ground = anka_field_far_frame.z > 0.0 ? anka_field(v_world).w : 0.0;
		vec3 street = anka_pane_at(d, vec2(v_along.x, v_world.y - ground), anka_sort(tint.a, v_seed, v_what.z), v_seed, anka_front_afar > 0.0 ? anka_lamplight(v_world, CAMERA_POSITION_WORLD) : vec3(0.0), v_world, wall_right, wall_out, ground, hangs, mirror);
		ALBEDO = vec3(mirror);
#ifdef ANKA_PANE_OCCLUSION
		METALLIC = 1.0;
		AO = clamp(mirror / max(tint.a, 1e-3), 0.0, 1.0);
#else
		METALLIC = 1.0;
#endif
#ifdef ANKA_SHOPS
		EMISSION = street + (dark ? anka_front_outside * tint.rgb * 0.03 : room * (t4.w > 7.0 ? anka_shop_glass(tint) : anka_through(tint)));
#else
		EMISSION = street + (dark ? anka_front_outside * tint.rgb * 0.03 : room * anka_through(tint));
#endif
		vec4 t10 = texelFetch(anka_front_kinds, ivec2(10, v_what.z), 0), t11 = texelFetch(anka_front_kinds, ivec2(11, v_what.z), 0);
		EMISSION += anka_led(v_along, t10.zw, t11.w, pixel, palette);
		NORMAL = normalize(n + T * (fold.x + hangs.x) + up * (fold.y + hangs.y));
		// Sunlight on a curtain ends where the reveal ends it.
		if (anka_front_carved > 0.0) {
			vec2 from = v_cell.xy + sun.xy / max(sun.z, 0.02) * (max(t1.x, 0.0) + max(t1.y, 0.0) + 0.15);
			float soft = 0.04 + pixel;
			hung *= step(0.0, sun.z) * smoothstep(-soft, soft, from.x - t0.x) * smoothstep(-soft, soft, v_size.x - t0.y - from.x) * smoothstep(-soft, soft, v_size.y - t0.w - from.y);
		}
		ROUGHNESS = 0.06;
	} else {
		AnkaPaint p = anka_paint(slot, palette, m, pixel);
		float proud = texelFetch(anka_front_kinds, ivec2(11, v_what.z), 0).x, z = v_cell.z - proud;
		vec2 reached = vec2(1.0);
		bool carved = HAS_WALLS && anka_front_carved > 0.0 && level < 0.3 && abs(dot((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz, wall_out)) > 0.7;
		if (HAS_WALLS && slot == 9) {
			float slat = fract(v_cell.y / 0.09);
			float seen = 1.0 - smoothstep(0.02, 0.06, pixel);
			p.color *= mix(0.6, 0.35 + 0.65 * slat, seen);
			NORMAL = normalize(n + up * 0.6 * seen);
		} else if (slot == 8) {
			// The slats of a roller shutter, or the few sections of a garage door: the groove is 24 mm either way.
			float every = max(texelFetch(anka_front_kinds, ivec2(20, v_what.z), 0).y, 0.02);
			float rib = fract(v_cell.y / every) * every;
			p.color *= mix(1.0 - 0.008 / every, 0.75 + 0.25 * smoothstep(0.0, 0.024, rib), 1.0 - smoothstep(0.02, 0.06, pixel));
		} else if (HAS_WALLS && slot == 7) {
			// Signs: one colour a shop, lettering is not attempted beyond bars that read as writing from the road.
			vec4 t5 = texelFetch(anka_front_kinds, ivec2(5, v_what.z), 0);
			vec2 board_size = vec2(v_size.x - t0.x - t0.y, max(t5.z, 0.05));
			vec4 board = anka_board((v_cell.xy - vec2(t0.x, v_size.y - t0.w)) / board_size, board_size, v_seed);
			board = anka_unsigned(board, v_seed, texelFetch(anka_front_kinds, ivec2(13, v_what.z), 0).x);
			p.color = board.rgb;
			EMISSION = board.rgb * board.a * (anka_front_lamp * smoothstep(0.03, 0.2, anka_front_lit) * 1.3 + anka_front_outside * anka_front_sign_day);
			p.rough = 0.4;
		}
		if (HAS_WALLS && (slot == 0 || slot == 1 || slot == 2 || slot == 5)) {
			float age = texelFetch(anka_front_paint, ivec2(15, palette), 0).g;
			p.color *= anka_grime(v_along, age);
			vec4 t13 = texelFetch(anka_front_kinds, ivec2(13, v_what.z), 0);
			if (level < 0.3 && v_cell.z > -0.02 && slot == int(t4.y + 0.5)) anka_worked(p.color, p.tilt, v_cell.xy, v_size.xy, vec4(t0.x, t0.z, v_size.x - t0.y, v_size.y - t0.w), t13.zw, texelFetch(anka_front_kinds, ivec2(14, v_what.z), 0).xy, pixel);
			vec3 out_ = (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz;
			if (carved) {
				vec4 hole = vec4(t0.x, t0.z, v_size.x - t0.y, v_size.y - t0.w);
				if (abs(z) < 0.02) reached = anka_carved(v_cell.xy, v_size.xy, sun, v_what.z, v_near.x, hole, t4.x < 2.5 || t4.x > 3.5, v_near.y > 0, pixels);
				// Corners of what stands out, and the upper edge of bands and sills.
				float edge = proud > 0.0 && z > -0.02 ? min(v_cell.x, v_size.x - v_cell.x) : 1.0;
				if (z > 0.02 && slot == 2) edge = min(edge, abs(v_cell.y - (v_cell.y > v_size.y * 0.5 ? v_size.y : t0.z)));
				anka_handmade(p.color, p.tilt, v_along, edge, pixel);
#ifdef ANKA_FITTED
				if (t4.x > 2.5 && t4.x < 3.5 && abs(z) < 0.02 && slot == int(t4.y + 0.5)) anka_fitted(p.color, p.tilt, p.rough, reached, v_cell.xy, v_size.xy, v_along, sun, pixels);
#endif
			}
			if (level < 0.3 && v_cell.z > -0.02) p.rough += anka_front_age(p.color, v_cell.xy, v_size.xy, vec4(t0.x, t0.z, v_size.x - t0.y, v_size.y - t0.w), t4.x < 2.5 || t4.x > 3.5, v_along, v_world, out_, 0.5, age, pixel);
			if (level < 0.3 && t4.x > 2.5 && anka_field_far_frame.z > 0.0) anka_bills(p.color, v_along, v_world.y - anka_field(v_world + out_ * 0.6).w, pixel);
			p.color *= 1.0 - 0.22 * anka_front_wet;
			p.rough = mix(p.rough, 0.4, 0.6 * anka_front_wet);
		}
		ALBEDO = p.color;
		ROUGHNESS = p.rough;
		METALLIC = p.metal;
		float flood = texelFetch(anka_front_paint, ivec2(15, palette), 0).b;
		if (flood > 0.0) EMISSION += ALBEDO * texelFetch(anka_front_paint, ivec2(22, palette), 0).rgb * flood * anka_front_show * (level > 0.75 ? 0.15 : 1.0);
		EMISSION += ALBEDO * anka_lamplight(v_world, CAMERA_POSITION_WORLD) * (level > 0.75 ? 0.6 : 1.0);
		vec3 side = normalize(cross(up, n) + vec3(1e-5));
		NORMAL = normalize(NORMAL + (side * p.tilt.x + (level > 0.75 ? cross(n, side) : up) * p.tilt.y) * 0.7);
		// Corners where a slab meets a wall stay darker than the open sky would have them.
		float depth = max(-v_cell.z, 0.0);
		AO = depth > 0.05 ? mix(1.0, 0.55, smoothstep(0.0, 1.5, depth)) : 1.0;
		if (anka_front_carved > 0.0) {
			if (z < -0.03 && z > -t1.x - 0.1 && v_near.y > 0) {
				// Inside an opening whose cell throws no shadow.
				vec2 from = v_cell.xy + sun.xy / max(sun.z, 0.02) * (max(t1.y, 0.0) - z);
				float soft = 0.04 + pixel;
				reached.x = step(0.0, sun.z) * smoothstep(-soft, soft, from.x - t0.x) * smoothstep(-soft, soft, v_size.x - t0.y - from.x) * smoothstep(-soft, soft, v_size.y - t0.w - from.y);
			}
			if (z < -0.03) reached.y = 0.8;
			v_sunny = reached.x;
			AO *= reached.y;
		}
		if (anka_canyon_shade.x > 0.0 && (anka_field_far_frame.z > 0.0 || anka_field_near_frame.z > 0.0)) EMISSION += ALBEDO * AO * anka_canyon_back(v_world, (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
		if (anka_field_far_frame.z > 0.0 || anka_field_near_frame.z > 0.0) AO *= anka_field_wall(v_world, (INV_VIEW_MATRIX * vec4(n, 0.0)).xyz).x;
		if (anka_front_dusk > 0.0) AO *= anka_dusk(dot(n, up), v_world.y - (anka_field_far_frame.z > 0.0 ? anka_field(v_world).w : 0.0));
		AO_LIGHT_AFFECT = 0.0;
	}
	v_hung = HAS_PANES && anka_front_carved > 0.0 ? hung : vec3(0.0);
	EMISSION = clamp(mix(vec3(0.0), EMISSION, vec3(equal(EMISSION, EMISSION))), vec3(0.0), vec3(40.0));
}

// Lambert and GGX as the engine has them, with the sun kept out of what relief shades, and let into what hangs behind glass. A plain front has neither.
#ifndef ANKA_PLAIN
void light() {
	float sunny = LIGHT_IS_DIRECTIONAL ? v_sunny : 1.0;
	float lit = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * sunny;
	DIFFUSE_LIGHT += LIGHT_COLOR * (lit + BACKLIGHT * clamp(-dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION) / PI;
	vec3 half_ = normalize(LIGHT + VIEW);
	float a = ROUGHNESS * ROUGHNESS, nh = clamp(dot(NORMAL, half_), 0.0, 1.0), k = nh * nh * (a * a - 1.0) + 1.0;
	float g = 1.0 - clamp(dot(LIGHT, half_), 0.0, 1.0), f = 0.04 + 0.96 * g * g * g * g * g;
#ifdef ANKA_DULL_GLASS
	SPECULAR_LIGHT += LIGHT_COLOR * lit * (min(a * a / (PI * k * k), 40.0) * f * 0.25 * step(0.001, SPECULAR_AMOUNT) + (HAS_PANES ? v_hung / PI : vec3(0.0)));
#else
	SPECULAR_LIGHT += LIGHT_COLOR * lit * (min(a * a / (PI * k * k), 40.0) * f * 0.25 + (HAS_PANES ? v_hung / PI : vec3(0.0)));
#endif
}
#endif
