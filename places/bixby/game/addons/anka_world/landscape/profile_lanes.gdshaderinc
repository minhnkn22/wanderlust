#ifdef PROFILE_WEAR
#include "res://addons/anka_world/landscape/worn.gdshaderinc"
// Signed lateral distances on the profile run to the right. A road
// photograph reads them to the left. Shift longitudinal UV by the phase
// of this section within one reflected pair of sheet lengths.
uniform float wear_shift = 0.0;
#endif

// Lane paint is part of the scanned surface. UV is station and lateral metres. UV2 carries
// travelled half width and the lane count on this side. Adjacent spans share both rows of paint coordinates.
uniform vec4 centre_edge = vec4(0.15, 0.08, 0.15, 0.2);
uniform vec3 lane_dashes = vec3(0.15, 3.0, 12.0);
uniform vec3 centre_tint : source_color = vec3(0.9);
uniform vec3 edge_tint : source_color = vec3(0.9);

// The fraction of a pixel covered by a line including the far side of a line thinner than a pixel.
float line_weight(float dist_m, float line_m, float footprint_m) {
	float half_pixel = max(footprint_m * 0.5, 0.0001);
	return clamp((min(half_pixel, dist_m + line_m * 0.5) - max(-half_pixel, dist_m - line_m * 0.5))
			/ (2.0 * half_pixel), 0.0, 1.0);
}

// `kept` is the share of the paint that the years have left.
vec3 lane_surface(vec3 asphalt, vec2 mark, vec2 space, float grain_light, float kept) {
	#ifdef PROFILE_WEAR
	asphalt *= anka_worn(vec2(mark.x + wear_shift, -mark.y));
#endif
	float band = max(0.001, space.x);
	float across = abs(mark.y);
	float pixel = fwidth(mark.y);
	float middle = centre_edge.y > 0.0 ? (centre_edge.x + centre_edge.y) * 0.5 : 0.0;
	float double_line = line_weight(across - middle, centre_edge.x, pixel);
	float outer_line = line_weight(across - band + centre_edge.w, centre_edge.z, pixel);
	float lanes = max(1.0, round(space.y));
	float gap = band / lanes;
	float stripe = clamp(round(across / gap), 1.0, max(1.0, lanes - 1.0));
	float width = line_weight(across - stripe * gap, lane_dashes.x, pixel);
	float cycle_m = lane_dashes.z;
	float phase = mod(mark.x + cycle_m * 0.5, cycle_m) - cycle_m * 0.5;
	float seen = line_weight(phase, lane_dashes.y, fwidth(mark.x));
	// The count can change before the surveyed width has finished tapering.
	// Delay the stripe until a car can clear it on both sides.
	float broken = lanes > 1.0 ? width * seen * smoothstep(2.4, 2.6, gap) : 0.0;
	// Leave some of the measured aggregate visible through the paint.
	float chalk = clamp(0.81 + 0.12 * grain_light, 0.72, 1.0);
	vec3 painted = mix(asphalt, centre_tint * chalk, double_line * kept);
	return mix(painted, edge_tint * chalk, max(outer_line, broken) * kept);
}
#define LOT_LANES
#define LOT_AGED
#include "res://addons/anka_world/landscape/lot.gdshaderinc"
