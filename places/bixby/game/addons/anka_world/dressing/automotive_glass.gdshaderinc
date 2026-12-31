// Stars in the interlayer, in metres projected along the pane, with irregular
// radial breaks, short forks and fragments of polygonal rings between them.
// Follows the intact coordinates through deformation. See vehicles/automotive_glass.gd.
uniform vec4 pane_center[MOST_CRACKS];
uniform vec4 pane_half[MOST_CRACKS];

float vein(float gap, float width, float pixel) {
	float aa = pixel * .65;
	return (1. - smoothstep(max(0., width - aa), width + aa, abs(gap)))
		* min(1., 1.8 * width / pixel);
}

// A ray wanders in short straight segments. Never let two neighbours cross.
float spoke(float index, float count, float seed, float r) {
	float id = seed + mod(index, count);
	float k = r * (21. + 13. * crack_seed(id - 3.));
	float bend = id * 1.71 + floor(k);
	float walk = mix(crack_seed(bend), crack_seed(bend + 1.), fract(k));
	return index + .5 + .66 * (crack_seed(id) - .5) + .30 * (walk - .5);
}

float laminate(vec3 p) {
	float result = 0.;
	vec3 ddx = dFdx(p), ddy = dFdy(p);
	for (int i = 0; i < cracks; i++) {
		if (any(greaterThan(abs(p - pane_center[i].xyz), pane_half[i].xyz + .003))) continue;
		vec3 q = p - crack[i].xyz;
		vec2 tangent = vec2(pane_center[i].w, pane_half[i].w);
		vec2 d = vec2(q.x, dot(q.yz, tangent));
		float r = max(length(d), .00001), reach = crack[i].w;
		if (r > reach) continue;
		float pixel = max(.0004, max(length(vec2(ddx.x, dot(ddx.yz, tangent))), length(vec2(ddy.x, dot(ddy.yz, tangent)))));
		float seed = floor(dot(crack[i].xyz, vec3(31., 37., 83.)));
		float count = 18. + floor(10. * crack_seed(seed));
		float turn = atan(d.y, d.x + .000001) * count / TAU;
		float edge = floor(turn);
		float here = spoke(edge, count, seed, r);
		if (here > turn) edge -= 1.;
		float left = spoke(edge, count, seed, r);
		float right = spoke(edge + 1., count, seed, r);
		float u = (turn - left) / (right - left);
		float id = mod(edge, count) + seed;
		float ray = mod(edge + step(.5, u), count) + seed;
		float gap = (u < .5 ? turn - left : right - turn) * TAU / count * r;
		float ends = reach * (.16 + .84 * crack_seed(ray + 9.));
		float tip = 1. - smoothstep(.4 * ends, ends, r);
		float trunk = vein(gap, (.001 + .0012 * crack_seed(ray + 7.)) * (.4 + .6 * tip), pixel) * smoothstep(0., .09, tip);
		// A shorter crack leaves the main one, often stopping before the next.
		float at_r = reach * (.085 + .24 * crack_seed(id + 8.));
		float off = (r - at_r) * (.09 + .24 * crack_seed(id * 2.));
		float twig = vein(gap - off, .00095, pixel) * step(at_r, r) * (1. - smoothstep(at_r, at_r * 2.4, r));
		// Each sector has its own distances. The rings get wider, sparser
		// and finer away from the pale patch of powdered glass.
		float k = log(1. + r * 46.) * 4.58;
		k += mix(crack_seed(id * 1.21), crack_seed((id + 1.) * 1.21), u) - .5;
		float pair = id + floor(k) * 31.;
		float crossbar = .05 + .90 * mix(crack_seed(pair), crack_seed(pair + 1.), u);
		crossbar += .14 * (1. - abs(2. * u - 1.)) * (crack_seed(pair + 11.) - .5);
		float transverse = (fract(k) - crossbar) * (1. + r * 46.) / 210.68;
		float fill = 1. - smoothstep(.12 * reach, min(.75 * reach, .38), r);
		float arc = vein(transverse, .001, pixel) * step(crack_seed(pair * 1.4), .72 * fill);
		float hairline = vein(gap + transverse * .24, .0005, pixel) * fill;
		float dust = (1. - smoothstep(.003, clamp(.105 * reach, .009, .037), r));
		float glint = .64 + .36 * crack_seed(pair - 8.);
		float scatter = max(max(trunk * glint, .74 * twig), max(.79 * arc, dust));
		scatter = max(scatter, .83 * hairline);
		result = max(result, scatter + .105 * fill * crack_seed(pair + 4.));
	}
	return min(1., result);
}
