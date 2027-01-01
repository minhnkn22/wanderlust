// Clear glass: mostly its edge and what it mirrors. Window panes also carry the glare that an eye used to the room sees outdoors.
// Sees to OUTPUT_IS_SRGB itself: display/simple_files.gd of the engine is to leave it alone.
#include "room.gdshaderinc"
uniform float glare = 0.;

void vertex() {
	at = VERTEX;
	facing = NORMAL;
}

void fragment() {
	vec3 n = normalize(facing);
	vec3 eye = (inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD, 1.)).xyz;
	vec3 way = normalize(at-eye);
	if (dot(n, way) > 0.) n = -n;
#ifdef HALL
	bool second = at.z < 3.8; // the living room's share
	float inside = 0.; // no glare: one looks out at the slope, and a white window would be all one sees of the room
#else
	bool second = at.x < -.06;
	float inside = at.z < -.05 ? step(-.1, eye.z) : 0.;
#endif
	float grazing = pow(1.-clamp(-dot(way, n), 0., 1.), 5.);
	vec3 seen = reflect(way, n);
	vec3 shine = second ? mirrored(sky_b, lamp_b, boxed(at, seen, low_b, high_b, eye_b), 0.)
		: mirrored(sky_a, lamp_a, boxed(at, seen, low_a, high_a, eye_a), 0.);
	vec3 c = shine*(.05+.9*grazing)+glare*inside*dewey_sky*vec3(.9, 1., 1.06);
	float cover = clamp(.03+.9*grazing+glare*inside*.45, 0., 1.);
	ALBEDO = vec3(0.);
	SPECULAR = 0.;
	ROUGHNESS = 1.;
	ALPHA = cover;
	EMISSION = OUTPUT_IS_SRGB ? to_emission(c) : c;
}
