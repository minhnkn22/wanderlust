uniform vec2 contact;
uniform vec2 shock; // elapsed fraction and strength
vec2 wave_source(vec2 uv, vec2 aspect, out float crest) {
	vec2 ray = (uv - contact) * aspect;
	vec2 source = uv;
	crest = 0.0;
	if (shock.y > 0.0) {
		// A narrow band of compression followed by a weaker pull. Distances
		// are in screen heights, so the wave stays round at any aspect ratio.
		float distance_to_hit = length(ray);
		float travel = shock.x * (1.5 - 0.5 * shock.x);
		float radius = 0.018 + (0.16 + 0.16 * shock.y) * travel;
		float width = mix(0.028, 0.058, travel);
		float d = (distance_to_hit - radius) / width;
		float front = 1.0 - smoothstep(0.0, 1.0, abs(d));
		float back = 1.0 - smoothstep(0.0, 1.2, abs(d + 1.05));
		float fade = smoothstep(0.0, 0.13, shock.x) * (1.0 - smoothstep(0.22, 1.0, shock.x));
		crest = (front - 0.42 * back) * fade * shock.y;
		source -= (ray / max(distance_to_hit, width)) * (0.012 * crest) / aspect;
	}
	return source;
}
