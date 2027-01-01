// What skin, hair and cloth of a performer share (performer.gd): how the recorded bones and the shapes of the face move a point, and how the surface takes light.
// The lobes for skin and hair are those of person.gdshaderinc, which names their papers. The baked light is that of roomlight: six sides of whoever stands there.
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
#define ANKA_PLAIN
#endif

// A turn and a way for each bone across, a frame in each row.
uniform sampler2D motion : filter_nearest, repeat_disable;
uniform float row = 0.0;
uniform vec3 neck_at = vec3(0.0, 1.52, 0.0);
uniform vec3 head_at = vec3(0.0, 1.59, 0.0);
// Where the head is turned beyond the recording: aside and up, radians.
uniform vec2 gaze = vec2(0.0);

// For every shape and point that any of them moves: how far it goes, and how its light turns.
uniform sampler2D shapes : filter_nearest, repeat_disable;
uniform int shape_rows = 0;
uniform int shape_points = 0;
// Which shape, and how much of it. The first nought ends them.
uniform vec2 doing[8];

// Light that was worked out beforehand for where somebody stands, for surfaces that look along +x, -x, +y, -y, +z, -z of their own, for each unit of sky and of lamps.
// 0 leaves everything to the sun and the sky of the engine.
uniform float baked = 0.0;
uniform vec3 sky_from[6];
uniform vec3 lamp_from[6];
uniform vec3 sky_light = vec3(1.0);
uniform vec3 lamp_light = vec3(1.0);

// Light from one side, where a lamp would cost new shaders (player.gd has the same): how much, and where from in the world.
uniform vec3 glow = vec3(0.0);
uniform vec3 glow_from = vec3(0.0, 0.0, 1.0);

// Where most of the baked light comes from, and how much more than from the other side. performer.gd works it out.
uniform vec3 key = vec3(0.0, 1.0, 0.0);
uniform vec3 key_light = vec3(0.0);

varying vec4 part;	// skin, hair, eye, cloth
varying vec3 flat_n;	// the surface without its fine relief
varying vec3 strand;	// direction of the hair, view space
varying vec3 wrap;	// how far light spreads round a curve, by colour
varying vec4 misc;	// open sky, how this strand differs, fuzz of the cloth, pigment of hair as one grey

// Metres that red, green and blue travel in skin.
const vec3 FREE_PATH = vec3(0.00367, 0.00137, 0.00068);
// Chance on a grid of 256.
uniform sampler2D dots : filter_linear, repeat_enable;

float noise(vec2 p) {
	vec2 f = fract(p);
	return textureLod(dots, (floor(p) + f * f * (3.0 - 2.0 * f) + 0.5) / 256.0, 0.0).r;
}

vec3 spun(vec4 q, vec3 v) { return v + 2.0 * cross(q.xyz, cross(q.xyz, v) + q.w * v); }

vec3 looking(vec3 p, vec2 by) {
	float c = cos(by.y), s = sin(by.y);
	p = vec3(p.x, c * p.y - s * p.z, s * p.y + c * p.z);
	c = cos(by.x);
	s = sin(by.x);
	return vec3(c * p.x + s * p.z, p.y, -s * p.x + c * p.z);
}

void shaped(int id, inout vec3 v, inout vec3 n) {
	if (id >= shape_points) return;
	ivec2 at = ivec2((id % 512) * 2, id / 512);
	for (int i = 0; i < 8; i++) {
		if (doing[i].y == 0.0) break;
		ivec2 here = at + ivec2(0, int(doing[i].x) * shape_rows);
		v += doing[i].y * texelFetch(shapes, here, 0).xyz;
		n += doing[i].y * texelFetch(shapes, here + ivec2(1, 0), 0).xyz;
	}
}

// Bones 4 and 5 are neck and head. They turn to whom they look at, each round its own joint.
void posed(vec4 own, inout vec3 v, inout vec3 n, inout vec3 t) {
	vec3 to = vec3(0.0), up = vec3(0.0), along = vec3(0.0);
	float whole = 0.0;
	int first = int(row);
	float on = row - float(first);
	for (int k = 0; k < 4; k++) {
		int bone = int(own[k]);
		float share = own[k] - float(bone);
		if (share < 0.002) continue;
		whole += share;
		vec3 p = v, m = n, l = t;
		if (bone == 5 && dot(gaze, gaze) > 0.0) {
			p = looking(p - head_at, gaze * 0.6) + head_at;
			m = looking(m, gaze * 0.6);
			l = looking(l, gaze * 0.6);
		}
		if ((bone == 4 || bone == 5) && dot(gaze, gaze) > 0.0) {
			p = looking(p - neck_at, gaze * 0.4) + neck_at;
			m = looking(m, gaze * 0.4);
			l = looking(l, gaze * 0.4);
		}
		for (int f = 0; f < 2; f++) {
			float weight = share * (f == 0 ? 1.0 - on : on);
			if (weight == 0.0) continue;
			vec4 q = texelFetch(motion, ivec2(bone * 2, first + f), 0);
			to += weight * (spun(q, p) + texelFetch(motion, ivec2(bone * 2 + 1, first + f), 0).xyz);
			up += weight * spun(q, m);
			along += weight * spun(q, l);
		}
	}
	v = to / max(whole, 0.001);
	n = normalize(up);
	t = normalize(along);
}

vec3 six(vec3 sides[6], vec3 n) {
	vec3 share = n * n;
	return share.x * (n.x > 0.0 ? sides[0] : sides[1]) + share.y * (n.y > 0.0 ? sides[2] : sides[3]) + share.z * (n.z > 0.0 ? sides[4] : sides[5]);
}

