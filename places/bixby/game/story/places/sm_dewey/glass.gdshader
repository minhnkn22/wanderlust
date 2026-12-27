shader_type spatial;
// Clear glass: mostly its edge and what it mirrors. Window panes also carry the glare that an eye used to the room sees outdoors.
render_mode ambient_light_disabled, fog_disabled, depth_draw_never, cull_disabled, blend_premul_alpha;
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
	bool bath = at.x < -.06;
	float grazing = pow(1.-clamp(-dot(way, n), 0., 1.), 5.);
	vec3 seen = reflect(way, n);
	vec3 shine = bath ? mirrored(bath_sky, bath_lamp, boxed(at, seen, low_b, high_b, eye_b), 0.)
		: mirrored(bedroom_sky, bedroom_lamp, boxed(at, seen, low_a, high_a, eye_a), 0.);
	float inside = at.z < -.05 ? step(-.1, eye.z) : 0.;
	vec3 c = shine*(.05+.9*grazing)+glare*inside*dewey_sky*vec3(.9, 1., 1.06);
	float cover = clamp(.03+.9*grazing+glare*inside*.45, 0., 1.);
	ALBEDO = vec3(0.);
	SPECULAR = 0.;
	ROUGHNESS = 1.;
	ALPHA = cover;
	EMISSION = OUTPUT_IS_SRGB ? to_emission(c) : c;
}
