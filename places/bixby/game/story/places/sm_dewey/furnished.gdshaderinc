// Sees to OUTPUT_IS_SRGB itself: display/simple_files.gd of the engine is to leave it alone.
// The bedroom and the shared area are one material. HALL says which of the two is meant.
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
	// Relief is shaded by the way to the window and to the lamp of its room.
#ifdef HALL
	float front = 1.-smoothstep(2.9, 4.7, at.z); // the living room's share
	vec3 window = at.z > 2.6 && at.z < 6. && at.x > -5. ? vec3(clamp(at.x, -3.1, -2.3), 2.8, clamp(at.z, 3.45, 4.85)) : at.z < 4. ? vec3(clamp(at.x, -6.95, -2.55), 1.5, -.03) : vec3(-7.54, 1.56, clamp(at.z, 4.5, 8.15));
	vec3 lamp = at.z > 5.9 && at.x < -3.6 ? vec3(-5.14, 1.6, clamp(at.z, 7.08, 8.02)) : at.z > 5.3 ? vec3(-1.95, 2.4, 6.95) : at.z > 3.1 ? vec3(-1.15, 2.4, 3.95) : at.x > -3.2 ? vec3(-2.27, 1.4, .31) : vec3(-4.3, 2.4, 1.85);
#else
	bool bath = at.x < -.06 && at.z < 3.;
	vec3 window = bath ? vec3(-.06, 1.1, 1.08) : vec3(clamp(at.x, .1, 2.), clamp(at.y, .9, 2.), 0.);
	vec3 lamp = bath ? vec3(-1.45, 2.18, 1.21) : vec3(1.77, 2.38, 1.6);
#endif
	float by_sky = clamp(1.+1.5*dot(bent-n, normalize(window-at)), .25, 1.9);
	float by_lamp = clamp(1.+1.5*dot(bent-n, normalize(lamp-at)), .25, 1.9);
	RoomLight baked = room_light(light_page, tint_page, UV2, light_scale);
	vec3 arriving = baked.tone*(baked.light.x*by_sky*dewey_sky+baked.light.y*by_lamp*dewey_lamp)+baked.light.z*dewey_pool;
#ifndef HALL
	if (!bath && dewey_screen.g > 0.) {
		vec3 to = vec3(.15, 1.49, 2.21)-at;
		float far = dot(to, to)+.15;
		to = normalize(to);
		arriving += dewey_screen*clamp(dot(bent, to), 0., 1.)*clamp(-to.x, 0., 1.)/far*mix(baked.near, 1., .3);
	}
#endif
	vec3 colour = tint*(OUTPUT_IS_SRGB ? to_linear(texture(picture, uv).rgb) : texture(picture, uv).rgb);
	vec3 way = normalize(at-(inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD, 1.)).xyz);
	float grazing = pow(1.-clamp(-dot(way, bent), 0., 1.), 5.);
	vec3 straight = mix(vec3(.04), colour, metal);
	vec3 gloss = straight+(max(vec3(1.-rough), straight)-straight)*grazing;
	float lod = clamp(7.+log2(rough*rough+.0015), 0., 7.);
	vec3 seen = reflect(way, bent);
#ifdef HALL
	// Two pictures of one space: between them each gives way to the other.
	vec3 shine = vec3(0.);
	if (front < 1.) shine += (1.-front)*mirrored(sky_a, lamp_a, boxed(at, seen, low_a, high_a, eye_a), lod);
	if (front > 0.) shine += front*mirrored(sky_b, lamp_b, boxed(at, seen, low_b, high_b, eye_b), lod);
#else
	vec3 shine = bath ? mirrored(sky_b, lamp_b, boxed(at, seen, low_b, high_b, eye_b), lod)
		: mirrored(sky_a, lamp_a, boxed(at, seen, low_a, high_a, eye_a), lod);
#endif
	float open = mix(baked.near, 1., .25);
	vec3 c = colour*(1.-metal)*arriving+shine*gloss*open*(1.-.55*rough);
	ALBEDO = vec3(0.);
	SPECULAR = 0.;
	ROUGHNESS = 1.;
	EMISSION = OUTPUT_IS_SRGB ? to_emission(c) : c;
}
