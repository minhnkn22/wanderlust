// What every part of a front shares: paint, glass and the rooms behind it. Metres, y up.
// A place sets the tables through fronts.gd. Nothing here knows a place.

#include "../architecture/wall.gdshaderinc"
#include "../environment/field.gdshaderinc"
uniform sampler2D anka_front_paint : filter_nearest, repeat_disable;      // slots across, palettes down. rgb linear, a the skin
uniform vec2 anka_front_zero = vec2(0.0);      // where the zero of these houses lies in the world, east and south: boards and lit floors stay with them when a long road moves
uniform sampler2D anka_front_kinds : filter_nearest, repeat_disable;      // eight numbers rows across, kinds down
uniform sampler2DArray anka_front_skin : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_white;
uniform sampler2DArray anka_front_relief : filter_linear_mipmap_anisotropic, repeat_enable, hint_normal;
// For each skin: metres a repeat, roughness, metal, how much of the scan's own colour shows.
uniform vec4 anka_front_skins[12];
// The scan's mean, so that paint keeps its measured colour, and the layer it lies in, -1 for none.
uniform vec4 anka_front_means[12];
// Beyond this distance, across the ground, a strip is one quad.
// Metres to which cells throw shadows one by one.
uniform float anka_front_shade = 1e9;
uniform float anka_front_near = 110.0;
// Light on a level surface outside, in display units, and what a lamp makes of a white wall inside.
uniform vec3 anka_front_outside = vec3(1.0);
uniform float anka_front_lamp = 0.55;
// Share of rooms with a light on.
uniform float anka_front_lit : hint_range(0.0, 1.0) = 0.0;
// How far the lights on the outside of buildings are up: strips along their edges and points on their glass.
uniform float anka_front_show : hint_range(0.0, 1.0) = 0.0;
// Towards the sun, and how much of the light on a sunlit wall comes from it.
uniform vec3 anka_front_sun = vec3(0.0, 1.0, 0.0);

// How far the weather shows: streaks under sills and roofs, dirty feet, joints between storeys. 0 leaves only the soft grime of `age`.
uniform float anka_front_weather : hint_range(0.0, 2.0) = 0.0;
// How much render is mended in squares, for itself: a wet city with rich owners has streaks and no patches.
uniform float anka_front_mended = 0.0;
uniform sampler2D anka_front_streaks : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
// Share of roller shutters that are up now, over kinds whose `room` is deep enough for a shop. And how many bills are stuck to blind walls.
uniform float anka_front_open : hint_range(0.0, 1.0) = 0.0;
uniform float anka_front_bills : hint_range(0.0, 1.0) = 0.0;
uniform float anka_front_wet : hint_range(0.0, 1.0) = 0.0;
// Whether the colours of scans are read as the screen shows them, which is what they are. Older places measured their paint without.
uniform bool anka_front_true = false;

float anka_dice(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float anka_soft(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(anka_dice(i), anka_dice(i + vec2(1, 0)), f.x), mix(anka_dice(i + vec2(0, 1)), anka_dice(i + vec2(1, 1)), f.x), f.y);
}

// Share of a stripe pattern under a pixel, without crawling: `wide` of every `step`.
float anka_stripe(float x, float step_, float wide, float pixel) {
	float w = max(pixel, 1e-4) / step_, d = wide / step_;
	float a = x / step_ - 0.5 * w, b = a + w;
	float full = (floor(b) - floor(a)) * d + min(fract(b), d) - min(fract(a), d);
	return clamp(full / w, 0.0, 1.0);
}

// Light of a strip `wide` metres across whose edge lies `d` metres away. Seen from afar it is thinner than a pixel and keeps its strength.
#ifdef ANKA_CALM_STRIPS
uniform float anka_front_strip_near = 1.9;
#endif
vec3 anka_line(float d, float wide, float pixel, int palette) {
	if (wide <= 0.0 || anka_front_show <= 0.0) return vec3(0.0);
	vec4 lamp = texelFetch(anka_front_paint, ivec2(19, palette), 0);
	float w = max(wide, pixel * 1.1);
#ifdef ANKA_CALM_STRIPS
	float ls_u = d / w * 2.0 - 1.0;
	float ls_round = mix(1.0, 0.3 + 0.7 * sqrt(max(1.0 - ls_u * ls_u, 0.0)), 1.0 - smoothstep(0.1, 0.3, pixel / wide));
	return lamp.rgb * mix(min(lamp.a, anka_front_strip_near), lamp.a, smoothstep(0.03, 0.3, pixel)) * ls_round * anka_front_show * step(d, w) * wide / w;
#else
	return lamp.rgb * lamp.a * anka_front_show * step(d, w) * wide / w;
#endif
}

// Points of light on a glass front, every second row half a step aside. `m` metres along the wall and up.
vec3 anka_led(vec2 m, vec2 every, float across, float pixel, int palette) {
	if (every.x <= 0.0 || anka_front_show <= 0.0) return vec3(0.0);
	vec4 one = texelFetch(anka_front_paint, ivec2(20, palette), 0), two = texelFetch(anka_front_paint, ivec2(21, palette), 0);
	vec2 q = m / every;
	vec2 a = (fract(q) - 0.5) * every, b = (fract(q + 0.5) - 0.5) * every;
	vec2 id = dot(a, a) < dot(b, b) ? floor(q) : floor(q + 0.5) + 0.5;
	float d = sqrt(min(dot(a, a), dot(b, b))), r = across * 0.5, big = max(r, pixel * 0.7);
	float mean = 2.0 * PI * r * r / (every.x * every.y);
	float soft = max(pixel * 0.5, 0.004);
	float point = (1.0 - smoothstep(big - soft, big + soft, d)) * r * r / (big * big);
	point = mix(point, mean, smoothstep(0.2, 0.45, big / min(every.x, every.y)));
	// The show: bands of the second colour across the first, a few rows deep, ragged at their edges.
	float t = smoothstep(0.56, 0.7, anka_soft(vec2(id.x * 0.03 + 5.0, id.y * 0.21)) * 0.85 + anka_dice(id) * 0.15);
	vec3 lamp = mix(one.rgb * one.a, two.rgb * two.a, t);
	return lamp * anka_front_show * (point + mean * 0.12);
}

struct AnkaPaint { vec3 color; float rough; float metal; vec2 tilt; };

// Paint of a slot with its scanned skin. `m` is metres along the surface, `pixel` metres a pixel.
AnkaPaint anka_paint(int slot, int palette, vec2 m, float pixel) {
	vec4 row = texelFetch(anka_front_paint, ivec2(slot, palette), 0);
	int skin = int(row.a + 0.5);
	vec4 s = anka_front_skins[skin], mean = anka_front_means[skin];
	AnkaPaint p;
	p.color = row.rgb; p.rough = s.y; p.metal = s.z; p.tilt = vec2(0.0);
	if (mean.a >= 0.0) {
		vec2 uv = m / s.x;
		vec3 own = texture(anka_front_skin, vec3(uv, mean.a)).rgb;
		if (anka_front_true) own = pow(own, vec3(2.2));
		p.color *= mix(vec3(1.0), own / mean.rgb, s.w);
		p.tilt = texture(anka_front_relief, vec3(uv, mean.a)).rg * 2.0 - 1.0;
	}
	return p;
}

// Rain and dust: darker in patches and in runs down the wall. `age` is 0 for fresh paint, 1 for a wall that nobody has washed for ten years.
float anka_grime(vec2 m, float age) {
	float patch_ = anka_soft(m * vec2(0.23, 0.11)) * 0.6 + anka_soft(m * vec2(0.9, 0.5) + 3.0) * 0.4;
	float run = anka_soft(m * vec2(3.1, 0.14)) * anka_soft(m * vec2(0.31, 0.07) + 7.0);
	float old = smoothstep(0.45, 0.85, anka_soft(m * vec2(5.3, 0.22) + 11.0)) * smoothstep(0.35, 0.75, anka_soft(m * vec2(0.5, 0.31) + 5.0));
	return 1.0 - patch_ * mix(0.08, 0.26, age) - run * mix(0.08, 0.3, age) - old * 0.38 * age;
}

// Years on a painted wall, by architecture/wall.gdshaderinc. `p` is where in its cell of `size`, `hole` the opening as left, sill, right, top.
// `out_` points away from the house, in the world. Returns how much rougher the wall gets.
float anka_front_age(inout vec3 color, vec2 p, vec2 size, vec4 hole, bool open, vec2 along, vec3 world, vec3 out_, float seed, float age, float pixel) {
	if (anka_front_weather <= 0.0) return 0.0;
	float streak = 0.0;
	if (open && hole.y > 0.25 && p.y < hole.y && p.x > hole.x - 0.12 && p.x < hole.z + 0.12) {
		// Water leaves a sill at its two ends.
		float ends = exp(-abs(p.x - hole.x) / 0.10) + exp(-abs(p.x - hole.z) / 0.10);
		streak = (0.7 + 1.2 * ends) * anka_wall_trails(anka_front_streaks, along.x, hole.y - p.y, min(hole.y, 1.4), seed);
	}
	float splash = 0.0;
	if (anka_field_far_frame.z > 0.0 || anka_field_near_frame.z > 0.0) {
		// A step inside the wall the field knows how high the house is, and where its ground lies.
		vec4 house = anka_field(world - out_ * 0.9);
		if (house.z > 2.0) streak = max(streak, 1.6 * anka_wall_trails(anka_front_streaks, along.x + 3.1, house.w + house.z - world.y, 3.2, fract(house.z * 3.7)));
		splash = anka_wall_foot(max(world.y - anka_field(world + out_ * 0.6).w, 0.0), along.x, 0.37, 1.1);
	}
	if (!open) {
		// A wall without windows shows what was done to it: render mended in pieces of a day's work, and pipes that were moved.
		vec2 q = along / vec2(2.7, 1.9) + vec2(0.0, seed * 3.0);
		q.x += 0.37 * anka_dice(vec2(floor(q.y), 5.0));
		vec2 id = floor(q), f = fract(q);
		float a = anka_dice(id + 41.0), b = anka_dice(id + 47.0);
		vec2 half_ = vec2(mix(0.16, 0.46, b), mix(0.14, 0.44, a / 0.6));
		vec2 off = abs(f - 0.5) - half_ + (anka_soft(along * 6.0) - 0.5) * 0.05;
		float in_ = smoothstep(0.012 + pixel * 0.4, -0.012 - pixel * 0.4, max(off.x, off.y));
		if (a < 0.34 * anka_front_mended) {
			float c = anka_dice(id + 53.0);
#ifdef ANKA_WEATHERED_PAINT
			color *= mix(vec3(1.0), c < 0.6 ? mix(vec3(0.76, 0.76, 0.74), vec3(0.93, 0.92, 0.89), c / 0.6) : vec3(1.1, 1.09, 1.07), in_);
#else
			color *= mix(vec3(1.0), c < 0.6 ? mix(vec3(0.58, 0.57, 0.55), vec3(0.84, 0.82, 0.78), c / 0.6) : vec3(1.2, 1.19, 1.16), in_);
#endif
			// Its edge was trowelled over the old paint.
			color *= 1.0 - 0.18 * smoothstep(0.03, 0.0, abs(max(off.x, off.y))) * smoothstep(0.03, 0.01, pixel);
		}
	}
#ifdef ANKA_WEATHERED_PAINT
	float w_on = world.x * 0.8 + world.z * 0.6;
	float w_field = anka_soft(vec2(w_on * 0.049, world.y * 0.083) + 19.0) * 0.55 + anka_soft(vec2(w_on * 0.23 + world.y * 0.05, world.y * 0.17) + 3.0) * 0.45;
	float w_bleached = smoothstep(0.5, 0.78, w_field);
	float w_damp = (1.0 - smoothstep(0.22, 0.5, w_field)) * mix(0.6, 1.0, age);
	color = mix(color, mix(vec3(dot(color, vec3(0.3, 0.6, 0.1))), color, 0.72) * 1.1 + 0.02, w_bleached * 0.25);
	color *= mix(vec3(1.0), vec3(0.93, 0.936, 0.925), w_damp);
#endif
	float joint = anka_wall_line(min(p.y, size.y - p.y), 0.014, pixel);
	float much = anka_front_weather * mix(0.35, 1.0, age);
	return anka_wall_age(color, clamp(streak * much, 0.0, 1.5), min(splash * much * 1.3, 1.8), min(joint * 0.6 * anka_front_weather, 1.0));
}

