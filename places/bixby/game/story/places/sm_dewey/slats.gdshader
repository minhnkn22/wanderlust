shader_type spatial;
// The slats of the blinds. Each turns about its own middle; their light is the bake's at the angle it was made for.
render_mode ambient_light_disabled, fog_disabled;
#include "room.gdshaderinc"
uniform float first; // height of the lowest slat's middle
uniform float pitch;
uniform float middle; // z of the ladder cords
uniform float rest; // the baked tilt, radians
uniform float turn; // the tilt that is shown

void vertex() {
	float y = first+pitch*round((VERTEX.y-first)/pitch);
	float a = turn-rest, c = cos(a), s = sin(a);
	vec2 q = VERTEX.yz-vec2(y, middle), n = NORMAL.yz;
	VERTEX.yz = vec2(y, middle)+vec2(c*q.x-s*q.y, s*q.x+c*q.y);
	NORMAL.yz = vec2(c*n.x-s*n.y, s*n.x+c*n.y);
	at = VERTEX;
	facing = NORMAL;
}

void fragment() {
	RoomLight baked = room_light(light_page, tint_page, UV2, light_scale);
	// Painted slats let a little of the day through.
	float shut = smoothstep(.35, 1.2, abs(turn));
	vec3 arriving = baked.tone*(baked.light.x*dewey_sky*mix(1., .75, shut)+baked.light.y*dewey_lamp)+dewey_sky*.035;
	vec3 c = tint*arriving;
	ALBEDO = vec3(0.);
	SPECULAR = 0.;
	ROUGHNESS = 1.;
	EMISSION = OUTPUT_IS_SRGB ? to_emission(c) : c;
}
