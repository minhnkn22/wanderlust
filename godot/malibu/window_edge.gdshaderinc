// Juniper solarGlass. Tint and rain must expose the same opening, including
// the cabin's depth bias behind the A-pillar. All distances are in metres.
uniform float aperture;
const float CABIN_DEPTH = 1.22;

// Depth only. The camera moves towards the door as the driver turns.
// Behind the mirror, test at least as far out as the outer edge of the
// tilted trim.js B-pillar. The cabin transform is rigid in car metres.
float cabin_depth_fraction(vec3 p, mat4 model_view) {
	float front = 1.0 / CABIN_DEPTH;
	if (p.z < 0.0) return front;
	float eye_x = -dot(model_view[3].xyz, model_view[0].xyz);
	return clamp((eye_x - p.x) / max(eye_x + 0.98, 0.001), 0.001, front);
}

float window_drop() {
	return aperture * 0.722;
}

float window_edge(float z) {
	return 1.675 - window_drop() - 0.045 * z;
}