// What arrives on a surface that looks along `n`, in the space of whoever stands there.
vec3 arriving(vec3 n) { return six(sky_from, n) * sky_light + six(lamp_from, n) * lamp_light; }

// From the view to the space of whoever stands there. They are never stretched, only scaled.
mat3 homeward(mat4 model, mat4 inv_view) { return transpose(mat3(model)) * mat3(inv_view); }

// What the glow brings to a surface that looks along `n` in the view. It spreads softly, as from a window.
vec3 glowing(vec3 n, mat4 view) {
	float c = dot(n, normalize((view * vec4(glow_from, 0.0)).xyz));
	return glow * clamp((c + 0.35) / 1.35, 0.0, 1.0);
}

float ggx(float nh, float nv, float nl, float rough) {
	float a = rough * rough;
	float a2 = a * a;
	float d = (nh * a2 - nh) * nh + 1.0;
	return a2 / (PI * d * d) * 0.5 / max(mix(2.0 * nl * nv, nl + nv, a), 1e-4);
}

float schlick(float f0, float c) {
	float m = clamp(1.0 - c, 0.0, 1.0);
	float m2 = m * m;
	return f0 + (1.0 - f0) * m2 * m2 * m;
}

float gauss(float b, float x) { return exp(-0.5 * x * x / (b * b)) / (sqrt(TAU) * b); }

vec3 hair_shine(vec3 t, vec3 l, vec3 v, vec3 pigment) {
	float sl = clamp(dot(t, l), -1.0, 1.0);
	float sv = clamp(dot(t, v), -1.0, 1.0);
	float cl = sqrt(1.0 - sl * sl);
	float cv = sqrt(1.0 - sv * sv);
	float cd = max(cos(0.5 * abs(asin(sv) - asin(sl))), 1e-4);
	float cos_phi = clamp(dot(l - sl * t, v - sv * t) / max(cl * cv, 1e-3), -1.0, 1.0);
	// Broad enough that two locks a few degrees apart do not shine all or nothing; what differs is one hair from the next.
	float tilt = 0.26 * misc.y;
	float first = gauss(0.15, sl + sv + 0.07 + tilt) * 0.22 * sqrt(clamp(0.5 + 0.5 * cos_phi, 0.0, 1.0)) * min(schlick(0.046, sqrt(clamp(0.5 + 0.5 * dot(v, l), 0.0, 1.0))), 0.30);
	float f = schlick(0.046, cd * 0.5);
	vec3 second = gauss(0.30, sl + sv - 0.14 + tilt) * exp(17.0 * cos_phi - 16.78) * (1.0 - f) * (1.0 - f) * f * pow(pigment, vec3(0.8 / cd));
	return first + second;
}

void light() {
	if (baked < 0.5) {
		vec3 h = LIGHT + VIEW;
		h *= inversesqrt(max(dot(h, h), 1e-12));
		float vh = clamp(dot(VIEW, h), 0.0, 1.0);
		float nv = max(dot(NORMAL, VIEW), 1e-3);
		float nl = dot(NORMAL, LIGHT);
		float nh = clamp(dot(NORMAL, h), 0.0, 1.0);
		float c0 = max(nl, 0.0);
		float soft_nl = dot(flat_n, LIGHT);
		vec3 energy = LIGHT_COLOR * ATTENUATION;
		vec3 diffuse = vec3(0.0);
		vec3 shine = vec3(0.0);
		if (part.x > 0.01) {
			// Red light wanders farthest under the skin, so it sees the least of the relief and reaches farthest round a curve.
			vec3 c = mix(vec3(nl), vec3(soft_nl), vec3(0.65, 0.35, 0.15));
			diffuse += part.x * max((c + wrap) / ((1.0 + wrap) * (1.0 + wrap)), 0.0) * energy / PI;
			float film = ggx(nh, nv, c0, ROUGHNESS * 0.72);
			float under = ggx(nh, nv, c0, min(ROUGHNESS * 1.25, 1.0));
			shine += part.x * mix(under, film, 0.35) * schlick(0.028, vh) * c0 * energy;
		}
		if (part.y > 0.01) {
			vec3 pigment = vec3(misc.w);
			float body = clamp((soft_nl + 0.35) / 1.35, 0.0, 1.0);
			shine += part.y * misc.x * clamp(1.0 + 0.9 * misc.y, 0.15, 2.0) * hair_shine(strand, LIGHT, VIEW, pigment) * body * energy;
			float along = dot(strand, LIGHT);
			diffuse += part.y * clamp((soft_nl + 0.3) / 1.69, 0.0, 1.0) * mix(1.0, sqrt(max(1.0 - along * along, 0.0)), 0.5) * energy / PI;
		}
		float rest = part.z + part.w;
		if (rest > 0.01) {
			diffuse += rest * mix(c0, max((soft_nl + 0.2) / 1.44, 0.0), part.z) * energy / PI;
			shine += rest * ggx(nh, nv, c0, ROUGHNESS) * schlick(mix(0.036, 0.025, part.z), vh) * c0 * energy;
			// Loose fibres stand off cloth and catch light at the rim (the inverted Gaussian of Ashikhmin and Premoze 2007).
			if (misc.z > 0.01) {
				float s2 = max(1.0 - nh * nh, 1e-3);
				float d = 1.0 + 4.0 * exp(-nh * nh / (s2 * 0.25)) / (s2 * s2);
				shine += misc.z * d / (PI * 5.0) / (4.0 * (c0 + nv - c0 * nv) + 1e-3) * c0 * energy * 0.12;
			}
		}
		DIFFUSE_LIGHT += diffuse;
		SPECULAR_LIGHT += shine;
	}
}
