shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;
// A strip of a front from afar: one quad on which each cell is worked out, with the depth of its opening.
#include "front.gdshaderinc"
#include "../lamplight.gdshaderinc"

// Strips without openings have a program of their own with `Fronts.apart`, which knows nothing of rooms. See cell.gdshader.
#ifdef ANKA_BLIND
#define HAS_ROOMS false
#else
#define HAS_ROOMS true
#endif

varying vec3 v_size;
varying flat ivec2 v_what;    // palette, kind
varying flat float v_seed;
varying vec2 v_face;
varying vec2 v_along;
varying float v_sunny;
varying vec3 v_hung;
varying flat ivec2 v_beside;   // the word of what stands beside this strip, and its storeys
varying flat int v_row;         // which shop of its row this is
varying flat vec3 v_right;      // along the wall, in the world. In a fragment MODEL_MATRIX lacks the instance's turn

#ifdef ANKA_FLAT_SHELL
// True on the flat fallback strip used inside `anka_front_near` for culled walls (mirrors and reflection probes).
uniform bool anka_front_flat = false;
#endif

void vertex() {
	vec3 size = INSTANCE_CUSTOM.xyz;
	float floors = COLOR.b;
	v_beside = ivec2(int(COLOR.a + 0.5), int(floors + 0.5));
	v_what = ivec2(int(COLOR.g + 0.5), int(COLOR.r + 0.5));
	v_seed = INSTANCE_CUSTOM.w;
	v_size = size;
	v_face = UV * vec2(size.x, size.y * floors);
	VERTEX = vec3(v_face, 0.0);
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_along = vec2(dot(world - vec3(anka_front_zero.x, 0.0, anka_front_zero.y), normalize(MODEL_MATRIX[0].xyz)), world.y);
	vec3 foot = (MODEL_MATRIX * vec4(size.x * 0.5, 0.0, 0.0, 1.0)).xyz;
	// Nearer than `shade` cells throw their own shadows. Past it one quad does for all of them, half a metre inside the wall, or it would darken its openings.
	bool shade = IN_SHADOW_PASS && anka_front_shade < anka_front_near;
	if (shade) VERTEX.z = -0.5;
#ifdef ANKA_FLAT_SHELL
	if ((distance(foot.xz, MAIN_CAM_INV_VIEW_MATRIX[3].xz) <= (shade ? anka_front_shade : anka_front_near)) != anka_front_flat) VERTEX = vec3(0.0);
#else
	if (distance(foot.xz, MAIN_CAM_INV_VIEW_MATRIX[3].xz) <= (shade ? anka_front_shade : anka_front_near)) VERTEX = vec3(0.0);
#endif
	v_right = normalize(MODEL_MATRIX[0].xyz);
	v_row = int(floor(dot(MODEL_MATRIX[3].xyz - vec3(anka_front_zero.x, 0.0, anka_front_zero.y), v_right) / max(size.x, 0.1) + 0.5));
	COLOR = vec4(1.0);
}

