shader_type spatial;
render_mode cull_back;
// The asphalt of a town's through road, wet or dry, with the years on it. middle.gd says where the middle of the road runs.
#define WETTABLE_PLACE(at) anka_road = anka_middle(at)
#define WETTABLE_MORE(scan, mean, arm, up, colour, rough, shine) years(anka_road, scan, mean, colour, rough, shine)
varying vec3 anka_road;
#define WETTABLE_HAS_WET
#include "res://addons/anka_world/streets/middle.gdshaderinc"
#include "res://addons/anka_world/weather/wet.gdshaderinc"
#include "res://addons/anka_world/landscape/aged.gdshaderinc"
// Metres from the middle to the edge of the asphalt.
uniform float half_width = 4.3;
// A line of paint, and the asphalt that shows where it has gone.
uniform bool painted = false;
uniform vec3 under : source_color = vec3(0.3);

// `mean` is the scan at its smallest.
void years(vec3 road, vec3 scan, vec3 mean, inout vec3 colour, inout float rough, inout float shine) {
	// Where no through road is near, and on a yard beside it, there are no lanes to wear.
	float known = 1.0 - smoothstep(9.0, 11.0, abs(road.y));
	float grain = painted ? 0.7 + 0.6 * anka_wet_noise(road.xy * 41.0) : dot(scan, vec3(1.0)) / max(dot(mean, vec3(1.0)), 0.001);
	if (painted) {
		float left = mix(1.0, anka_aged_paint(road.xy, grain), known);
		colour = mix(under * grain, colour * mix(1.0, 0.86, anka_age), left);
		rough = mix(0.8, rough, left);
		return;
	}
	vec3 old = colour;
	float old_rough = rough;
	float old_shine = shine;
	anka_aged(road.xy, max(road.z, 2.4), half_width, grain, old, old_rough, old_shine);
	colour = mix(colour * mix(vec3(1.0), anka_age_bleach, anka_age), old, known);
	rough = mix(rough, old_rough, known);
	shine = mix(shine, old_shine, known);
}
#include "res://addons/anka_world/weather/wettable.gdshaderinc"