// What a mason cut or cast into a wall: grooves between courses, flutes up a pilaster, a panel of lattice under a window. `p` is where in its cell of
// `size`, `hole` the opening as left, sill, right, top, `cut` metres between grooves across and up the wall, `panel` how high the lattice is under it, and over it.
void anka_worked(inout vec3 color, inout vec2 tilt, vec2 p, vec2 size, vec4 hole, vec2 cut, vec2 panel, float pixel) {
	if (cut.x > 0.0) {
		float y = mod(p.y, cut.x);
		color *= 1.0 - 0.62 * anka_wall_line(min(y, cut.x - y), 0.035, pixel);
		// The arris under each groove catches the sky.
		tilt.y += (smoothstep(0.05, 0.02, cut.x - y) - smoothstep(0.05, 0.02, y)) * smoothstep(0.03, 0.01, pixel);
	}
	if (cut.y > 0.0) {
		float many = max(floor((size.x - 0.1) / cut.y), 1.0), wide = many * cut.y, x = p.x - (size.x - wide) * 0.5;
		if (x > -0.03 && x < wide + 0.03 && p.y > 0.12 && p.y < size.y - 0.16) {
			float f = fract(x / cut.y) * cut.y;
			color *= 1.0 - 0.5 * anka_wall_line(min(f, cut.y - f), 0.035, pixel);
		}
	}
	if (panel.x > 0.0 || panel.y > 0.0) {
		vec2 lo = vec2(hole.x, panel.x > 0.0 ? hole.y - 0.08 - panel.x : hole.w + 0.1), hi = vec2(hole.z, lo.y + max(panel.x, panel.y));
		vec2 in_ = min(p - lo, hi - p);
		float edge = min(in_.x, in_.y);
		if (edge > -0.04) {
			color *= 1.0 - 0.45 * anka_wall_line(abs(edge), 0.03, pixel);
			if (edge > 0.09) {
				vec2 q = (p - lo) * mat2(vec2(0.7071, 0.7071), vec2(-0.7071, 0.7071)) / 0.13;
				vec2 bar = smoothstep(vec2(0.30), vec2(0.42), abs(fract(q) - 0.5));
				float web = mix(max(bar.x, bar.y), 0.5, smoothstep(0.02, 0.06, pixel));
				color *= mix(0.52, 1.0, web);
			} else if (edge > 0.0) color *= 1.0 - 0.35 * anka_wall_line(abs(edge - 0.09), 0.02, pixel);
		}
	}
}

// How much is made of relief that is finer than a shadow in the picture, and of any relief past `anka_front_shade`, where cells throw none: thin shadows under ledges and sills and beside
// pillars, darker corners, pale worn edges, and plaster that no trowel leaves quite flat. 0 for places that were judged without. See fronts.gd, carved().
#ifdef ANKA_PLAIN
const float anka_front_carved = 0.0;
#else
uniform float anka_front_carved : hint_range(0.0, 2.0) = 0.0;
#endif
// Which scan lends its unevenness to all walls, smooth ones too, -1 for none, and its mean green.
#ifdef ANKA_PLAIN
const vec2 anka_front_uneven = vec2(-1.0, 1.0);
#else
uniform vec2 anka_front_uneven = vec2(-1.0, 1.0);
#endif
const float ANKA_OVER[8] = float[8](0.0, 0.08, 0.15, 0.25, 0.4, 0.6, 0.8, 1.1);

// Share of a pixel at `x` that lies between `a` and `b`, metres. A thin shadow fades with distance in place of flickering.
float anka_between(float x, float a, float b, float pixel) {
	float half_ = max(pixel, 0.004) * 0.5;
	return clamp((min(x + half_, b) - max(x - half_, a)) / (2.0 * half_), 0.0, 1.0);
}

// Something `stands` out of the wall `off` metres away, on the side of the sun if `reach` is above zero: metres of shadow for each that it stands out. x: that shadow, y: the dark in the corner.
void anka_beside(inout vec2 dark, float off, float stands, float reach, float pixel) {
	if (stands <= 0.0) return;
	dark.x = max(dark.x, anka_between(off, 0.0, stands * max(reach, 0.0), pixel));
	float deep = stands * 0.9 + 0.03;
	dark.y = max(dark.y, step(-0.5 * pixel, off) * exp(-max(off, 0.0) / deep) * min(1.0, 2.0 * deep / max(pixel, 1e-4)) * 0.5);
}

// How much of the sun and of the sky reaches a point of the wall itself, past what its own cell and the ones beside and over it put before it. `p` in its cell of `size`, `sun` the way to the
// sun along the wall, up and out of it, `beside` the word of tools/fronts/beside.py, `all`: also what throws a real shadow near by.
vec2 anka_carved(vec2 p, vec2 size, vec3 sun, int kind, int beside, vec4 hole, bool open, bool all, vec2 pixel) {
	vec4 t1 = texelFetch(anka_front_kinds, ivec2(1, kind), 0), t5 = texelFetch(anka_front_kinds, ivec2(5, kind), 0), t6 = texelFetch(anka_front_kinds, ivec2(6, kind), 0), t8 = texelFetch(anka_front_kinds, ivec2(8, kind), 0);
	vec4 pil = texelFetch(anka_front_kinds, ivec2(15, kind), 0), course = texelFetch(anka_front_kinds, ivec2(16, kind), 0), cor = texelFetch(anka_front_kinds, ivec2(17, kind), 0), rib = texelFetch(anka_front_kinds, ivec2(19, kind), 0);
	float lean = 1.0 / max(sun.z, 0.05), fall = clamp(sun.y * lean, 0.0, 6.0), slide = clamp(sun.x * lean, -6.0, 6.0);
	// The sun to the left throws shadows to the right.
	float right = -slide, left = slide;
	vec2 dark = vec2(0.0);
	bool before = p.x > hole.x && p.x < hole.z;
	// What hangs over the head of the cell: the one above, a strip of another kind, or the next storey of this one.
	float over = ANKA_OVER[(beside >> 8) & 7];
	if (over <= 0.0) over = t5.x > 0.0 ? t5.y : 0.0;
	if (all || over < 0.13) anka_beside(dark, size.y - p.y, over, fall, pixel.y);
	if (all && t1.y > 0.0 && before) anka_beside(dark, size.y - t6.w - p.y, t1.y, fall, pixel.y);
	if (t8.x > 0.0 && (all || t8.y < 0.13)) anka_beside(dark, size.y - t8.x - p.y, t8.y, fall, pixel.y);
	if (all && cor.x > 0.0) anka_beside(dark, size.y - cor.x - p.y, cor.y * 0.6, fall, pixel.y);
	if (course.y > 0.0 && (all || course.z < 0.13)) anka_beside(dark, (course.x < 0.0 ? course.x + size.y : course.x) - p.y, course.z, fall, pixel.y);
	if (open) {
		// A sill and the frame of stone round a window.
		if (hole.y > 0.3 && t1.y <= 0.0 && p.x > hole.x - 0.05 && p.x < hole.z + 0.05) anka_beside(dark, hole.y - 0.06 - p.y, 0.06, fall, pixel.y);
		if (t8.z > 0.0 && p.y > hole.y - 0.05 && p.y < hole.w + t8.z * 1.3) {
			anka_beside(dark, p.x - hole.z - t8.z, 0.05, right, pixel.x);
			anka_beside(dark, hole.x - t8.z - p.x, 0.05, left, pixel.x);
		}
		// A window without one is a hole with edges: the dark behind them is seen from afar as a thin line.
	}
	if (pil.x > 0.0) {
		anka_beside(dark, p.x - pil.x * 0.5, pil.y, right, pixel.x);
		anka_beside(dark, size.x - pil.x * 0.5 - p.x, pil.y, left, pixel.x);
	}
	if (rib.x > 0.0) {
		float wide = max(rib.z, rib.y) * 0.5;
		anka_beside(dark, p.x - size.x * 0.5 - wide, pil.y, right, pixel.x);
		anka_beside(dark, size.x * 0.5 - wide - p.x, pil.y, left, pixel.x);
	}
	if (t6.x > 0.0 && (all || t6.y < 0.13)) {
		anka_beside(dark, p.x - t6.x * 0.5, t6.y, right, pixel.x);
		anka_beside(dark, size.x - t6.x * 0.5 - p.x, t6.y, left, pixel.x);
	}
	if (all) {
		anka_beside(dark, p.x, float(beside & 15) * 0.06, right, pixel.x);
		anka_beside(dark, size.x - p.x, float((beside >> 4) & 15) * 0.06, left, pixel.x);
	}
	return vec2(1.0 - dark.x * min(anka_front_carved, 1.0), 1.0 - dark.y * anka_front_carved);
}

// Plaster as a hand leaves it: waves of a metre or two that only a low sun shows, and a little paler or darker with them. Corners and the upper edges of ledges are worn and catch the light.
// `edge`: metres to the nearest of those.
void anka_handmade(inout vec3 color, inout vec2 tilt, vec2 along, float edge, float pixel) {
	if (anka_front_uneven.x >= 0.0) {
		vec2 wave = texture(anka_front_relief, vec3(along / 9.3 + 0.17, anka_front_uneven.x)).rg * 2.0 - 1.0;
		float tone = texture(anka_front_skin, vec3(along.yx / vec2(13.7, 15.1) + 0.31, anka_front_uneven.x)).g;
		if (anka_front_true) tone = pow(tone, 2.2);
		tilt += wave * 0.5 * anka_front_carved;
		color *= 1.0 + clamp(tone / max(anka_front_uneven.y, 0.01) - 1.0, -0.5, 0.5) * 0.11 * anka_front_carved;
	}
	color *= 1.0 + 0.3 * min(anka_front_carved, 1.0) * anka_between(edge, 0.0, 0.03, pixel);
}

