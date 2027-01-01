// What years of traffic and weather do to asphalt, by rule and without a picture: wheel tracks that are darker and smoother, oil between them, lighter and darker lengths,
// repairs, cracks across and along, most of them sealed with tar, and dust from the shoulder. Every road that knows its own middle can use it:
//
//   anka_aged(vec2(metres along, metres to the right of the middle), lane width, half the width of the asphalt, grain, colour, rough, shine)
//
// `grain` is how light the scan is here against its mean. A line thinner than a pixel counts by its share of the pixel, so nothing crawls in the distance.
// Needs anka_wet_noise and anka_wet_dice of ../weather/wet.gdshaderinc. anka_age at 0 leaves the asphalt as it was.
uniform float anka_age : hint_range(0.0, 1.0) = 0.0;
// Metres along at which the coordinates of a part of the road begin, so that its years go on where the part before ends.
uniform float anka_age_shift = 0.0;
// Share of: lengths of 11 m with a crack across, cracks that are sealed, lengths of 43 m with a repair, and how strongly dust lies along the edge.
uniform vec4 anka_age_marks = vec4(0.75, 0.7, 0.3, 0.6);
// What the sun has made of the colour, and the dust of the shoulder.
uniform vec3 anka_age_bleach = vec3(1.13, 1.10, 1.04);
uniform vec3 anka_age_dust : source_color = vec3(0.56, 0.49, 0.39);

// Share of a pixel `seen` metres wide that a band covers, `off` metres from its middle.
float anka_age_line(float off, float wide, float seen) {
	float half_ = max(seen * 0.5, 0.0005);
	return clamp((min(half_, off + wide * 0.5) - max(-half_, off - wide * 0.5)) / (2.0 * half_), 0.0, 1.0);
}

