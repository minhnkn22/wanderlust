shader_type spatial;
render_mode ambient_light_disabled, fog_disabled, cull_back;
#include "room.gdshaderinc"

void vertex() {
	at = VERTEX;
	facing = NORMAL;
}

void fragment() {
	vec3 n = normalize(facing), bent = n;
	float rough = roughness;
	vec2 uv = UV/scale;
	if (relief_depth > 0.) {
		vec3 code = texture(relief, UV/relief_scale).rgb;
		rough = clamp(rough*(.5+code.b), .03, 1.);
		vec3 px = dFdx(at), py = dFdy(at);
		vec2 ux = dFdx(UV), uy = dFdy(UV);
		float turn = ux.x*uy.y-uy.x*ux.y;
		if (abs(turn) > 1e-14) {
			vec3 along = normalize((px*uy.y-py*ux.y)*sign(turn)), down = normalize((py*ux.x-px*uy.x)*sign(turn));
			vec2 slope = (code.rg-.50196)*2.*relief_depth;
			bent = normalize(n+along*slope.x-down*slope.y);
		}
	}
	bool bath = at.x < -.06 && at.z < 3.;
	// Relief is shaded by the way to the window and to the lamp of its room.
	vec3 window = bath ? vec3(-.06, 1.1, 1.08) : vec3(clamp(at.x, .1, 2.), clamp(at.y, .9, 2.), 0.);
	vec3 lamp = bath ? vec3(-1.45, 2.18, 1.21) : vec3(1.77, 2.38, 1.6);
	float by_sky = clamp(1.+1.5*dot(bent-n, normalize(window-at)), .25, 1.9);
	float by_lamp = clamp(1.+1.5*dot(bent-n, normalize(lamp-at)), .25, 1.9);
	RoomLight baked = room_light(light_page, tint_page, UV2, light_scale);
	vec3 arriving = baked.tone*(baked.light.x*by_sky*dewey_sky+baked.light.y*by_lamp*dewey_lamp)+baked.light.z*dewey_lamp;
	if (!bath && dewey_screen.g > 0.) {
		vec3 to = vec3(.15, 1.49, 2.21)-at;
		float far = dot(to, to)+.15;
		to = normalize(to);
		arriving += dewey_screen*clamp(dot(bent, to), 0., 1.)*clamp(-to.x, 0., 1.)/far*mix(baked.near, 1., .3);
	}
	vec3 colour = tint*(OUTPUT_IS_SRGB ? to_linear(texture(picture, uv).rgb) : texture(picture, uv).rgb);
	vec3 way = normalize(at-(inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD, 1.)).xyz);
	float grazing = pow(1.-clamp(-dot(way, bent), 0., 1.), 5.);
	vec3 straight = mix(vec3(.04), colour, metal);
	vec3 gloss = straight+(max(vec3(1.-rough), straight)-straight)*grazing;
	float lod = clamp(7.+log2(rough*rough+.0015), 0., 7.);
	vec3 seen = reflect(way, bent);
	vec3 shine = bath ? mirrored(bath_sky, bath_lamp, boxed(at, seen, low_b, high_b, eye_b), lod)
		: mirrored(bedroom_sky, bedroom_lamp, boxed(at, seen, low_a, high_a, eye_a), lod);
	float open = mix(baked.near, 1., .25);
	vec3 c = colour*(1.-metal)*arriving+shine*gloss*open*(1.-.55*rough);
	ALBEDO = vec3(0.);
	SPECULAR = 0.;
	ROUGHNESS = 1.;
	EMISSION = OUTPUT_IS_SRGB ? to_emission(c) : c;
}