#ifdef ANKA_FITTED
// What hangs on a wall without windows, see `Fronts.fitted`: a rain pipe on its collars, or the caps of kitchen fans, one a storey, with the run that each leaves. `p` in its cell of `size`,
// `along` metres along the wall and up, `sun` the way to the sun along the wall, up and out of it. `reached`: how much of the sun and of the sky gets there.
void anka_fitted(inout vec3 color, inout vec2 tilt, inout float rough, inout vec2 reached, vec2 p, vec2 size, vec2 along, vec3 sun, vec2 pixel) {
	if (size.x < 1.7 || size.y < 2.3) return;
	// It asks where along the wall the cell begins, so all storeys over each other say the same.
	float column = floor((along.x - p.x) * 2.0 + 0.5), a = anka_dice(vec2(column, 61.0)), b = anka_dice(vec2(column, 67.0));
	vec2 slide = sun.xy / max(sun.z, 0.12);
	if (a < 0.46) {
		float x = p.x - (b < 0.5 ? 0.32 : size.x - 0.32), y = abs(mod(p.y, size.y * 0.5) - size.y * 0.25);
		float collar = anka_between(y, -0.025, 0.025, pixel.y), r = 0.055 + 0.014 * collar;
		float pipe = anka_between(x, -r, r, pixel.x), shadow = anka_between(x + clamp(slide.x, -5.0, 5.0) * 0.1, -r, r, pixel.x);
		reached.x *= 1.0 - shadow * (1.0 - pipe) * step(0.0, sun.z);
		reached.y *= 1.0 - 0.4 * (1.0 - pipe) * exp(-max(abs(x) - r, 0.0) / 0.07) * min(1.0, 0.14 / max(pixel.x, 1e-4));
		tilt.x = mix(tilt.x, clamp(x / r, -1.0, 1.0) * 1.7 * min(1.0, 0.05 / max(pixel.x, 1e-4)), pipe);
		color *= mix(1.0, 1.04 - 0.3 * collar, pipe);
		rough = mix(rough, 0.45, pipe);
	} else if (a > 0.76 && size.y < 3.7) {
		vec2 q = p - vec2(mix(0.6, size.x - 0.6, b), size.y - 0.46);
		float wide = max(max(pixel.x, pixel.y), 0.004), round_ = length(q), cap = (1.0 - smoothstep(0.095 - wide * 0.5, 0.095 + wide * 0.5, round_)) * min(1.0, 0.19 / wide);
		float shadow = (1.0 - smoothstep(0.08, 0.1 + wide, length(q + clamp(slide, vec2(-2.5), vec2(2.5)) * 0.07))) * min(1.0, 0.19 / wide);
		// Steam and grease run down from it.
		float run = exp(-abs(q.x + 0.02 * sin(q.y * 9.0)) / 0.05) * step(q.y, 0.0) * smoothstep(-1.5, -0.05, q.y) * min(1.0, 0.1 / wide);
		color *= 1.0 - run * (1.0 - cap) * vec3(0.2, 0.22, 0.26);
		reached.x *= 1.0 - shadow * (1.0 - cap) * step(0.0, sun.z);
		// A hood over the upper half, dark slats under it.
		color = mix(color, mix(vec3(0.5, 0.5, 0.48), vec3(0.03), (1.0 - smoothstep(-0.012, 0.012, q.y)) * (1.0 - smoothstep(0.07, 0.085, round_))), cap);
		tilt = mix(tilt, q / 0.095 * step(0.0, q.y), cap);
	}
}
#endif

// The other side of the street in a pane: the sky alone is not what a shop window shows. x: metres to the houses across, 0 for none, y: how high they are.
uniform vec2 anka_front_across = vec2(0.0);
uniform vec3 anka_front_across_tone = vec3(0.4, 0.36, 0.3);
// Boards over shops, `rows` below each other, each eight times as wide as high: how one looks, and in alpha how much of itself every spot shines at night. See boards.gd.
// At a clamped corner both UV derivatives can vanish. On llvmpipe an anisotropic
// sample here can be non-finite and blacken a whole car through the street probe.
uniform sampler2D anka_front_words : source_color, filter_linear_mipmap, repeat_disable, hint_default_black;
uniform float anka_front_word_rows = 0.0;
// How strongly lettering that shines at night burns by day as well, against the light outside.
uniform float anka_front_sign_day = 0.0;
// What is sold under each of them: the layer of the pictures of goods, below zero for anything.
uniform int anka_front_trade[96];
// Walls of shelves, 2.4 m square, and what stands at the front of a shop, 1.6 by 1.2 m, drawn by recipes/goods. How many there are.
uniform sampler2DArray anka_front_goods : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2DArray anka_front_stands : source_color, filter_linear_mipmap, repeat_disable;
uniform float anka_front_goods_kinds = 0.0;
// Trades where people sit and eat, a bit for each: tables in place of shelves in the middle, and plain walls at the sides.
uniform int anka_front_eats = 0;
// Whole rooms and guests are two more pictures, and the simple renderer, which is the browser's, has no place left for them. The word is in every program from the start, also in those that a place
// makes of this text: whoever gave a wall another shader once the pictures are read would throw away what the place wrote, and make one more program while somebody plays.
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
#ifndef ANKA_PLAIN
#include "../fronts/rooms.gdshaderinc"
#endif
#endif

// Plain enough for tools/finish to work out as well, which sets tables before the shop that sells coffee.
int anka_row(float seed) { return int(fract(seed * 3.0) * anka_front_word_rows * 0.9999); }
#include "../lighting/window_tones.gdshaderinc"
// How warm the lamps of each trade are: 1 as in a bakery, 0 as in a pharmacy.
uniform float anka_front_warm[16];

// The colour and strength of the lamps in a shop. `trade` below zero: anything.
vec3 anka_shop_lamp(int trade, float seed) {
	float dice = anka_dice(vec2(seed * 613.0, seed * 271.0 + 18.0));
	float warm = clamp((trade >= 0 ? anka_front_warm[min(trade, 15)] : 0.5) + (dice - 0.5) * 0.35, 0.0, 1.0);
	return mix(LAMPS[2], LAMPS[0], warm) * mix(0.65, 1.15, fract(dice * 7.0));
}

// Two rows of lamps under the ceiling, the second one weaker: bright in the middle, dim in corners and along the back.
float anka_shop_fall(vec3 at, vec3 size) {
	vec3 a = at - vec3(size.x * 0.5, size.y * 0.93, size.z * 0.2), b = at - vec3(size.x * 0.5, size.y * 0.93, size.z * 0.6);
	a.x *= 0.7;
	b.x *= 0.7;
	return 0.16 + 1.5 / (1.0 + 0.42 * dot(a, a)) + 0.75 / (1.0 + 0.42 * dot(b, b));
}


// How far a pane mirrors the houses that really stand there, read from the map of heights in environment/field.gdshaderinc, and not a street that is the same everywhere. 0 to 1.
#ifdef ANKA_PLAIN
const float anka_front_mirrors = 0.0;
#else
uniform float anka_front_mirrors : hint_range(0.0, 1.0) = 0.0;
#endif

// What stands where a pane at `world` looks, `way` being where its mirror image comes from. rgb: its light, a: how much of the sky it hides.
vec4 anka_skyline(vec3 world, vec3 way, float ground) {
	const float FAR[10] = float[10](10.0, 16.0, 25.0, 39.0, 60.0, 92.0, 140.0, 205.0, 300.0, 430.0);
	float flat_ = max(length(way.xz), 0.05), slope = way.y / flat_;
	vec2 to = way.xz / flat_;
	for (int i = 0; i < 10; i++) {
		vec3 at = world + vec3(to.x, slope, to.y) * FAR[i];
		float up = at.y - ground;
		// Nothing in a town of homes is higher.
		if (up > 160.0 || up < -2.0) break;
		// The wide map alone: the finer one near the eye ends before the houses across begin.
		vec2 uv = (at.xz - anka_field_far_frame.xy) * anka_field_far_frame.z + 0.5;
		if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) break;
		float high = textureLod(anka_field_far, uv, 0.0).z;
		float soft = 0.4 + 0.035 * FAR[i], there = high < 2.5 ? 0.0 : smoothstep(up - soft, up + soft, high);
		if (there <= 0.02) continue;
		// Its front looks this way. One that faces the sun is as light as the sky, one in the shade is not.
		vec2 wall = vec2(at.x * to.y - at.z * to.x, up);
		float house = anka_dice(floor(vec2(wall.x / 9.0, FAR[i])));
		vec3 tone = anka_front_across_tone * mix(0.65, 1.15, house);
		vec2 u = vec2(fract(wall.x / 2.9 + house), fract(wall.y / 3.3));
		float hole = smoothstep(0.18, 0.3, u.x) * smoothstep(0.82, 0.7, u.x) * smoothstep(0.24, 0.34, u.y) * smoothstep(0.84, 0.74, u.y);
		tone = mix(tone, vec3(0.07, 0.08, 0.09), hole * 0.7 * smoothstep(0.1, 0.6, slope + 0.5));
		return vec4(anka_front_outside * tone * (0.34 + 0.9 * max(-dot(to, anka_front_sun.xz), 0.0)), there);
	}
	return vec4(0.0);
}

// What a pane mirrors of the street, and how much of the sky it hides. `d` looks into the wall, `m` metres along the wall and over the ground.
vec4 anka_across(vec3 d, vec2 m, float seed, vec3 lamps) {
	if (anka_front_across.x <= 0.0) return vec4(0.0);
	// By night the lamps that light this wall light that one too, up to where they hang.
	vec3 outside = anka_front_outside + lamps * 0.9;
	float z = max(d.z, 0.05), t = anka_front_across.x / z;
	vec2 at = m + d.xy * t;
	// Pavement and road before the houses. A mirror of this kind is a little soft.
	if (at.y < 0.0) return vec4(outside * mix(0.13, 0.27, smoothstep(0.75, 0.9, (m.y / max(-d.y, 1e-3)) * z / anka_front_across.x)), 1.0);
	float house = floor(at.x / 6.3), high = anka_front_across.y * (0.7 + 0.6 * anka_dice(vec2(house, 3.0)));
	vec3 tone = anka_front_across_tone * mix(0.7, 1.25, anka_dice(vec2(house, 9.0)));
	vec2 u = vec2(fract(at.x / 2.1), fract(at.y / 3.4));
	float hole = smoothstep(0.2, 0.26, u.x) * smoothstep(0.8, 0.74, u.x) * smoothstep(0.25, 0.3, u.y) * smoothstep(0.82, 0.77, u.y);
#ifdef ANKA_SHOPS
	tone = mix(tone, vec3(0.06), hole * 0.22);
#else
	tone = mix(tone, vec3(0.06), hole * 0.6);
#endif
	// The nearer trees stand before them.
	float crown = smoothstep(0.47, 0.6, anka_soft(at * vec2(0.17, 0.26) + 31.0) * 0.75 + anka_soft(at * 1.3) * 0.25) * smoothstep(2.0, 3.6, at.y);
	tone = mix(tone, vec3(0.05, 0.08, 0.025), crown);
	return vec4(outside * 0.55 * tone, max(smoothstep(high + 0.25, high - 0.25, at.y), crown * smoothstep(9.5, 7.0, at.y)));
}