void anka_aged(vec2 at, float lane, float half_width, float grain, inout vec3 colour, inout float rough, inout float shine) {
	if (anka_age <= 0.0) return;
	vec2 seen = clamp(fwidth(at), vec2(0.0005), vec2(40.0));
	float fine = 1.0 - smoothstep(0.15, 1.2, max(seen.x, seen.y));
	float side = abs(at.y);
	float on_road = 1.0 - smoothstep(half_width, half_width + 0.5, side);
	// Long streaks, as a paver lays them, and blotches.
	float streak = anka_wet_noise(vec2(at.x * 0.021, at.y * 0.7 + 3.0));
	float blotch = anka_wet_noise(at * vec2(0.17, 0.31) + 11.0);
	float speck = anka_wet_noise(at * vec2(1.3, 1.7) + 5.0);
	float tone = 1.0 + 0.20 * (streak - 0.5) + 0.20 * (blotch - 0.5) + 0.10 * (speck - 0.5) * fine;
	// Dark chips and light ones stand out once the tar between them has gone.
	tone *= mix(1.0, clamp(grain, 0.5, 1.7), 0.55);
	// Nobody keeps to the middle of a lane to the hand.
	float in_lane = (fract(side / lane) - 0.5) * lane + 0.34 * (anka_wet_noise(vec2(at.x * 0.03, 2.0 + floor(side / lane) + 4.0 * step(0.0, at.y))) - 0.5);
	float wheel = abs(in_lane) - 0.84;
	float track = exp(-wheel * wheel / 0.075) * on_road;
	float oil = exp(-in_lane * in_lane / 0.10) * on_road;
	float heavy = 0.65 + 0.7 * anka_wet_noise(vec2(at.x * 0.043, 9.0));
	tone *= 1.0 - 0.15 * track * heavy - 0.12 * oil * (0.4 + blotch);
	float worn_rough = 0.05 + 0.10 * (speck - 0.5) * fine - 0.16 * track * heavy - 0.05 * oil;
	vec3 bleach = anka_age_bleach;

	// Repairs: one lane wide or half of it, cut square, and sealed all round.
	float yard = floor(at.x / 43.0);
	float lot = anka_wet_dice(vec2(yard, 17.0 + step(0.0, at.y)));
	float sealed = 0.0;
	float gap = 0.0;
	if (lot < anka_age_marks.z && side < half_width) {
		float pick = lot / max(anka_age_marks.z, 0.001);
		float other = anka_wet_dice(vec2(yard, 23.0));
		vec2 size = vec2(mix(2.5, 15.0, other * other), pick < 0.5 ? lane * 0.5 : lane) * 0.5;
		vec2 middle = vec2((yard + 0.5) * 43.0 + (other - 0.5) * 24.0, pick < 0.25 ? lane * 0.75 : pick < 0.5 ? lane * 0.28 : lane * 0.5);
		vec2 inside = size - abs(vec2(at.x, side) - middle);
		float deep = min(inside.x, inside.y);
		float fill = smoothstep(-0.5, 0.5, deep / max(max(seen.x, seen.y), 0.02));
		// Younger, darker and closer than what lies around it, or older and pale.
		float young = step(0.35, fract(pick * 7.0));
		tone = mix(tone, mix(1.06, 0.66, young) * (1.0 + 0.12 * (speck - 0.5)) * mix(1.0, clamp(grain, 0.5, 1.7), 0.35), fill);
		bleach = mix(bleach, vec3(1.0), fill * young);
		worn_rough = mix(worn_rough, 0.06, fill * 0.7);
		sealed = max(sealed, anka_age_line(deep + 0.03 * (anka_wet_noise(at * 3.0) - 0.5), 0.07, max(seen.x, seen.y)) * step(0.3, fract(pick * 11.0)));
	}

	// Across: the cold pulls the road apart every few metres. One in each length of 11 m, not always to both edges.
	float cell = floor(at.x / 11.0);
	float dice = anka_wet_dice(vec2(cell, 41.0));
	float dice_b = anka_wet_dice(vec2(cell, 42.0));
	float bend = 0.9 * (anka_wet_noise(vec2(at.y * 0.55, cell * 7.0)) - 0.5) + 0.22 * (anka_wet_noise(vec2(at.y * 3.1, cell * 5.0)) - 0.5);
	float off = at.x - (cell + 0.15 + 0.7 * dice_b) * 11.0 - bend;
	float reach = fract(dice * 13.0);
	float here = step(dice, anka_age_marks.x) * (reach < 0.25 ? step(0.0, at.y) : reach < 0.5 ? step(at.y, 0.0) : 1.0) * step(side, half_width);
	float tarred = step(fract(dice * 29.0), anka_age_marks.y);
	sealed = max(sealed, here * tarred * anka_age_line(off, 0.035 + 0.05 * anka_wet_noise(vec2(at.y * 4.0, cell)), seen.x));
	gap = max(gap, here * (1.0 - tarred) * anka_age_line(off, 0.012, seen.x));

	// Along: at the seam beside the middle, and where wheels have bent the road for years.
	for (int i = 0; i < 2; ++i) {
		float line = i == 0 ? 0.42 : lane * 0.5 + 1.15;
		float lengths = anka_wet_noise(vec2(at.x * 0.019, 61.0 + float(i) * 9.0 + 3.0 * step(0.0, at.y)));
		float wander = 0.34 * (anka_wet_noise(vec2(at.x * 0.21, 71.0 + float(i) + 3.0 * step(0.0, at.y))) - 0.5) + 0.13 * (anka_wet_noise(vec2(at.x * 1.7, 75.0 + float(i))) - 0.5) + 0.05 * (anka_wet_noise(vec2(at.x * 6.1, 78.0)) - 0.5);
		float away = side - line - wander;
		float runs = smoothstep(0.56, 0.60, lengths) * step(side, half_width);
		float done = step(0.45, anka_wet_dice(vec2(floor(at.x / 47.0), 81.0 + float(i))));
		sealed = max(sealed, runs * done * anka_age_line(away, 0.026 + 0.045 * anka_wet_noise(vec2(at.x * 2.3, 3.0)), seen.y));
		gap = max(gap, runs * (1.0 - done) * anka_age_line(away, 0.012, seen.y));
	}

	vec3 old = colour * tone * bleach;
	// What blows over from the shoulder lies where no wheel sweeps it away.
	float dusty = smoothstep(half_width - 0.9, half_width + 0.15, side + 0.7 * (anka_wet_noise(at * vec2(0.5, 1.1)) - 0.5)) * anka_age_marks.w * (0.55 + 0.45 * speck);
	old = mix(old, anka_age_dust * (0.8 + 0.2 * grain), dusty * 0.7);
	worn_rough = mix(worn_rough, 0.15, dusty);
	old = mix(old, old * 0.28, gap);
	// Tar is nearly black and shines.
	old = mix(old, vec3(0.022, 0.021, 0.021), sealed * 0.9);
	colour = mix(colour, old, anka_age);
	rough = clamp(mix(rough, mix(rough + worn_rough, 0.56, sealed), anka_age), 0.05, 1.0);
	shine = mix(shine, mix(shine, 0.36, sealed), anka_age);
}

// Share of the paint that is left: gone first from the tops of the stones, in patches, and where a crack or a tyre crosses it.
float anka_aged_paint(vec2 at, float grain) {
	float patchy = mix(anka_wet_noise(at * vec2(0.5, 1.5) + 31.0), anka_wet_noise(at * 6.0), 0.5);
	float seen = clamp(max(fwidth(at.x), fwidth(at.y)), 0.0005, 40.0);
	float gone = anka_age * (0.40 + 0.7 * (patchy - 0.5)) + 0.45 * anka_age * (grain - 1.0);
	return 1.0 - 0.65 * smoothstep(0.36, 0.84, mix(gone, 0.42 * anka_age, smoothstep(0.02, 0.3, seen)));
}