void fragment() {
#ifdef ANKA_HOLES
	if (anka_hole((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz)) discard;
#endif
	int palette = v_what.x;
	vec4 t[12];
	for (int i = 0; i < 12; i++) t[i] = texelFetch(anka_front_kinds, ivec2(i, v_what.y), 0);
	float w = v_size.x, h = v_size.y;
	float storey = floor(v_face.y / h);
	vec2 p = vec2(v_face.x, v_face.y - storey * h);
	float seed = fract(v_seed + storey * 0.61803);
	vec3 T = normalize((VIEW_MATRIX * vec4(v_right, 0.0)).xyz), U = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	vec3 N = normalize(cross(T, U));
	vec3 d = vec3(-dot(VIEW, T), -dot(VIEW, U), max(dot(VIEW, N), 0.03));
	vec3 sun = vec3(dot((VIEW_MATRIX * vec4(anka_front_sun, 0.0)).xyz, T), anka_front_sun.y, dot((VIEW_MATRIX * vec4(anka_front_sun, 0.0)).xyz, N));
	float pixel = max(length(dFdx(v_face)), length(dFdy(v_face)));
	NORMAL = FRONT_FACING ? N : -N;
	v_sunny = 1.0;
	vec3 hung = vec3(0.0);
	vec2 pixels = vec2(length(vec2(dFdx(v_face.x), dFdy(v_face.x))), length(vec2(dFdx(v_face.y), dFdy(v_face.y))));
	vec2 reached = vec2(1.0);
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, wall_out = cross(v_right, vec3(0.0, 1.0, 0.0));
	float l = t[0].x, r = w - t[0].y, s = t[0].z, top = h - t[0].w, arch = t[3].w;
	if (arch > 0.0) { float a = clamp(2.0 * (p.x - l) / (r - l) - 1.0, -1.0, 1.0); top -= arch * (1.0 - sqrt(1.0 - a * a)); }
	int back = HAS_ROOMS ? int(t[4].x + 0.5) : 3;
	bool inside = back != 3 && p.x > l && p.x < r && p.y > s && p.y < top;
	float out_ = t[1].y, deep = t[1].x;
	int rail = int(t[1].z + 0.5);
	float low = out_ > 0.0 ? 0.0 : s;
	bool railed = rail > 0 && p.x > l && p.x < r && p.y > low && p.y < low + t[1].w;
	int slot = int(t[4].y + 0.5);
	float shade = 1.0;
	vec3 glow = vec3(0.0);
	bool glass = false;
	vec3 clear = vec3(0.0);
	float seen = 1.0;
	// What stands before the wall.
	if (t[5].x > 0.0 && p.y < t[5].x) { slot = 2; inside = false; }
	else if (out_ > 0.0 && p.x > l && p.x < r && p.y > h - t[6].w) { slot = 2; inside = false; }
	else if (t[6].x > 0.0 && (p.x < t[6].x * 0.5 || p.x > w - t[6].x * 0.5)) { slot = 2; inside = false; }
	else if (t[5].z > 0.0 && p.x > l && p.x < r && p.y > h - t[0].w && p.y < h - t[0].w + t[5].z) { slot = int(t[7].w + 0.5); inside = false; }
	else if (t[8].x > 0.0 && p.y > h - t[8].x) { slot = 2; inside = false; }
	else if (t[8].z > 0.0 && !inside && back != 3 && p.x > l - t[8].z && p.x < r + t[8].z && p.y > s && p.y < top + t[8].z) slot = 2;
	else if (t[8].w > 0.0 && !inside && back != 3 && p.x > l - t[8].z - t[8].w && p.x < r + t[8].z + t[8].w && p.y > s && p.y < h - t[0].w - t[3].w) slot = 8;
	else if (railed && rail != 1) {
		float there = rail == 3 ? 1.0 : (rail == 2 || rail == 5 ? anka_stripe(p.x, rail == 5 ? 0.13 : 0.11, 0.03, pixel) : anka_stripe(p.x, 0.17, 0.085, pixel));
		if (p.y > low + t[1].w - 0.06) there = 1.0;
		seen = 1.0 - there;
	}
	// Sails: a pale leaf with its point down, one of the second tone under it, and a steep one back to the wall.
	float turn = fract(p.x / w * 2.0), sail = t[11].y > 0.0 && back == 3 ? (turn < 0.7 * p.y / h ? 1.0 : (turn < 0.76 ? 2.0 : 3.0)) : 0.0;
	if (sail > 1.5 && slot == int(t[4].y + 0.5)) slot = 1;
	// Relief, drawn: which parts of it cover this point, and the shadow that the sun throws below what stands out.
	vec4 pil = texelFetch(anka_front_kinds, ivec2(15, v_what.y), 0), cor = texelFetch(anka_front_kinds, ivec2(16, v_what.y), 0), cor2 = texelFetch(anka_front_kinds, ivec2(17, v_what.y), 0), hang = texelFetch(anka_front_kinds, ivec2(18, v_what.y), 0), rib = texelFetch(anka_front_kinds, ivec2(19, v_what.y), 0);
	float relief = 0.0, under = 0.0, fall = sun.y / max(sun.z, 0.05);
	if (cor2.x > 0.0) {
		float below = h - cor2.x - p.y;
		if (below < 0.0) { slot = 2; inside = false; relief = 1.0; }
		else under = max(under, step(below, cor2.y * clamp(fall, 0.0, 3.0)) * step(0.0, sun.z));
	}
	if (cor.x < 0.0) cor.x += h;
	if (cor.y > 0.0) {
		if (p.y > cor.x && p.y < cor.x + cor.y) { slot = int(texelFetch(anka_front_kinds, ivec2(20, v_what.y), 0).x + 0.5); inside = false; relief = 1.0; }
		else if (p.y < cor.x) under = max(under, step(cor.x - p.y, cor.z * clamp(fall, 0.0, 3.0)) * step(0.0, sun.z));
	}
	float side = min(p.x, w - p.x), mid = abs(p.x - w * 0.5);
	if (pil.x > 0.0 && side < pil.x * 0.5) { slot = 2; inside = false; relief = 1.0; }
	if (rib.x > 0.0 && mid < rib.z * 0.5) {
		float each = rib.x > 1.5 ? (rib.z - rib.y) / (rib.x - 1.0) : rib.z;
		if (p.y > h - cor2.x - pil.z || mod(p.x - w * 0.5 + rib.z * 0.5, each) < rib.y) { slot = 2; inside = false; relief = 1.0; }
	}
	if (cor.w > 0.0 && side < cor.w * (mod(floor(p.y / h * 10.0), 2.0) > 0.5 ? 1.0 : 0.64)) { slot = 2; inside = false; relief = 1.0; }
	if (cor2.w > 0.5 && !inside && back != 3) {
		// Over the opening: a shelf, a triangle or a bow.
		float a = l - t[8].z - 0.1, b = r + t[8].z + 0.1, u = (p.x - a) / (b - a), y0 = h - t[0].w + t[8].z * 1.3;
		float rise = cor2.w < 1.5 ? 0.09 : (cor2.w < 2.5 ? 1.0 - abs(2.0 * u - 1.0) : sqrt(max(1.0 - (2.0 * u - 1.0) * (2.0 * u - 1.0), 0.0))) * (hang.w - 0.09) + 0.17;
		if (u > 0.0 && u < 1.0 && p.y > y0 && p.y < y0 + rise) { slot = 2; relief = 1.0; }
	}
	bool cloth = hang.x > 0.0 && back != 3 && p.x > l - 0.12 && p.x < r + 0.12 && p.y < h - t[0].w + 0.05 && p.y > h - t[0].w - 0.15 - hang.y;
	if (cloth) { slot = 1; inside = false; }
	vec3 normal = N;
	vec2 q = p;
	float rough = 0.8, metal = 0.0, spec = 0.4;
	vec3 color;
	vec2 m = v_along;
	if (inside) {
		slot = int(t[4].z + 0.5);
		// Into the opening: its sides, its floor and ceiling, or its back.
		float tz = deep / d.z;
		vec2 b = p + d.xy * tz;
		// A balcony in front hides a little of the wall below its floor.
		if (b.x > l && b.x < r && b.y > s && b.y < top) {
			q = b;
			vec2 lo = vec2(l + t[2].x, s + t[2].z), hi = vec2(r - t[2].y, top - t[2].w);
			if (all(greaterThan(b, lo)) && all(lessThan(b, hi))) {
				float f = t[3].z, panes = max(t[3].x, 1.0), each = (hi.x - lo.x) / panes;
				float x = mod(b.x - lo.x, each);
				float edge = min(min(b.x - lo.x, hi.x - b.x), min(b.y - lo.y, hi.y - b.y));
				float bar = min(x, each - x);
				float frame = f <= 0.0 ? 0.0 : max(1.0 - smoothstep(f - pixel * 0.5, f + pixel * 0.5, edge), 1.0 - smoothstep(f * 0.5 - pixel * 0.5, f * 0.5 + pixel * 0.5, bar) );
				if (t[3].y > 0.0) frame = max(frame, 1.0 - smoothstep(f * 0.5 - pixel * 0.5, f * 0.5 + pixel * 0.5, abs(b.y - t[3].y)));
				vec2 lights = texelFetch(anka_front_kinds, ivec2(20, v_what.y), 0).zw;
				if (lights.x > 1.5) frame = max(frame, anka_stripe(b.x - lo.x + 0.012, each / lights.x, 0.024, pixel));
				if (lights.y > 1.5) frame = max(frame, anka_stripe(b.y - lo.y + 0.012, (hi.y - lo.y) / lights.y, 0.024, pixel));
				if (back == 0) {
					vec4 tint = texelFetch(anka_front_paint, ivec2(10, palette), 0), bars = texelFetch(anka_front_paint, ivec2(3, palette), 0);
					bool dark = t[7].x > 0.0 && b.y < s + t[7].x;
					float share = anka_front_lit * t[6].z * texelFetch(anka_front_paint, ivec2(15, palette), 0).r * anka_floor_in(v_along - p + vec2(w, h) * 0.5);
#ifdef ANKA_SHOPS
					if (t[6].z > 1.35) share = max(share, anka_front_trading);
#endif
					vec3 room = t[4].w > 7.0 ? anka_shop(b, d, vec3(w, h, t[4].w), seed, share, t[9].w, pixel, v_row) : anka_room(b, d, vec3(w, h, t[4].w), seed, share, texelFetch(anka_front_paint, ivec2(15, palette), 0).a, vec2(min(t[0].x, t[0].y) + min(t[2].x, t[2].y), t[0].w + t[2].w), pixel, hung);
					hung *= anka_through(tint) * 0.55 * (1.0 - frame) * float(!dark && anka_front_carved > 0.0);
					glass = true;
					float mirror;
					vec2 pane = floor(vec2((b.x - lo.x) / each, dark ? 1.0 : 0.0)) + seed * 97.0;
					vec2 hangs = (vec2(anka_dice(pane), anka_dice(pane + 3.0)) - 0.5) * 0.03;
					float ground = anka_field_far_frame.z > 0.0 ? anka_field(world).w : 0.0;
					vec3 street = anka_pane_at(d, vec2(v_along.x, world.y - ground), anka_sort(tint.a, seed, v_what.y), seed, anka_front_afar > 0.0 ? anka_lamplight(world, CAMERA_POSITION_WORLD) : vec3(0.0), world, normalize(v_right), wall_out, ground, hangs, mirror);
					color = mix(vec3(mirror), bars.rgb, frame);
#ifdef ANKA_PANE_OCCLUSION
					metal = 1.0 - frame;
					shade *= mix(clamp(mirror / max(tint.a, 1e-3), 0.0, 1.0), 1.0, frame);
#else
					metal = 1.0 - frame;
#endif
#ifdef ANKA_SHOPS
					glow = (dark ? anka_front_outside * tint.rgb * 0.03 : room * (t[4].w > 7.0 ? anka_shop_glass(tint) : anka_through(tint))) * (1.0 - frame) + street * (1.0 - frame);
#else
					glow = (dark ? anka_front_outside * tint.rgb * 0.03 : room * anka_through(tint)) * (1.0 - frame) + street * (1.0 - frame);
#endif
					vec2 fold = t[9].x > 0.0 ? anka_facet(v_along, t[9].x, t[9].yz) : vec2(0.0);
					normal = normalize(N + T * (fold.x + hangs.x) + U * (fold.y + hangs.y));
					rough = mix(0.06, 0.5, frame);
				} else if (back == 2 && t[4].w > 7.0 && anka_dice(vec2(seed * 431.0, 6.0)) < anka_front_open) {
					// Rolled up: the shop without a pane.
					glass = true;
					color = vec3(0.0);
					rough = 1.0;
					glow = anka_shop(b, d, vec3(w, h, t[4].w), seed, anka_front_lit * t[6].z + step(0.02, anka_front_lit) * 0.6, t[9].w, pixel, v_row) * mix(1.25, 0.6, smoothstep(0.02, 0.3, anka_front_lit));
				} else slot = back == 1 ? 9 : 8;
			}
			shade = mix(1.0, 0.55, smoothstep(0.0, 1.5, deep));
		} else {
			vec2 e = vec2(d.x > 0.0 ? r : l, d.y > 0.0 ? top : s);
			vec2 k = (e - p) / (abs(d.xy) + 1e-4) * sign(d.xy);
			k = abs(e - p) / max(abs(d.xy), vec2(1e-4));
			float z;
			if (k.x < k.y) { normal = d.x > 0.0 ? -T : T; q = p + d.xy * k.x; z = d.z * k.x; m = vec2(z, v_along.y); }
			else { normal = d.y > 0.0 ? -U : U; q = p + d.xy * k.y; z = d.z * k.y; if (d.y < 0.0) slot = 12; m = vec2(v_along.x, z); }
			shade = mix(1.0, 0.6, smoothstep(0.0, 1.2, z));
			deep = z;
		}
		// The sun reaches in as far as the opening lets it.
		if (deep > 0.02) {
			vec2 from = q + sun.xy / max(sun.z, 0.02) * (deep + max(out_, 0.0));
			float soft = 0.05 + pixel;
			v_sunny = step(0.0, sun.z) * smoothstep(-soft, soft, from.x - l) * smoothstep(-soft, soft, r - from.x) * smoothstep(-soft, soft, from.y - s) * smoothstep(-soft, soft, h - t[6].w - from.y);
			if (rail == 3) v_sunny *= smoothstep(-soft, soft, from.y - low - t[1].w);
		}
	} else if (out_ > 0.0 && p.y < h - t[6].w) {
		// A balcony above shades the wall under it.
		vec2 from = p + sun.xy / max(sun.z, 0.02) * out_;
		v_sunny = 1.0 - step(l, from.x) * step(from.x, r) * step(h, from.y) ;
		shade = 0.75;
	}
	if (!glass) {
		AnkaPaint a = anka_paint(slot, palette, m, pixel);
		color = a.color;
		rough = a.rough; metal = a.metal;
		if (slot == 9) color *= 0.65;
		if (slot == 8) {
			float every = max(texelFetch(anka_front_kinds, ivec2(20, v_what.y), 0).y, 0.02);
			if (every > 0.1) color *= 1.0 - 0.25 * anka_stripe(p.y, every, 0.024, pixel);
		}
		if (slot == 7) {
			vec2 board_size = vec2(r - l, max(t[5].z, 0.05));
			vec4 board = anka_board(vec2(p.x - l, p.y - h + t[0].w) / board_size, board_size, seed);
			board = anka_unsigned(board, seed, texelFetch(anka_front_kinds, ivec2(13, v_what.y), 0).x);
			color = board.rgb;
			glow = color * board.a * (anka_front_lamp * smoothstep(0.03, 0.2, anka_front_lit) * 1.3 + anka_front_outside * anka_front_sign_day);
		}
		if (slot == 0 || slot == 1 || slot == 2 || slot == 5) {
			float age = texelFetch(anka_front_paint, ivec2(15, palette), 0).g;
			color *= anka_grime(v_along, age);
			if (!inside && slot == int(t[4].y + 0.5)) anka_worked(color, a.tilt, p, vec2(w, h), vec4(l, s, r, top), texelFetch(anka_front_kinds, ivec2(13, v_what.y), 0).zw, texelFetch(anka_front_kinds, ivec2(14, v_what.y), 0).xy, pixel);
			if (!inside && anka_front_carved > 0.0) {
				float proud = t[11].x, edge = proud > 0.0 || pil.x > 0.0 && side < pil.x * 0.5 ? side : 1.0;
				if (slot == 2) edge = min(edge, t[8].x > 0.0 ? h - p.y : (pil.x > 0.0 ? abs(side - pil.x * 0.5) : edge));
				anka_handmade(color, a.tilt, v_along, edge, pixel);
				if (relief < 0.5 && (slot != 2 || t[8].x <= 0.0 || p.y < h - t[8].x)) reached = anka_carved(p, vec2(w, h), sun, v_what.y, storey + 1.5 > float(v_beside.y) ? v_beside.x : v_beside.x & 255, vec4(l, s, r, top), back != 3, true, pixels);
#ifdef ANKA_FITTED
				if (back == 3 && relief < 0.5 && slot == int(t[4].y + 0.5)) anka_fitted(color, a.tilt, rough, reached, p, vec2(w, h), v_along, sun, pixels);
#endif
			}
			if (!inside) rough += anka_front_age(color, p, vec2(w, h), vec4(l, s, r, top), back != 3, v_along, world, wall_out, 0.5, age, pixel);
			color *= 1.0 - 0.22 * anka_front_wet;
			rough = mix(rough, 0.4, 0.6 * anka_front_wet);
		}
		if (abs(dot(normal, U)) < 0.5) normal = normalize(normal + (T * a.tilt.x + U * a.tilt.y) * 0.5);
	}
	if (cloth && texelFetch(anka_front_kinds, ivec2(14, v_what.y), 0).z < 0.5) color = mix(color, vec3(0.62, 0.60, 0.55), anka_stripe(p.x, 0.84, 0.42, pixel) * 0.9);
	if (under > 0.0) v_sunny *= 0.0;
	if (inside && anka_front_carved > 0.0) {
		// A pier next door stands before the opening too.
		vec2 dark = vec2(0.0);
		anka_beside(dark, p.x, float(v_beside.x & 15) * 0.06 + deep, -sun.x / max(sun.z, 0.05), pixels.x);
		anka_beside(dark, w - p.x, float((v_beside.x >> 4) & 15) * 0.06 + deep, sun.x / max(sun.z, 0.05), pixels.x);
		reached = vec2((v_beside.x & 255) > 0 ? 1.0 - dark.x : 1.0, glass ? 1.0 : 0.85);
	}
	v_sunny *= reached.x;
	shade *= reached.y;
#ifdef ANKA_LIVED
#ifdef ANKA_FLAT_SHELL
	if (!anka_front_flat && HAS_ROOMS && back != 3 && pixel < 2.6) {
#else
	if (HAS_ROOMS && back != 3 && pixel < 2.6) {
#endif
		float front;
		vec4 own = anka_lived(p, d, vec2(w, h), v_what.y, seed, t[0], t[1], t[7].z < 0.5 ? t[7].y : 0.0, texelFetch(anka_front_paint, ivec2(4, palette), 0).rgb, pixels, front);
		if (own.a > 0.0 && relief < 0.5) {
			color = color * (1.0 - own.a) + own.rgb;
			glow = glow * (1.0 - own.a) + (glass ? own.rgb * anka_lamplight(world, CAMERA_POSITION_WORLD) : vec3(0.0));
			hung *= 1.0 - own.a;
			metal *= 1.0 - own.a;
			rough = mix(rough, 0.85, own.a);
			normal = normalize(mix(normal, N, own.a));
			shade = mix(shade, 0.9, front);
			v_sunny = mix(v_sunny, step(0.0, sun.z) * reached.x, front);
		}
	}
	// What ran down a wall in all its years, wider than any streak and as long as the house is high. The streaks themselves are finer than a pixel here.
#ifdef ANKA_FLAT_SHELL
	if (!anka_front_flat && !glass && !inside) color *= 1.0 - 0.30 * smoothstep(anka_front_near * 0.9, anka_front_near * 1.8, length(VERTEX)) * (anka_soft(vec2(v_along.x / 1.7, v_along.y / 23.0)) * anka_soft(vec2(v_along.x / 7.0 + 31.0, v_along.y / 41.0)) * 2.0 - 0.3);
#else
	if (!glass && !inside) color *= 1.0 - 0.30 * smoothstep(anka_front_near * 0.9, anka_front_near * 1.8, length(VERTEX)) * (anka_soft(vec2(v_along.x / 1.7, v_along.y / 23.0)) * anka_soft(vec2(v_along.x / 7.0 + 31.0, v_along.y / 41.0)) * 2.0 - 0.3);
#endif
#endif
	if (railed && rail == 1) {
		vec4 tint = texelFetch(anka_front_paint, ivec2(11, palette), 0);
		color = mix(color, tint.rgb, 0.3);
		glow *= 0.75;
		if (p.y > low + t[1].w - 0.05) { color = texelFetch(anka_front_paint, ivec2(4, palette), 0).rgb; glow = vec3(0.0); }
		spec = max(spec, 0.5);
		rough = min(rough, 0.25);
	}
	if (seen < 1.0) {
		vec3 bar = texelFetch(anka_front_paint, ivec2(4, palette), 0).rgb;
		color = mix(bar, color, seen);
		glow *= seen;
		rough = mix(0.6, rough, seen);
		v_sunny = mix(1.0, v_sunny, seen);
		if (seen < 0.5) normal = N;
	}
	// Where a pixel holds a good part of a cell, its mean takes over: a tower on the skyline must not glitter.
	float far = smoothstep(1.0, 2.6, pixel);
	if (far > 0.0) {
		float hole = back == 3 ? 0.0 : clamp((r - l) * (h - t[0].w - s) / (w * h), 0.0, 1.0);
		vec3 plain = texelFetch(anka_front_paint, ivec2(int(t[4].y + 0.5), palette), 0).rgb, deep_in = texelFetch(anka_front_paint, ivec2(int(t[4].z + 0.5), palette), 0).rgb;
		float pane = clamp((r - l - t[2].x - t[2].y) * (h - t[0].w - s - t[2].z - t[2].w) / max((r - l) * (h - t[0].w - s), 0.1), 0.0, 1.0) * float(back == 0);
		vec3 middle = mix(plain * 0.9, mix(deep_in * (t[1].x > 0.6 ? 0.5 : 0.8), vec3(0.05), pane), hole);
#ifdef ANKA_LIVED
		// Curtains, washing and blinds still make one opening lighter than the next.
		middle = mix(middle, middle * (1.0 - hole) + hole * mix(vec3(0.03), vec3(0.24, 0.23, 0.21), pow(anka_dice(vec2(seed * 211.0, 3.0)), 2.0)), 0.7 * anka_home(v_what.y) * (1.0 - smoothstep(1.4, 3.4, pixel)));
#endif
		// A wall of nothing but glass stays a mirror.
		float mirror = smoothstep(0.7, 0.95, hole * pane);
		middle = mix(middle, vec3(texelFetch(anka_front_paint, ivec2(10, palette), 0).a), mirror);
		metal = mix(metal, mirror, far);
		color = mix(color, middle, far);
		normal = normalize(mix(normal, N, far));
		rough = mix(rough, mix(0.8, 0.12, hole * pane), far);
		spec = mix(spec, 0.5, far);
		shade = mix(shade, 1.0, far);
		v_sunny = mix(v_sunny, 1.0 - 0.4 * hole, far);
		hung *= 1.0 - far;
		if (anka_front_afar > 0.0 && back == 0) {
			vec4 tint = texelFetch(anka_front_paint, ivec2(10, palette), 0);
			float share = anka_front_lit * t[6].z * texelFetch(anka_front_paint, ivec2(15, palette), 0).r * anka_floor_in(v_along - p + vec2(w, h) * 0.5);
			glow = mix(glow, anka_cell_glow(vec2(w, h), hole * pane, seed, share, pixel) * anka_through(tint), far);
		}
	}
	float flood = texelFetch(anka_front_paint, ivec2(15, palette), 0).b;
	if (flood > 0.0 && !glass) glow += color * texelFetch(anka_front_paint, ivec2(22, palette), 0).rgb * flood * anka_front_show * shade;
	if (!glass) glow += color * shade * anka_lamplight((INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz, CAMERA_POSITION_WORLD);
	if (sail > 0.0) normal = normalize(N + (T * (sail < 1.5 ? -0.46 : (sail < 2.5 ? -0.16 : 0.85)) - U * (sail > 1.5 && sail < 2.5 ? 0.09 : 0.0)) * (1.0 - smoothstep(0.6, 1.6, pixel / t[11].y)));
	glow += anka_line(p.x, t[10].x, pixel, palette) + anka_line(h - p.y, t[10].y, pixel, palette) + anka_led(v_along, t[10].zw, t[11].w, pixel, palette);
	v_hung = hung;
	ALBEDO = color;
	// A single broken pixel would fill the lens with light.
	EMISSION = clamp(mix(vec3(0.0), glow, vec3(equal(glow, glow))), vec3(0.0), vec3(40.0));
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
	NORMAL = FRONT_FACING ? normal : -normal;
	AO = shade;
	if (anka_canyon_shade.x > 0.0 && !glass && (anka_field_far_frame.z > 0.0 || anka_field_near_frame.z > 0.0)) EMISSION += ALBEDO * AO * anka_canyon_back(world, wall_out);
	if (anka_field_far_frame.z > 0.0 || anka_field_near_frame.z > 0.0) AO *= anka_field_wall(world, wall_out).x;
	if (anka_front_dusk > 0.0) AO *= anka_dusk(0.0, world.y - (anka_field_far_frame.z > 0.0 ? anka_field(world).w : 0.0));
	AO_LIGHT_AFFECT = 0.0;
}

// Lambert and GGX as the engine has them, with the sun kept out of what relief shades, and let into what hangs behind glass.
void light() {
	float sunny = LIGHT_IS_DIRECTIONAL ? v_sunny : 1.0;
	float lit = clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * sunny;
	DIFFUSE_LIGHT += LIGHT_COLOR * (lit + BACKLIGHT * clamp(-dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION) / PI;
	vec3 half_ = normalize(LIGHT + VIEW);
	float a = ROUGHNESS * ROUGHNESS, nh = clamp(dot(NORMAL, half_), 0.0, 1.0), k = nh * nh * (a * a - 1.0) + 1.0;
	float g = 1.0 - clamp(dot(LIGHT, half_), 0.0, 1.0), f = 0.04 + 0.96 * g * g * g * g * g;
#ifdef ANKA_DULL_GLASS
	SPECULAR_LIGHT += LIGHT_COLOR * lit * (min(a * a / (PI * k * k), 40.0) * f * 0.25 * step(0.001, SPECULAR_AMOUNT) + (HAS_ROOMS ? v_hung / PI : vec3(0.0)));
#else
	SPECULAR_LIGHT += LIGHT_COLOR * lit * (min(a * a / (PI * k * k), 40.0) * f * 0.25 + (HAS_ROOMS ? v_hung / PI : vec3(0.0)));
#endif
}