// The same with the houses that stand there. `right` and `out_`: along the wall and out of it, in the world. `lean`: how the pane hangs, which moves what it shows by twice as much.
vec3 anka_pane_at(vec3 d, vec2 m, float share, float seed, vec3 lamps, vec3 world, vec3 right, vec3 out_, float ground, vec2 lean, out float mirror) {
	bool real = anka_front_mirrors > 0.0 && anka_field_far_frame.z > 0.0 && m.y > 3.0;
	// The street that is the same everywhere takes more than all the houses. It is worked out only where some of it is left.
	vec4 street = real && anka_front_mirrors > 0.99 ? vec4(0.0) : anka_across(d, m, seed, lamps);
	if (real) {
		vec3 way = right * (d.x + 2.0 * lean.x * d.z) + vec3(0.0, d.y + 2.0 * lean.y * d.z, 0.0) + out_ * d.z;
		street = mix(street, anka_skyline(world, way, ground), anka_front_mirrors);
	}
	float grazing = pow(1.0 - clamp(d.z, 0.0, 1.0), 5.0);
	mirror = share * (1.0 - street.a);
	// The sky in a mirror is a small picture, in which the glare round the sun runs over much of it. A whole front was as pale as its walls then.
	if (anka_front_mirrors > 0.0) mirror *= 1.0 - 0.62 * anka_front_mirrors * pow(max(dot(vec3(dot(anka_front_sun, right), anka_front_sun.y, dot(anka_front_sun, out_)), d), 0.0), 3.0);
	return street.rgb * street.a * mix(share, 1.0, grazing);
}

// Glass over what lies behind it: how strongly it mirrors what stands across, and what is left of the sky in it. Changes `mirror` to that.
vec3 anka_pane(vec3 d, vec2 m, float share, float seed, vec3 lamps, out float mirror) {
	vec4 street = anka_across(d, m, seed, lamps);
	float grazing = pow(1.0 - clamp(d.z, 0.0, 1.0), 5.0);
	mirror = share * (1.0 - street.a);
	return street.rgb * street.a * mix(share, 1.0, grazing);
}

// A shop's board. `q` from 0 to 1 across and up, `size` in metres. Its alpha is what it shines by night.
vec4 anka_board(vec2 q, vec2 size, float seed) {
	if (anka_front_word_rows <= 0.0) {
		float a = anka_dice(vec2(seed * 311.0, 2.0));
		vec3 board = a < 0.3 ? vec3(0.55, 0.03, 0.03) : (a < 0.5 ? vec3(0.02, 0.12, 0.35) : (a < 0.65 ? vec3(0.02, 0.25, 0.10) : (a < 0.8 ? vec3(0.75, 0.42, 0.02) : vec3(0.75))));
		return vec4(board, step(anka_dice(vec2(seed * 311.0, 5.0)), 0.8) * 0.9);
	}
	// Writing keeps to the middle 4.6 heights of its row. A shorter board shows all of it smaller, and its ground goes on above and below.
	float shrink = max(1.0, 4.6 * size.y / max(size.x, 0.01));
	vec2 uv = vec2((q.x - 0.5) * size.x / size.y * shrink / 8.0 + 0.5, 0.5 - (q.y - 0.5) * shrink);
	uv = clamp(uv, vec2(0.004, 0.03), vec2(0.996, 0.97));
	return texture(anka_front_words, vec2(uv.x, (float(anka_row(seed)) + uv.y) / anka_front_word_rows));
}

// A blind before a window or a balcony, faded by as many years as it hangs there.
vec3 anka_blind(float a, float b) { return mix(a < 0.6 ? vec3(0.36, 0.27, 0.15) : vec3(0.16, 0.26, 0.22), vec3(0.40, 0.385, 0.35), 0.15 + 0.7 * b); }

// Whether this cell has what people add: `option` 2 cloths, 3 pots, 4 a blind, 5 bars. An index into a vector is more than some drivers know.
bool anka_added(int kind, int option, float seed) {
	vec4 share = texelFetch(anka_front_kinds, ivec2(12, kind), 0);
	return anka_dice(vec2(seed * 557.0, 9.0 + float(option))) <= (option == 2 ? share.x : (option == 3 ? share.y : (option == 4 ? share.z : share.w)));
}

// 1 for an opening where people put things of their own, 0 for the glass of an office.
float anka_home(int kind) { return step(0.001, dot(texelFetch(anka_front_kinds, ivec2(12, kind), 0), vec4(1.0))); }

// How much daylight a curtain behind glass throws back, as a share of what it gets outside: see Fronts.lived.
uniform float anka_front_curtains = 0.16;
// How much the glass of one window differs from the next.
uniform float anka_front_sorts : hint_range(0.0, 1.0) = 0.0;

// The coating of this window's glass: people replace single panes, and no delivery is quite like the one before.
// Where nobody lives (see anka_home) it was all put in at once.
float anka_sort(float share, float seed, int kind) { return share * (1.0 + anka_front_sorts * mix(0.12, 1.0, anka_home(kind)) * (1.5 * anka_dice(vec2(seed * 443.0, 8.0)) - 0.75)); }

#ifdef ANKA_LIVED
// Lays `tone` over what lies there, where it covers `share` of the pixel.
void anka_lay(inout vec4 over, vec3 tone, float share) { over = mix(over, vec4(tone, 1.0), share); }

// What people have put into an opening and before it, which the cells near by have as geometry: the unit of an air conditioner, pots, washing, a blind, bars. Drawn by the same dice and of the
// same size (cells.gd), each on the plane where it stands, as coverage of a pixel: nothing in it is a point that could crawl. rgb: its colour times a, a: how much it hides.
// `d` looks into the wall, `bars` is their colour, `front`: how much of it stands at the edge of a balcony, where the light is that of outside.
vec4 anka_lived(vec2 p, vec3 d, vec2 size, int kind, float seed, vec4 t0, vec4 t1, float units, vec3 bars, vec2 pixel, out float front) {
	vec4 over = vec4(0.0), share = texelFetch(anka_front_kinds, ivec2(12, kind), 0);
	front = 0.0;
	float l = t0.x, r = size.x - t0.y, top = size.y - t0.w - 0.02, most = max(pixel.x, pixel.y);
	bool stands = t1.y > 0.6 || t1.x > 0.6;
	float low = t1.y > 0.6 ? 0.02 : t0.z, edge = t1.y > 0.6 ? t1.y : 0.0;
	vec2 lean = clamp(d.xy / d.z, vec2(-5.0), vec2(5.0));
	if (units > 0.0 && anka_dice(vec2(seed * 771.0, 4.0)) <= units) {
		bool laid = t1.x > 0.7 || t1.y > 0.7;
		float foot = laid ? 0.08 + (t1.y > 0.7 ? 0.02 : t0.z) : max(t0.z - 0.85, 0.25);
		vec2 q = p - lean * (t1.x > 0.7 ? 0.45 - t1.x : (laid ? 0.42 : 0.36)) - vec2(l + 0.52, foot + 0.28);
		float fan = clamp((0.23 - length(q + vec2(0.08, 0.0))) / most + 0.5, 0.0, 1.0);
		anka_lay(over, vec3(0.69) * (1.0 - 0.5 * fan), anka_between(q.x, -0.4, 0.4, pixel.x) * anka_between(q.y, -0.28, 0.28, pixel.y));
	}
	if (share.x + share.y + share.z + share.w <= 0.0) return over;
	// What lies deeper than the wall ends where the opening does.
	float whole = t1.y > 0.6 ? 1.0 : anka_between(p.x, l, r, pixel.x) * anka_between(p.y, t0.z, size.y - t0.w, pixel.y);
	float mean = smoothstep(0.16, 0.5, pixel.x);
	if (anka_added(kind, 3, seed)) {
		vec2 q = p - lean * (stands ? edge - 0.24 : 0.13);
		float many = stands ? 3.0 : 2.0, t = (q.x - l - 0.18) / max(r - l - 0.36, 0.3), i = clamp(floor((t - 0.08) / 0.285 + 0.5), 0.0, many);
		float big = stands ? (i < 0.5 ? 1.0 : (i < 1.5 ? 0.75 : (i < 2.5 ? 1.15 : 0.85))) : 0.6;
		q -= vec2(l + 0.18 + (0.08 + 0.285 * i) * max(r - l - 0.36, 0.3), low);
		float piece = i * 3.0, a = anka_dice(vec2(seed * 389.0 + piece, 2.0));
		anka_lay(over, mix(vec3(0.36, 0.15, 0.08), vec3(0.42, 0.41, 0.38), step(0.55, a)), whole * anka_between(q.x, -0.1 * big, 0.1 * big, pixel.x) * anka_between(q.y, 0.0, 0.2 * big, pixel.y));
		// Leaves, as a tuft that is thin at its rim.
		float tuft = 1.0 - length((q - vec2(0.0, 0.42 * big)) / (vec2(0.19, 0.27) * big + most * 0.25));
		anka_lay(over, mix(vec3(0.045, 0.11, 0.03), vec3(0.13, 0.22, 0.05), a), whole * clamp(tuft * 2.2, 0.0, 0.85));
	}
	if (stands && anka_added(kind, 2, seed)) {
		vec2 q = p - lean * (edge - 0.32) - vec2(l + 0.2, low + 1.87);
		float wide = max(r - l - 0.4, 0.3), i = clamp(floor(q.x / wide * 7.0), 0.0, 6.0);
		const float drops[7] = float[7](0.62, 0.86, 0.5, 0.95, 0.7, 0.42, 0.8);
		const float halves[7] = float[7](0.2, 0.17, 0.24, 0.16, 0.22, 0.13, 0.19);
		float piece = floor((l + 0.2 + (i + 0.5) / 7.0 * wide) / 0.31 + 0.5);
		float a = anka_dice(vec2(seed * 389.0 + piece, 2.0)), b = anka_dice(vec2(seed * 389.0 + piece, 7.0)), own = q.x - (i + 0.5) / 7.0 * wide;
		// From where no cloth can be told from the next, they are one strip of what they are together.
		vec3 tone = mix(b > 0.6 ? vec3(0.62, 0.61, 0.58) : vec3(a, b, anka_dice(vec2(seed * 389.0 + piece, 12.0))) * 0.45 + 0.03, vec3(0.37, 0.36, 0.35), mean * 0.8);
		float hangs = mix(anka_between(own, -halves[int(i)], halves[int(i)], pixel.x), min(2.62 / wide, 1.0) * anka_between(q.x, 0.0, wide, pixel.x), mean);
		float cloth = whole * hangs * anka_between(q.y, -mix(drops[int(i)], 0.69, mean), 0.0, pixel.y);
		anka_lay(over, tone, cloth);
		front = max(front, cloth);
	}
	if (anka_added(kind, 4, seed)) {
		vec2 q = p - lean * (stands ? edge - 0.1 : min(0.03 - t1.x, 0.02));
		float a = anka_dice(vec2(seed * 389.0, 2.0)), blind = whole * anka_between(q.x, l + 0.04, r - 0.04, pixel.x) * anka_between(q.y, top - (stands ? 1.35 : 0.73), top, pixel.y);
		anka_lay(over, anka_blind(a, anka_dice(vec2(seed * 389.0, 7.0))) * 0.88, blind);
		front = max(front, blind);
	}
	if (anka_added(kind, 5, seed)) {
		vec2 q = p - lean * (stands ? edge - 0.05 : 0.05);
		float from = stands && t1.z > 0.5 ? low + t1.w + 0.04 : t0.z + 0.02, high = q.y - from, full = max(top - from, 0.3);
		float steel = max(anka_stripe(q.x, 0.11, 0.022, pixel.x), max(anka_between(high, 0.35 * full - 0.015, 0.35 * full + 0.015, pixel.y), anka_between(high, 0.99 * full - 0.015, 0.99 * full + 0.015, pixel.y)));
		anka_lay(over, bars, steel * anka_between(q.x, l + 0.02, r - 0.02, pixel.x) * anka_between(high, 0.0, full, pixel.y));
	}
	return over;
}
#endif

