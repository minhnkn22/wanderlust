shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, fog_disabled;

// Front pane of src/rain.js, with mesh UV in metres and simulation time.
uniform vec4 left_pivot;
uniform vec4 right_pivot;
uniform vec2 arc;
uniform vec4 sweep; // phase, rate, age at park, previous return rate
uniform float seconds;
uniform float rain;
uniform float drift;

float sweep_age(vec2 pos, vec4 pivot) {
	vec2 d = pos - pivot.xy;
	float r = length(d);
	if (r < pivot.z || r > pivot.w) return 20.0;
	float a = atan(d.y, d.x);
	if (a < arc.x || a > arc.x + 2.0 * arc.y) return 20.0;
	float pass_phase = acos(clamp(1.0 - (a - arc.x) / arc.y, -1.0, 1.0));
	if (sweep.y < 0.1 || sweep.x < pass_phase) return sweep.z + pass_phase / sweep.w;
	float last = sweep.x < TAU - pass_phase ? pass_phase : TAU - pass_phase;
	return (sweep.x - last) / sweep.y;
}

vec3 water_hash(vec2 p) {
	vec3 v = fract(p.xyx * vec3(0.1031, 0.103, 0.0973));
	v += dot(v, v.yzx + 33.33);
	return fract((v.xxy + v.yzz) * v.zyx);
}

vec3 bead(vec2 pos, float density, float travel, float age, float strength) {
	vec2 cell = pos * density;
	cell.y -= seconds * travel;
	cell.x += 0.17 * sin(cell.y * 0.88 + cell.x * 0.21) * abs(travel);
	vec3 rnd = water_hash(floor(cell));
	vec2 d = fract(cell) - 0.5 - (rnd.yz - 0.5) * 0.69;
	float life = fract(seconds * (0.42 + 0.3 * rnd.x) + rnd.z * 8.0);
	float wet = smoothstep(0.0, 0.09, life) * (1.0 - smoothstep(0.62, 1.0, life));
	float fresh = smoothstep(0.04, 0.21, age - rnd.y * (1.29 - 0.92 * rain));
	float radius = (0.056 + 0.14 * rnd.x * rnd.x) * sqrt(wet * fresh);
	d.y *= 0.80 + 0.35 * rnd.z;
	d.x += 0.015 * sin(d.y * 31.0 + rnd.x * 76.0);
	float alpha = (1.0 - smoothstep(radius * 0.36, radius + 0.029, length(d)))
		* smoothstep(0.009, 0.041, radius) * strength;
	float tail = d.y * sign(travel);
	if (tail < 0.0) alpha += 0.23 * exp(-abs(d.x) * 40.0 + tail * 6.0) * abs(travel) * fresh * wet;
	return vec3(d / max(0.047, radius), alpha);
}

void fragment() {
	float age = min(sweep_age(UV, left_pivot), sweep_age(UV, right_pivot));
	vec3 b = bead(UV, 43.0, 0.0, age, 0.97);
	vec3 c = bead(UV + 42.4, 93.0, 0.02, age, 0.68);
	if (c.z > b.z) b = c;
	c = bead(UV + 18.0, 26.0, drift, age, 0.92);
	if (c.z > b.z) b = c;

	vec3 seed = water_hash(vec2(floor(UV.x * 17.0), 41.7));
	float u = fract(UV.x * 17.0) - 0.22 - 0.56 * seed.y
		+ 0.031 * sin(UV.y * 53.0 + seed.z * 41.0) + 0.056 * sin(UV.y * 17.0);
	float v = fract(UV.y * 2.86 - seconds * drift * (0.27 + seed.x * 0.43) + seed.z);
	if (drift < 0.0) v = 1.0 - v;
	float trail = exp(-abs(u) * 36.0) * smoothstep(0.58, 0.98, v);
	float head = exp(-length(vec2(u * 15.0, (v - 0.977) * 57.0)));
	float flow = smoothstep(0.02, 0.74, age) * smoothstep(0.29, 0.77, seed.x)
		* smoothstep(0.1, 0.52, abs(drift));
	float runnel = (0.53 * trail + 1.5 * head) * flow;
	if (runnel > b.z) b = vec3(u * 13.0, head * 0.54, runnel);

	// Alpha over the world retains transparent rain and needs no screen copy.
	float glint = exp(-6.0 * length(b.xy - vec2(-0.18, -0.49)));
	float water = clamp(b.z * rain, 0.0, 1.0);
	float film = rain * 0.047 * exp(-age * 4.0);
	float shade = water * clamp(0.23 + 0.3 * b.y, 0.04, 0.6);
	float shine = water * (0.021 + glint * 1.06);
	float opacity = min(1.0, shade + shine + film);
	ALPHA = opacity;
	ALBEDO = (vec3(0.82, 0.92, 1.0) * shine + vec3(0.53, 0.63, 0.68) * film) / max(opacity, 0.001);
}
