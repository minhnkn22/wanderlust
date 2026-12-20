// Juniper solarGlass. Tint and rain must expose the same opening, including
// the cabin's depth bias behind the A-pillar. All distances are in metres.
uniform float aperture;
const float CABIN_DEPTH = 1.22;

float window_drop() {
	return aperture * 0.722;
}

float window_edge(float z) {
	return 1.675 - window_drop() - 0.045 * z;
}