// Where no shop writes anything, its field is painted like a wall.
vec4 anka_unsigned(vec4 board, float seed, float share) {
	return anka_dice(vec2(seed * 659.0, 3.0)) < share ? board : vec4(mix(vec3(0.42, 0.40, 0.36), vec3(0.62, 0.61, 0.58), anka_dice(vec2(seed * 659.0, 6.0))), 0.0);
}

// Panes folded into flat pyramids: how far a normal leans along the wall and up. `slope` in radians.
vec2 anka_facet(vec2 m, float slope, vec2 size) {
	vec2 q = m / size;
	q.x += 0.5 * mod(floor(q.y), 2.0);
	vec2 p = fract(q) - 0.5;
	return slope * (abs(p.x) > abs(p.y) ? vec2(sign(p.x), 0.0) : vec2(0.0, sign(p.y)));
}

// One of the two sets of bills, `nth` 0 or 1.
void anka_bill(inout vec3 color, vec2 along, float high, float pixel, float nth) {
	vec2 cell = vec2(0.62, 0.8), q = (vec2(along.x + nth * 0.31, high - 0.7 + nth * 0.2)) / cell;
	vec2 id = floor(q), dice = vec2(anka_dice(id + 3.0 + nth * 9.0), anka_dice(id + 11.0 + nth * 9.0));
	// They come in clusters.
	if (dice.x > anka_front_bills * smoothstep(0.45, 0.8, anka_soft(vec2(along.x * 0.21, nth * 4.0)))) return;
	vec2 size = mix(vec2(0.10, 0.07), vec2(0.21, 0.29), dice.y);
	vec2 at = (fract(q) - 0.5) * cell - (vec2(dice.y, dice.x) - 0.5) * 0.12;
	at = vec2(at.x + at.y * (dice.x - 0.5) * 0.2, at.y);
	vec2 off = abs(at) - size;
	if (max(off.x, off.y) > 0.0) return;
	vec3 paper = mix(vec3(0.62, 0.60, 0.55), 0.25 + 0.5 * vec3(anka_dice(id + 21.0), anka_dice(id + 22.0), anka_dice(id + 23.0)), step(0.5, dice.y) * 0.7);
	float line = step(0.45, fract(at.y / 0.035)) * step(abs(at.x), size.x * 0.8) * step(at.y, size.y * 0.55);
	float torn = smoothstep(0.25, 0.3, anka_soft(along * 9.0 + id));
	color = mix(color, paper * mix(1.0, 0.45, line * step(pixel, 0.012) + 0.35 * line * step(0.012, pixel)), torn * 0.9);
}

// Bills and stencils, at the height of a hand, where a wall offers nothing else. `high`: metres over the ground.
// Two calls and no loop: with `for (int i = 0; i < 2; i++)` around them, the depth-only and the shadow program of a wall linked in Chrome
// (ANGLE over an NVIDIA driver, WebGL 2) and then drew nothing, without any error. Godot leaves this text in those programs, where it has
// no effect, and draws the colour of a wall without writing depth: so near walls were painted over by whatever lay behind them.
void anka_bills(inout vec3 color, vec2 along, float high, float pixel) {
	if (anka_front_bills <= 0.0 || high < 0.7 || high > 2.3 || pixel > 0.05) return;
	anka_bill(color, along, high, pixel, 0.0);
	anka_bill(color, along, high, pixel, 1.0);
}


// Off for places that were judged without: how much of the sky a room gets through its own window, 1 as it is. Rooms fell off to black a step behind the glass.
uniform float anka_front_daylight = 0.0;
// Shares of rooms with a warm, a neutral and a cold lamp, and the share of floors of a large building where nobody is in at night.
uniform vec3 anka_front_tones = vec3(0.5, 0.36, 0.14);
uniform float anka_front_floors = 0.0;
uniform float anka_front_homes = 1.0;
// 1: windows keep their light where a pixel holds a good part of one, and turn into the mean of a wall past that.
uniform float anka_front_afar = 0.0;
// 1 at night: what lamps in a street throw back does not reach roofs, and hardly the storeys high above it. 0 lights a tower alike from foot to top.
uniform float anka_front_dusk = 0.0;

float anka_dusk(float up, float high) {
	return mix(1.0, (0.22 + 0.78 * exp(-max(high - 9.0, 0.0) / 16.0)) * mix(1.0, 0.4, clamp(up, 0.0, 1.0)), anka_front_dusk);
}

// What a pane lets through. Its colour is that of its mirror and its edge: looked through once, clear glass takes a tenth and hardly tints.
vec3 anka_through(vec4 tint) {
	float most = max(max(tint.r, tint.g), max(tint.b, 1e-3));
	// That is for lamps by night. By day a room behind dark glass is as dark as the glass says: it was twice too light.
	return mix(tint.rgb, mix(vec3(1.0), tint.rgb / most, 0.35) * pow(most, 0.35), anka_front_afar * smoothstep(0.02, 0.15, anka_front_lit)) * (1.0 - tint.a);
}

// What a window of `size.x` by `size.y` lets in, `z` metres behind it, as a share of the light outside: the part of the room's view that is sky, and what the
// walls throw back.
float anka_day_in(vec2 size, float z) {
	float a = size.x * size.y * 0.5;
	return 0.30 * a / (a + PI * z * z) + 0.028;
}

// Some floors are dark from end to end: an office after hours, flats not yet let. Told by height and by some forty metres of wall.
float anka_floor_in(vec2 along) {
	if (anka_front_floors <= 0.0) return 1.0;
	float d = anka_dice(vec2(floor(along.y / 3.3) * 1.7 + 0.3, floor(along.x / 41.0) * 3.1));
	return d < anka_front_floors ? 0.12 : (1.0 - 0.12 * anka_front_floors) / (1.0 - anka_front_floors);
}

// A lamp at home. Bright ones lose their colour in a picture, and those of whoever wants more light than one bulb need a deeper one to be seen as warm.
vec3 anka_home_tone(int k) {
	return anka_window_tone(k, anka_front_afar);
}

// The lamp of a room, by the same dice as the room itself.
vec3 anka_room_lamp(float seed) {
	vec2 id = vec2(seed * 917.0, seed * 331.0 + 3.0);
	float c = anka_dice(id + 9.7), e = anka_dice(id + 17.3);
	return anka_home_tone(e < anka_front_tones.x ? 0 : (e < anka_front_tones.x + anka_front_tones.y ? 1 : 2)) * (anka_front_lamp * anka_front_homes * (0.45 + 0.9 * c));
}

// How bright a cell of `size` with that much glass looks by night from so far that its room is not seen: a pixel wide, metres.
vec3 anka_cell_glow(vec2 size, float glass, float seed, float share, float pixel) {
	float on = step(anka_dice(vec2(seed * 917.0, seed * 331.0 + 3.0)), share);
	vec3 mean = (anka_home_tone(0) * anka_front_tones.x + anka_home_tone(1) * anka_front_tones.y + anka_home_tone(2) * anka_front_tones.z) * anka_front_lamp * anka_front_homes * 0.9 * share;
	return mix(anka_room_lamp(seed) * on, mean, smoothstep(0.9, 2.2, pixel / max(min(size.x, size.y), 0.5))) * glass * 0.42;
}

// Daylight `z` metres behind a shop's pane, as a share of the light outside.
float anka_shop_day(vec2 size, float z) {
	return mix(0.15 * exp(-0.35 * z) + 0.10, anka_day_in(size * 1.4, z) + 0.085, anka_front_daylight);
}

// Where `x` metres along a room lie in its picture. A room wider than that shows its rim again, turned round, and `whole` is 0 there: chairs and people stand there once.
float anka_room_along(float x, float wide, float dice, out float whole) {
	float u = (x - wide * 0.5) / 4.8 + 0.5 + (dice - 0.5) * 0.12;
	// Long halls repeat it. Every second one is turned round.
	float part = wide > 7.2 ? floor(u) : 0.0;
	u -= part;
	whole = step(0.0, u) * step(u, 1.0);
	u = 1.0 - abs(1.0 - abs(u));
	return fract(dice * 3.0) < 0.5 != (mod(part, 2.0) > 0.5) ? 1.0 - u : u;
}

// How much more than one drawn curtain is made of a window at home: veils, blinds, two halves that hang as they were left, in the colours that people buy. 0 for places that were judged without.
#ifdef ANKA_PLAIN
const float anka_front_dressed = 0.0;
#else
uniform float anka_front_dressed : hint_range(0.0, 1.0) = 0.0;
#endif
const vec3 CLOTHS[8] = vec3[8](vec3(0.52, 0.505, 0.47), vec3(0.46, 0.41, 0.33), vec3(0.36, 0.30, 0.22), vec3(0.30, 0.30, 0.30), vec3(0.17, 0.16, 0.16), vec3(0.24, 0.30, 0.36), vec3(0.34, 0.37, 0.28), vec3(0.42, 0.22, 0.15));

// What hangs in a window of `size` at `q`, a hand behind the glass. rgb: its cloth, a: how much of the room it hides. Storeys above each other have seeds a golden cut apart, and so never the same.
vec4 anka_hung(vec2 q, vec2 size, float seed, vec4 dice, bool bare, float pixel) {
	float sort = fract(seed + 0.37), x = clamp(q.x / size.x, 0.0, 1.0), from_top = size.y - q.y;
	if (bare) sort = 0.0;
	vec3 cloth = CLOTHS[int(dice.x * 7.999)];
	// Folds stand closer where a curtain is pushed together, and none is as wide as the next.
	float warp = q.x + 0.11 * sin(q.x * 4.3 + seed * 31.0) + 0.05 * sin(q.x * 11.7 + seed * 57.0), calm = smoothstep(0.03, 0.09, pixel);
	vec4 out_ = vec4(cloth, 0.0);
	float veil = 0.0;
	if (sort < 0.30) return bare ? vec4(0.0) : vec4(cloth * 0.75, max(step(x, 0.05 + 0.07 * dice.y), step(1.0 - 0.1 * dice.z, x)));
	if (sort < 0.43 || sort > 0.55 && sort < 0.65) {
		// A veil over all of it: the room shows through where it is single.
		float wave = 0.5 + 0.5 * sin(warp * 47.0);
		veil = mix(0.32, 0.68, dice.y) * mix(0.8 + 0.3 * wave, 0.95, calm);
		out_ = vec4(vec3(0.50, 0.495, 0.475) * mix(0.86 + 0.2 * wave, 0.96, calm), veil);
	}
	if (sort >= 0.43 && sort < 0.78) {
		// Two halves, left as they were this morning.
		float a = sort < 0.55 ? mix(0.08, 0.5, dice.y) : mix(0.06, 0.24, dice.y), b = sort < 0.55 ? mix(0.5, 0.1, dice.z) : mix(0.2, 0.05, dice.w);
		float half_ = x < 0.5 ? a : b, in_ = x < a || x > 1.0 - b ? 1.0 : 0.0, wave = 0.5 + 0.5 * sin(warp * mix(64.0, 30.0, half_ * 2.0));
		out_ = mix(out_, vec4(cloth * mix(0.62 + 0.5 * wave * wave, 0.86, calm), 1.0), in_);
	} else if (sort >= 0.78 && sort < 0.91) {
		// A blind, as far down as somebody let it. One in two has slats.
		float down = size.y * mix(0.18, 0.95, dice.y), slat = smoothstep(0.0, 0.5, fract(q.y / 0.05));
		vec3 own = mix(CLOTHS[int(dice.z * 3.999)], vec3(0.55), 0.35);
		out_ = vec4(own * (dice.w < 0.5 ? mix(0.55 + 0.5 * slat, 0.85, smoothstep(0.012, 0.03, pixel)) : 1.0) * (1.0 - 0.45 * anka_wall_line(from_top - down, 0.04, pixel)), 1.0 - smoothstep(down - pixel * 0.5, down + pixel * 0.5, from_top));
	} else if (sort >= 0.91) {
		// Shut, but for a hand's breadth.
		float gap = mix(0.3, 0.7, dice.y), wave = 0.5 + 0.5 * sin(warp * 34.0);
		out_ = vec4(cloth * mix(0.62 + 0.5 * wave * wave, 0.86, calm), step(0.03 * dice.z / max(size.x, 0.5) * 3.0, abs(x - gap)));
	}
	return out_;
}

