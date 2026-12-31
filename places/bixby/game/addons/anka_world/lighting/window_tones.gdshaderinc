// Same warm, neutral and cool indoor lamps for a room seen close and a bay
// in the distance. Keep the three values in step with fronts/glow.gd.
const vec3 LAMPS[3] = { vec3(1.0, 0.72, 0.42), vec3(1.0, 0.86, 0.68), vec3(0.86, 0.95, 1.0) };

vec3 anka_window_tone(int k, float afar) {
	vec3 lamp = LAMPS[k];
	return k == 2 ? lamp : mix(lamp, pow(lamp, vec3(1.7)), afar);
}
