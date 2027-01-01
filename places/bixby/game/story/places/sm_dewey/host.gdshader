shader_type spatial;
// The host at his desk: people/standing.gdshader of the engine for one person in baked light, who turns his head.
// It sees to OUTPUT_IS_SRGB itself.
render_mode cull_disabled, ambient_light_disabled, fog_disabled;
#include "res://addons/anka_world/roomlight/roomlight.gdshaderinc"
uniform sampler2D map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D motion : filter_nearest, repeat_disable;
uniform float hair = 2.; // where the hair cards start in the picture, from the left
uniform float row;
uniform vec3 neck; // the joint his head turns about, in the pose of the mesh
uniform vec2 gaze; // aside and up, radians
// What reaches a surface that looks along +x, -x, +y, -y, +z, -z where he stands, for each unit of sky and of lamps.
uniform vec3 sky_from[6];
uniform vec3 lamp_from[6];
uniform vec3 dewey_sky = vec3(1.);
uniform vec3 dewey_lamp = vec3(1.);
varying vec3 facing;
varying vec3 at;

// Turned aside about y and then up about x, by a share of the whole.
vec3 looking(vec3 p, float share) {
	vec2 a = gaze*share;
	float c = cos(a.y), s = sin(a.y);
	p = vec3(p.x, c*p.y-s*p.z, s*p.y+c*p.z);
	c = cos(a.x);
	s = sin(a.x);
	return vec3(c*p.x+s*p.z, p.y, -s*p.x+c*p.z);
}

void vertex() {
	vec3 to = vec3(0.), up = vec3(0.);
	float whole = 0.;
	int first = int(row);
	float on = row-float(first);
	for (int k = 0; k < 4; k++) {
		int bone = int(CUSTOM0[k]);
		float share = CUSTOM0[k]-float(bone);
		if (share < .002) continue;
		whole += share;
		float turned = bone == 4 ? .45 : bone > 4 && bone < 8 ? 1. : 0.;
		for (int f = 0; f < 2; f++) {
			vec4 q = texelFetch(motion, ivec2(bone*2, first+f), 0);
			vec3 way = texelFetch(motion, ivec2(bone*2+1, first+f), 0).xyz;
			float weight = share*(f == 0 ? 1.-on : on);
			vec3 p = VERTEX+2.*cross(q.xyz, cross(q.xyz, VERTEX)+q.w*VERTEX)+way;
			vec3 n = NORMAL+2.*cross(q.xyz, cross(q.xyz, NORMAL)+q.w*NORMAL);
			if (turned > 0.) {
				vec3 joint = neck+2.*cross(q.xyz, cross(q.xyz, neck)+q.w*neck)+way;
				p = looking(p-joint, turned)+joint;
				n = looking(n, turned);
			}
			to += weight*p;
			up += weight*n;
		}
	}
	VERTEX = to/whole;
	NORMAL = normalize(up);
	at = VERTEX;
	facing = (MODEL_MATRIX*vec4(NORMAL, 0.)).xyz;
}

void fragment() {
	vec4 seen = texture(map, UV);
	vec3 colour = OUTPUT_IS_SRGB ? to_linear(seen.rgb) : seen.rgb;
	ALPHA = seen.a;
	ALPHA_SCISSOR_THRESHOLD = .4;
	vec3 n = normalize((INV_VIEW_MATRIX*vec4(NORMAL, 0.)).xyz);
	n = normalize((inverse(MODEL_MATRIX)*vec4(n, 0.)).xyz);
	vec3 share = n*n;
	vec3 from_sky = share.x*(n.x > 0. ? sky_from[0] : sky_from[1])+share.y*(n.y > 0. ? sky_from[2] : sky_from[3])+share.z*(n.z > 0. ? sky_from[4] : sky_from[5]);
	vec3 from_lamp = share.x*(n.x > 0. ? lamp_from[0] : lamp_from[1])+share.y*(n.y > 0. ? lamp_from[2] : lamp_from[3])+share.z*(n.z > 0. ? lamp_from[4] : lamp_from[5]);
	// Cards of hair lie on each other and on the head, and neither is as dark as rays between them find it.
	float open = max(COLOR.r, UV.x > hair ? .65 : .4);
	vec3 way = normalize(at-(inverse(MODEL_MATRIX)*vec4(CAMERA_POSITION_WORLD, 1.)).xyz);
	float edge = .03+.16*pow(1.-clamp(abs(dot(way, n)), 0., 1.), 4.);
	vec3 arriving = (from_sky*dewey_sky+from_lamp*dewey_lamp)*open;
	vec3 c = colour*arriving+arriving*edge*.35;
	ALBEDO = vec3(0.);
	SPECULAR = 0.;
	ROUGHNESS = 1.;
	EMISSION = OUTPUT_IS_SRGB ? to_emission(c) : c;
}