// The room behind the glass at `p`, looking along `d` (z into the wall), in a box `w` by `h` by `deep`.
// `night` returns the light of its lamps through the curtain, so that a window glows by what is in it.
// `hung_`: how much of the sun it throws back if that reaches the glass, which only light() knows.
vec3 anka_room(vec2 p, vec3 d, vec3 size, float seed, float share, float bare, vec2 pane, float pixel, out vec3 hung_) {
	vec2 id = vec2(seed * 917.0, seed * 331.0 + 3.0);
	float a = anka_dice(id), b = anka_dice(id + 5.1), c = anka_dice(id + 9.7), e = anka_dice(id + 17.3);
	bool on = a < share;
	d.z = max(d.z, 0.02);
	// Curtains hang a hand behind the glass: open, half drawn or shut, white, grey or coloured.
	vec2 q = p + d.xy / d.z * 0.15;
	float open = b < 0.28 ? 0.0 : (b < 0.75 ? mix(0.35, 0.85, c) : 1.0);
	if (anka_dice(id + 29.3) < bare) open = 2.0;
	float across = abs(q.x / size.x - 0.5) * 2.0;
	float fold = 0.82 + 0.18 * sin(q.x * 38.0 + 3.0 * sin(q.x * 5.0 + seed * 40.0));
	vec3 cloth = mix(vec3(0.62, 0.59, 0.53), mix(vec3(0.42, 0.40, 0.38), vec3(0.55, 0.45, 0.33), step(0.5, c)), step(0.55, e)) * fold;
	float drawn = step(open, across) * step(q.y, size.y - 0.1);
	if (anka_front_dressed > 0.0) {
		vec4 own = anka_hung(q - pane * vec2(1.0, 0.0), vec2(size.x - 2.0 * pane.x, size.y - pane.y), seed, vec4(e, anka_dice(id + 41.0), anka_dice(id + 43.0), anka_dice(id + 47.0)), open > 1.5, pixel);
		cloth = own.rgb;
		drawn = own.a;
	}
	hung_ = cloth * drawn;
	// Half the homes burn warm lamps, one in seven cold ones.
	vec3 lamp = anka_room_lamp(seed);
	// Walls, floor and ceiling by the first plane that the ray meets.
	float tx = abs(d.x) < 1e-4 ? 1e4 : ((d.x > 0.0 ? size.x : 0.0) - p.x) / d.x;
	float ty = abs(d.y) < 1e-4 ? 1e4 : ((d.y > 0.0 ? size.y : 0.0) - p.y) / d.y, tz = size.z / d.z;
	float t = min(tz, min(tx, ty));
	vec3 at = vec3(p, 0.0) + d * t;
	vec3 color;
	if (t == ty) color = d.y > 0.0 ? vec3(0.74) : mix(vec3(0.30, 0.20, 0.12), vec3(0.46, 0.43, 0.39), step(0.5, c));
	else {
		color = mix(vec3(0.66, 0.63, 0.57), vec3(0.58, 0.55, 0.50), b);
		if (t == tz) {
			// A door, and something hanging on the wall.
			vec2 u = vec2(at.x / size.x, at.y);
			float door = step(abs(u.x - mix(0.2, 0.8, e)), 0.45 / size.x) * step(u.y, 2.1);
			float frame = step(abs(u.x - mix(0.75, 0.3, e)), 0.5 / size.x) * step(abs(u.y - 1.6), 0.35);
			color = mix(color, vec3(0.16, 0.10, 0.06), door);
			color = mix(color, vec3(0.12, 0.16, 0.2) + 0.25 * vec3(a, c, e), frame);
		}
	}
	// Something low stands in the room: a bed, a table, a sofa.
	float tf = size.z * mix(0.35, 0.6, c) / d.z;
	vec3 f = vec3(p, 0.0) + d * tf;
	float bulk = step(abs(f.x / size.x - mix(0.3, 0.7, b)), 0.3) * step(f.y, mix(0.55, 0.95, e)) * step(0.0, f.y) * step(tf, t);
	color = mix(color, vec3(0.20, 0.17, 0.15) + 0.18 * vec3(e, b, a), bulk);
	float into = mix(at.z, f.z, bulk) / size.z;
	// Daylight falls off into the room, lamps shine from the ceiling.
	vec3 day = anka_front_outside * mix(0.16 * exp(-2.2 * into) + 0.015, anka_day_in(size.xy, into * size.z), anka_front_daylight);
	vec3 night = on ? lamp * (0.65 + 0.35 * at.y / size.y) : vec3(0.0);
	// One lamp hangs under the middle of the ceiling. A room lit alike from wall to wall looks like a sheet of paper from the street.
	vec3 bulb = vec3(size.x * 0.5, size.y - 0.35, size.z * 0.5);
	if (anka_front_afar > 0.0) {
		vec3 q = mix(at, f, bulk) - bulb;
		night *= mix(1.0, 0.13 + 0.95 / (1.0 + 0.75 * dot(q, q)), anka_front_afar);
	}
	vec3 seen = color * (day + night);
	if (on && t == ty && d.y > 0.0 && length((at.xz - size.xz * 0.5)) < 0.22) seen = lamp * 6.0;
	// Through a curtain one sees where the lamp is, and nothing else.
	vec2 off = p + d.xy / d.z * 0.5 * size.z - bulb.xy;
	// The reveal and the lintel keep light from its upper end.
	vec3 hung = cloth * (anka_front_outside * anka_front_curtains * mix(1.0, mix(0.55, 1.1, smoothstep(0.0, 1.3, size.y - pane.y - q.y)), anka_front_dressed) + (on ? lamp * mix(0.42, 0.10 + 0.5 / (1.0 + 0.6 * dot(off, off)), anka_front_afar) : vec3(0.0)));
	if (on && anka_front_afar > 0.0) {
		// The shade that it wears.
		float reach = (bulb.z) / d.z;
		vec3 s = vec3(p, 0.0) + d * reach - bulb;
		if (reach < t && abs(s.x) < 0.2 && abs(s.y) < 0.13) seen = lamp * (s.y > -0.1 ? 1.6 : 3.0);
	}
	return mix(seen, hung, drawn);
}

#ifdef ANKA_SHOPS
// Share of shops that are open now, and how strong their lamps are by day.
uniform float anka_front_trading = 0.0;
uniform float anka_front_shop_lamp = 0.0;

// Clear glass of a shop window: minimal tint, 14% lost at its two faces.
vec3 anka_shop_glass(vec4 tint) {
	float s_most = max(max(tint.r, tint.g), max(tint.b, 1e-3));
	return mix(vec3(1.0), tint.rgb / s_most, 0.12) * 0.86 * (1.0 - tint.a);
}

// Rows of 1.2 m fluorescent tubes running into the depth of a shop ceiling.
float anka_shop_tube(vec3 at, vec3 size, float seed, float tube_wide) {
	float s_rows = max(floor(size.x / 1.9), 1.0);
	float s_x = abs(fract(at.x / size.x * s_rows) - 0.5) * size.x / s_rows;
	float s_along = fract((at.z - 0.5) / 2.1);
	return (1.0 - smoothstep(tube_wide, tube_wide + 0.02, s_x)) * step(s_along, 0.57) * step(0.5, at.z);
}

// Reflection of ceiling and light tubes in polished shop floor tiles.
vec3 anka_shop_floor(vec3 at, vec3 d, vec3 size, vec3 light, vec3 lamp, float seed) {
	float s_slope = max(-d.y, 0.02);
	float s_flat = max(length(d), 1e-3);
	float s_back = 0.035 + 0.5 * pow(1.0 - clamp(s_slope / s_flat, 0.0, 1.0), 4.0);
	vec3 s_up = at + vec3(d.x, s_slope, d.z) * (size.y - 0.05) / s_slope;
	vec3 s_seen = s_up.z < size.z ? lamp * (0.45 + 9.0 * anka_shop_tube(s_up, size, seed, 0.09)) : light * 0.34;
	return s_seen * s_back;
}
#endif

#if defined(ANKA_ROOMS) && defined(ANKA_LIVING_GUESTS)
// Hold a pose for several seconds, then transition within ~1.1 s to an independent next pose (-1..1).
float anka_pose(vec2 g_who, float g_every) {
	float g_t = TIME / g_every + 57.0 * anka_dice(g_who + 0.7);
	float g_i = floor(g_t);
	return 2.0 * mix(anka_dice(g_who + mod(g_i, 512.0) * 1.31), anka_dice(g_who + mod(g_i + 1.0, 512.0) * 1.31), smoothstep(0.0, 1.1 / g_every, fract(g_t))) - 1.0;
}

// Shift UV around one guest's head, torso and hands while leaving tables, chairs and plants still.
vec2 anka_guest(vec2 g_uv, vec2 g_large, vec3 g_head, vec2 g_who) {
	vec2 g_q = (g_uv - g_head.xy) * vec2(g_large.x, -g_large.y);
	if (g_head.z < 0.0 || abs(g_q.x) > 0.4 || g_q.y > 0.3 || g_q.y < -0.8) {
		return g_uv;
	}
	float g_wide = 1.0 - smoothstep(0.2, 0.4, abs(g_q.x));
	float g_upright = smoothstep(-0.8, -0.05, g_q.y);
	float g_bow = anka_pose(g_who, 5.3);
	float g_glance = anka_pose(g_who + 3.1, 3.7);
	float g_hand = anka_pose(g_who + 7.7, 1.9);
	vec2 g_from = g_q;
	g_from.x -= (0.03 * anka_pose(g_who + 5.9, 8.9) + 0.003 * sin(TIME * 1.3 + g_who.x)) * g_upright * g_upright * g_wide;
	float g_in = 1.0 - smoothstep(0.10, 0.24, length(g_q - vec2(0.0, 0.02)));
	g_from += g_in * 0.13 * g_bow * vec2(g_q.y + 0.13, -g_q.x);
	g_from.x -= g_in * 0.022 * g_glance * g_head.z * sqrt(max(1.0 - g_q.x * g_q.x / 0.012, 0.0));
	g_from.y -= 0.014 * g_hand * g_wide * smoothstep(-0.66, -0.46, g_q.y) * (1.0 - smoothstep(-0.36, -0.2, g_q.y));
	return g_head.xy + g_from / vec2(g_large.x, -g_large.y);
}

// Look up the data-driven head table for guest layer `g_row` (4 slots/row, disabled past mip level 2.6).
vec2 anka_guests_now(vec2 g_uv, int g_row, float g_seed, float g_level) {
	if (g_level > 2.6 || g_row < 0 || g_row >= anka_front_guest_head_rows) {
		return g_uv;
	}
	for (int g_i = 0; g_i < 4; g_i++) {
		vec3 g_head = anka_front_guest_heads[g_row * 4 + g_i];
		if (g_head.z >= 0.0 && abs(g_uv.x - g_head.x) < 0.065) {
			return anka_guest(g_uv, vec2(4.8, 2.4), g_head, vec2(g_seed * 41.0 + float(g_i) * 9.0, float(g_row)));
		}
	}
	return g_uv;
}
#endif

// Shop floors are deep, bright and full of shelves.
// `pixel`: metres that a pixel covers on the front, for the pictures of goods. `beside`: a number that is the next one in the shop next door, so that not both have the same guests.
vec3 anka_shop(vec2 p, vec3 d, vec3 size, float seed, float share, float shelves, float pixel, int beside) {
	vec2 id = vec2(seed * 613.0, seed * 271.0 + 1.0);
	d.z = max(d.z, 0.02);
	float a = anka_dice(id), b = anka_dice(id + 3.3);
	bool on = a < share;
	bool sells = anka_front_goods_kinds > 0.0;
	float kind = 0.0;
	int scene = -1;
	if (sells) {
		int said = anka_front_word_rows > 0.0 ? anka_front_trade[min(anka_row(seed), anka_front_trade.length() - 1)] : -1;
		// A sign that does not say what is sold hangs over a bare, painted room (15), never over goods that do not fit it. By lot only where no sign has words.
		kind = said >= 0 ? float(said) : (anka_front_word_rows > 0.0 ? 15.0 : floor(anka_dice(id + 31.0) * anka_front_goods_kinds * 0.9999));
#ifdef ANKA_ROOMS
		if (anka_front_rooms_at.x > 0) scene = anka_front_scene[min(int(kind), 15)];
		// Behind the counter is a wall. Kitchen and store lie beyond it.
		if (scene >= 0) size.z = min(size.z, 4.6 + 1.2 * anka_dice(id + 51.0));
#endif
	}
	float tx = abs(d.x) < 1e-4 ? 1e4 : ((d.x > 0.0 ? size.x : 0.0) - p.x) / d.x;
	float ty = abs(d.y) < 1e-4 ? 1e4 : ((d.y > 0.0 ? size.y : 0.0) - p.y) / d.y, tz = size.z / d.z;
	float t = min(tz, min(tx, ty));
	vec3 at = vec3(p, 0.0) + d * t;
	float c = anka_dice(id + 21.0);
	// Goods on shelves, or a counter and tables in a painted room.
	vec3 tint = mix(vec3(0.62, 0.60, 0.56), vec3(anka_dice(id + 1.0), anka_dice(id + 2.0), anka_dice(id + 4.0)), 0.22);
	vec3 color = tint;
	if (t == ty) color = d.y > 0.0 ? vec3(0.6) : mix(vec3(0.42, 0.40, 0.37), vec3(0.26, 0.17, 0.10), step(0.6, b));
	else if (c < shelves && at.y < 2.1) {
		float x = t == tz ? at.x : at.z;
		vec2 u = vec2(x / 0.16, at.y / 0.38);
		vec2 bay = floor(vec2(x / 1.1, u.y));
		float full = step(anka_dice(floor(u) + id), 0.8);
		vec3 kind = vec3(anka_dice(bay + id), anka_dice(bay + id + 7.0), anka_dice(bay + id + 13.0));
		color = mix(vec3(0.13), mix(vec3(0.34), kind, 0.45) * (0.6 + 0.5 * anka_dice(floor(u) + id + 3.0)), full * step(0.1, fract(u.y)) * step(fract(u.y), 0.8));
	}
	if (sells) {
		// A wall that one looks along is squeezed one way only. Halfway between both keeps goods readable, and calm.
		float level = log2(max(pixel * sqrt(d.z), 1e-5) * 320.0), aside = log2(max(pixel * d.z / sqrt(max(abs(d.x), 0.02)), 1e-5) * 320.0);
#ifdef ANKA_SHOPS
		vec3 light = anka_front_outside * anka_shop_day(size.xy, at.z) + (on ? anka_shop_lamp(int(kind), seed) * max(anka_front_lamp, anka_front_shop_lamp) * anka_shop_fall(at, size) : vec3(0.0));
		vec3 lamp_ = on ? anka_shop_lamp(int(kind), seed) * max(anka_front_lamp, anka_front_shop_lamp) : vec3(0.0);
#else
		vec3 light = anka_front_outside * anka_shop_day(size.xy, at.z) + (on ? anka_shop_lamp(int(kind), seed) * anka_front_lamp * anka_shop_fall(at, size) : vec3(0.0));
		vec3 lamp_ = on ? anka_shop_lamp(int(kind), seed) * anka_front_lamp : vec3(0.0);
#endif
		// Rooms with dark wood and people in them drink more light than white shelves, and whoever runs one hangs more lamps.
		if (scene >= 0) { light += lamp_ * anka_shop_fall(at, size) * 0.4; lamp_ *= 1.4; }
		// What stands at the front, with a way in beside it.
		float slots = max(floor(size.x / 1.5), 1.0), ts = 0.45 / d.z;
		vec3 g = vec3(p, 0.0) + d * ts;
		float slot = floor(g.x / size.x * slots), inside = fract(g.x / size.x * slots);
		if (kind < anka_front_goods_kinds && ts < t && g.y > 0.0 && g.y < 1.18 && g.x > 0.0 && g.x < size.x && (slots < 1.5 ? a < 0.6 : slot != floor(a * slots))) {
			vec2 uv = vec2((inside - 0.5) * size.x / slots / 1.6 + 0.5, 1.0 - g.y / 1.2);
			if (anka_dice(id + slot) < 0.5) uv.x = 1.0 - uv.x;
			vec4 one = uv.x > 0.0 && uv.x < 1.0 ? textureLod(anka_front_stands, vec3(uv, kind), max(level, 0.0)) : vec4(0.0);
			if (one.a > 0.45) return one.rgb * (anka_front_outside * 0.30 + lamp_ * anka_shop_fall(g, size) * 0.8);
		}
#ifdef ANKA_ROOMS
		if (anka_front_rooms_at.x > 0) {
			// From the pane to the back: tables and guests, what hangs from the ceiling, more of both. Each stands at its own depth, so that they shift against each other as one goes by.
			int upper = anka_front_upper[min(int(kind), 15)];
			float turned = anka_dice(id + 61.0);
			for (int i = 0; i < 4; i++) {
				float z = i == 0 ? 1.5 : (i == 1 ? 1.95 : (i == 2 ? 3.15 : 3.9)), tq = z / d.z;
				if (tq > t) break;
				vec3 q = vec3(p, 0.0) + d * tq;
				bool hangs = (i & 1) == 1;
				float down = size.y - q.y, whole;
				if (hangs ? (down > 1.19 || q.y < 2.06 || size.y < 2.9) : (scene < 0 || q.y > 2.3 || q.y < 0.01)) continue;
				float u = anka_room_along(q.x, size.x, fract(turned * (hangs ? 1.0 : 5.0) + float(i) * 0.37), whole);
				if (whole < 0.5) continue;
				float v = hangs ? (float((upper >> 2) & 1) + down / 1.2) * 0.5 : 1.0 - q.y / 2.4;
				vec4 one;
#ifdef ANKA_LIVING_GUESTS
				if (!hangs && scene < anka_front_guests_kinds) {
					int g_layer = scene * 2 + i / 2 + 2 * anka_front_guests_kinds * (((beside >> (i / 2)) & 1) % anka_front_guests_sets);
					one = textureLod(anka_front_guests, vec3(anka_guests_now(vec2(u, v), g_layer, seed, level), float(g_layer)), max(level, 0.0));
				}
#else
				if (!hangs && scene < anka_front_guests_kinds) one = textureLod(anka_front_guests, vec3(u, v, float(scene * 2 + i / 2 + 2 * anka_front_guests_kinds * (((beside >> (i / 2)) & 1) % anka_front_guests_sets))), max(level, 0.0));
#endif
#ifdef ANKA_SHOPS
				else one = textureLod(anka_front_rooms, vec3(u, v, float(hangs ? anka_front_rooms_at.z + (upper >> 3) : scene * 3 + 1 + i / 2)), max(level - 1.7, 0.0));
#else
				else one = textureLod(anka_front_rooms, vec3(u, v, float(hangs ? anka_front_rooms_at.z + (upper >> 3) : scene * 3 + 1 + i / 2)), max(level - 1.0, 0.0));
#endif
				if (one.a < 0.42) continue;
				vec3 there = anka_front_outside * anka_shop_day(size.xy, z) + lamp_ * anka_shop_fall(q, size) * 0.9;
				if (hangs) return one.rgb * there * 0.9 + (on ? one.rgb * lamp_ * 2.4 * smoothstep(0.82, 0.95, one.a) : vec3(0.0));
				return one.rgb * there;
			}
		}
		if (scene >= 0 && t != ty && at.y < 2.4) {
			float whole, u = t == tz ? anka_room_along(at.x, size.x, anka_dice(id + 61.0), whole) : 0.012, v = 1.0 - at.y / 2.4;
			vec3 wall = textureLod(anka_front_rooms, vec3(u, v, float(scene * 3)), max((t == tz ? level : aside) - 1.0, t == tz ? 0.0 : 3.0)).rgb;
			if (t == tz && anka_front_guests_counter >= 0 && scene < 4) {
				vec4 counter = anka_front_counters[scene];
				vec2 who = (vec2(u, v) - counter.xy) * vec2(6.0, 2.0);
				if (counter.w > 0.5 && all(greaterThan(who, vec2(0.0))) && all(lessThan(who, vec2(1.0)))) {
					float n = counter.z + mod(float(beside & 1023), counter.w);
#ifdef ANKA_LIVING_GUESTS
					vec2 g_who_uv = level > 2.6 || anka_front_counter_head.z < 0.0 ? who : anka_guest(who, vec2(0.8, 1.2), anka_front_counter_head, vec2(seed * 41.0, n));
					vec4 one = textureLod(anka_front_guests, vec3((vec2(mod(n, 6.0), floor(n / 6.0)) + clamp(g_who_uv, 0.01, 0.99)) / vec2(6.0, 2.0), float(anka_front_guests_counter)), clamp(level, 0.0, 4.0));
#else
					vec4 one = textureLod(anka_front_guests, vec3((vec2(mod(n, 6.0), floor(n / 6.0)) + clamp(who, 0.01, 0.99)) / vec2(6.0, 2.0), float(anka_front_guests_counter)), clamp(level, 0.0, 4.0));
#endif
					wall = mix(wall, one.rgb, smoothstep(0.3, 0.7, one.a));
				}
			}
			return wall * light * (t == tz ? 0.95 : 0.8 * mix(0.6, 1.0, smoothstep(0.0, 0.5, size.z - at.z)));
		}
#endif
		if (scene < 0 && ((anka_front_eats >> int(kind)) & 1) == 1) {
			// Tops of tables and seats, seen from above. Nobody sees their legs from the street.
			for (int i = 0; i < 2 && kind < 14.5; i++) {
				float high = i == 0 ? 0.74 : 0.45, tp = d.y < -1e-3 ? (high - p.y) / d.y : 1e4;
				if (tp > t || tp < 0.0) continue;
				vec3 q = vec3(p, 0.0) + d * tp;
				vec2 lie = vec2(q.x - 0.5 - c * 0.4, q.z - 1.2) / vec2(1.35, 1.6), f = (fract(lie) - 0.5) * vec2(1.35, 1.6);
				if (q.x < 0.1 || q.x > size.x - 0.1 || q.z > size.z - 1.2 || q.z < 1.2) continue;
				if (i == 0 && max(abs(f.x), abs(f.y) - 0.15) < 0.34) return mix(vec3(0.55, 0.53, 0.50), vec3(0.30, 0.18, 0.09), step(0.5, b)) * light * (step(length(f - vec2(0.1, 0.05)), 0.09) * 0.7 + 1.0);
				if (i == 1 && min(length(f - vec2(0.0, 0.62)), length(f + vec2(0.0, 0.62))) < 0.16) return mix(vec3(0.45, 0.03, 0.02), vec3(0.03, 0.10, 0.35), step(0.5, a)) * light;
			}
			if (t != ty && (t != tz || at.y < 0.9 || kind > 14.5)) {
				// Painted to the shoulder, paler above, and a picture here and there.
				vec2 w = vec2((t == tz ? at.x : at.z) / 1.7, at.y);
				vec3 paint = mix(vec3(0.60, 0.57, 0.50), tint, 0.5);
				if (at.y < 1.1) paint *= mix(vec3(0.55, 0.62, 0.55), vec3(0.75, 0.55, 0.42), step(0.5, b));
				float hung = anka_dice(vec2(floor(w.x), 4.0) + id);
				vec2 frame = abs(vec2(fract(w.x) - 0.5, w.y - 1.72)) - vec2(0.07 + 0.09 * hung, 0.15 + 0.12 * anka_dice(vec2(floor(w.x), 9.0) + id));
				if (hung < 0.55 && max(frame.x * 1.7, frame.y) < 0.0) paint = max(frame.x * 1.7, frame.y) > -0.03 ? vec3(0.10, 0.07, 0.05) : mix(vec3(0.42, 0.38, 0.30), vec3(0.16, 0.20, 0.20), anka_soft(w * vec2(9.0, 6.0) + hung * 40.0));
				// Corners and the foot of a wall get less of the light.
				paint *= mix(0.55, 1.0, smoothstep(0.0, 0.5, min(size.z - at.z, at.y + 0.1)) * (0.6 + 0.4 * smoothstep(3.0, 1.5, at.y)));
				return paint * light * 0.8;
			}
		}
		// Shelves in the middle, chest high, across the way of who looks in.
		float tm = 2.6 / d.z;
		vec3 m = vec3(p, 0.0) + d * tm;
#ifdef ANKA_SHOPS
		if (scene < 0 && ((anka_front_eats >> int(kind)) & 1) == 0 && c > 0.35 && tm < t && m.y > 0.0 && m.y < 1.4 && m.x > 0.7 && m.x < size.x - 0.3) return textureLod(anka_front_goods, vec3(fract(m.x / 2.4 + b), 1.0 - (m.y + 0.33) / 2.4 * 0.98, kind), max(level - 0.5, 0.0)).rgb * light;
		if (scene < 0 && t != ty && at.y < 2.36) {
			float x = t == tz ? at.x : at.z;
			return textureLod(anka_front_goods, vec3(fract(x / 2.4 + b * 3.0), 1.0 - at.y / 2.4, kind), max((t == tz ? level : aside) - 0.4, 0.0)).rgb * light;
		}
#else
		if (scene < 0 && ((anka_front_eats >> int(kind)) & 1) == 0 && c > 0.35 && tm < t && m.y > 0.0 && m.y < 1.4 && m.x > 0.7 && m.x < size.x - 0.3) return textureLod(anka_front_goods, vec3(fract(m.x / 2.4 + b), 1.0 - (m.y + 0.33) / 2.4 * 0.98, kind), max(level + 0.5, 0.0)).rgb * light;
		if (scene < 0 && t != ty && at.y < 2.36) {
			float x = t == tz ? at.x : at.z;
			return textureLod(anka_front_goods, vec3(fract(x / 2.4 + b * 3.0), 1.0 - at.y / 2.4, kind), max((t == tz ? level : aside) + 0.7, 0.0)).rgb * light;
		}
#endif
#ifdef ANKA_ROOMS
		if (anka_front_rooms_at.x > 0 && t != ty && at.y >= 2.36) {
			// Shelves up to the ceiling, menus, or what else a trade has over its head.
			float whole, u = t == tz ? anka_room_along(at.x, size.x, anka_dice(id + 67.0), whole) : fract(at.z / 4.8 + b), v = clamp(1.0 - (at.y - 2.36) / 2.4, 0.004, 0.996);
			vec3 wall = textureLod(anka_front_rooms, vec3(u, v, float(anka_front_rooms_at.y + (anka_front_upper[min(int(kind), 15)] & 3))), max((t == tz ? level : aside) - 1.0, 0.0)).rgb;
			return wall * mix(0.7, 1.0, smoothstep(0.0, 0.8, size.y - at.y)) * light * 0.95;
		}
#ifdef ANKA_SHOPS
		if (t == ty && d.y > 0.0 && anka_front_rooms_at.x > 0 && size.y >= 2.9) return lamp_ * 7.0 * anka_shop_tube(at, size, seed, 0.06) + vec3(0.5) * light * mix(0.75, 1.0, smoothstep(0.0, 1.0, min(min(at.x, size.x - at.x), size.z - at.z)));
#else
		if (t == ty && d.y > 0.0 && anka_front_rooms_at.x > 0 && size.y >= 2.9) return vec3(0.5) * light * mix(0.75, 1.0, smoothstep(0.0, 1.0, min(min(at.x, size.x - at.x), size.z - at.z)));
#endif
#endif
		if (t == ty && d.y > 0.0) return vec3(0.55) * light + lamp_ * 2.2 * step(abs(at.x - size.x * 0.5), 0.09) * step(0.35, fract(at.z / 1.5));
		if (t != ty) {
			// Over the shelves: boxes that found no other place, a band in the shop's colour, and paint that gets darker towards the ceiling and the corners.
			float x = t == tz ? at.x : at.z, box = floor(x / 0.42 + b * 5.0), tall = 2.36 + 0.36 * anka_dice(vec2(box, 71.0) + id);
			if (at.y < tall && anka_dice(vec2(box, 73.0) + id) < 0.62) {
				float edge = min(fract(x / 0.42 + b * 5.0), (tall - at.y) / 0.42);
				return mix(vec3(0.42, 0.31, 0.19), vec3(anka_dice(vec2(box, 1.0) + id), 0.36, 0.34), 0.35) * mix(0.55, 1.0, smoothstep(0.0, 0.07, edge)) * light * 0.8;
			}
			vec3 paint = at.y > 2.86 && at.y < 3.08 ? mix(tint, vec3(anka_dice(id + 41.0), anka_dice(id + 42.0), anka_dice(id + 43.0)), 0.6) * 0.7 : mix(vec3(0.62, 0.60, 0.56), tint, 0.3);
			paint *= at.y < 2.86 ? 0.7 + 0.3 * smoothstep(2.36, 2.7, at.y) : 1.0;
			return paint * mix(0.62, 1.0, smoothstep(0.0, 0.9, size.y - at.y)) * mix(0.7, 1.0, smoothstep(0.0, 0.6, t == tz ? min(at.x, size.x - at.x) : size.z - at.z)) * light;
		}
		// Under tables and chairs the floor gets less.
		float under = scene >= 0 ? 1.0 - 0.45 * exp(-(at.z - 1.55) * (at.z - 1.55) * 5.0) - 0.4 * exp(-(at.z - 3.2) * (at.z - 3.2) * 5.0) : 1.0;
#ifdef ANKA_SHOPS
		if (d.y < 0.0) return mix(vec3(0.42, 0.40, 0.37), vec3(0.26, 0.17, 0.10), step(0.6, b)) * (0.8 + 0.2 * step(0.02, min(fract(at.x / 0.4), fract(at.z / 0.4)))) * light * under + anka_shop_floor(at, d, size, light, lamp_, seed) * under;
#else
		if (d.y < 0.0) return mix(vec3(0.42, 0.40, 0.37), vec3(0.26, 0.17, 0.10), step(0.6, b)) * (0.8 + 0.2 * step(0.02, min(fract(at.x / 0.4), fract(at.z / 0.4)))) * light * under;
#endif
	}
	// Two rows of something waist high: tables, racks, people's heads would be higher.
	for (int i = 0; i < 2 && !sells; i++) {
		float tf = (1.6 + 2.6 * float(i) + c) / d.z;
		vec3 f = vec3(p, 0.0) + d * tf;
		float x = f.x / 1.4 + b * 3.0 + float(i) * 0.5;
		if (tf < t && f.y < mix(0.75, 1.25, step(c, shelves)) && f.y > 0.0 && fract(x) < 0.62) { color = mix(vec3(0.22, 0.16, 0.11), vec3(0.45), anka_dice(vec2(floor(x), id.x))); at = f; t = tf; break; }
	}
	vec3 lamp = LAMPS[1 + int(b * 1.999)] * anka_front_lamp * 1.7;
	// Shops keep their lamps on by day too.
	float lit = anka_front_across.x > 0.0 ? 0.045 : 0.0;
	vec3 seen = color * (anka_front_outside * (0.14 * exp(-1.6 * at.z / size.z) + 0.02 + lit) + (on ? lamp : vec3(0.0)));
	if (on && t == ty && d.y > 0.0) seen += lamp * 4.0 * step(abs(fract(at.x / 1.5) - 0.5), 0.06) * step(0.3, fract(at.z / 1.6));
	return seen;
}

#ifdef ANKA_HOLES
// Stretches of wall that something else is drawn in place of: see fronts.gd, `open`.
const int ANKA_MOST_HOLES = 64;
uniform int anka_front_holes = 0;
uniform vec4 anka_front_hole_at[ANKA_MOST_HOLES];   // the lower middle, and half as wide as it is
uniform vec4 anka_front_hole_way[ANKA_MOST_HOLES];  // along the wall: x and z, and how high

bool anka_hole(vec3 world) {
	for (int i = 0; i < anka_front_holes; i++) {
		vec3 d = world - anka_front_hole_at[i].xyz - vec3(anka_front_zero.x, 0.0, anka_front_zero.y);
		vec4 way = anka_front_hole_way[i];
		if (d.y < 0.0 || d.y > way.z || abs(dot(d.xz, way.xy)) > anka_front_hole_at[i].w) continue;
		// What hangs before it goes with it, and the rooms behind it too.
		float out_ = dot(d.xz, vec2(-way.y, way.x));
		if (out_ > -1.6 && out_ < 2.4) return true;
	}
	return false;
}
#endif
