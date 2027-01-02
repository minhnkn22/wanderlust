shader_type spatial;
render_mode cull_back;
#include "../lamplight.gdshaderinc"
#include "../environment/field.gdshaderinc"
// Painted and bare metal, plastic, concrete and timber of street furniture, in the colour of each corner.
// COLOR.a is roughness. Below 0.02 it is the glass of a lamp and shines by `lit`. Below 0.3 it is bare metal.
uniform float lit = 0.0;
// How grainy earth, stone and concrete are, which is to say all with a roughness over 0.8. Off for places that were judged without.
uniform float grain = 0.0;
uniform vec3 lamp : source_color = vec3(1.0, 0.86, 0.66);
// Surface wetness (0 = dry, unchanged by default).
uniform float wet = 0.0;
// Opt-in weathering, rain streaks, dirt foot, scuffs and micro-bump (0 = off, unchanged by default).
uniform float worn = 0.0;
// Opt-in metres between joints of plastered walls, across and up (vec2(0.0) = off).
uniform vec2 joints = vec2(0.0);
varying vec3 at;
varying float dice;

float ware_dot3(vec3 i) {
	i = fract(i * vec3(0.1031, 0.1030, 0.0973));
	i += dot(i, i.yxz + 33.33);
	return fract((i.x + i.y) * i.z);
}

float ware_speck3(vec3 p) {
	vec3 i = floor(p), f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(ware_dot3(i), ware_dot3(i + vec3(1, 0, 0)), f.x), mix(ware_dot3(i + vec3(0, 1, 0)), ware_dot3(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(ware_dot3(i + vec3(0, 0, 1)), ware_dot3(i + vec3(1, 0, 1)), f.x), mix(ware_dot3(i + vec3(0, 1, 1)), ware_dot3(i + vec3(1, 1, 1)), f.x), f.y), f.z) - 0.5;
}

float speck(vec3 p) {
	vec3 i = floor(p), f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	vec4 x = i.x + vec4(0.0, 1.0, 0.0, 1.0), y = i.y + vec4(0.0, 0.0, 1.0, 1.0);
	vec4 a = fract(sin(x * 12.99 + y * 78.23 + i.z * 37.72) * 43758.5), b = fract(sin(x * 12.99 + y * 78.23 + (i.z + 1.0) * 37.72) * 43758.5);
	vec4 c = mix(a, b, f.z);
	return mix(mix(c.x, c.y, f.x), mix(c.z, c.w, f.x), f.y) - 0.5;
}

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	dice = fract(sin(dot(floor(MODEL_MATRIX[3].xz * 4.0), vec2(12.99, 78.23))) * 43758.5);
}

void fragment() {
	float a = COLOR.a;
	vec3 out_ = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	AO = anka_field_surface(at, out_).x;
	// Rain dust on what looks up, splashes near the ground.
	float up = clamp(out_.y, 0.0, 1.0);
	float h_mod = fract(at.y / 50.0) * 50.0;
	float low = (1.0 - smoothstep(0.0, 0.6, h_mod - 0.1));
	vec3 colour = COLOR.rgb * mix(0.93, 1.05, dice);
	colour = mix(colour, vec3(0.24, 0.21, 0.17), 0.16 * up + 0.14 * low);
	float rough = clamp(a + 0.15 * low, 0.2, 1.0);
	if (a >= 0.3 && worn > 0.0) {
		float pixel = max(length(dFdx(at)), length(dFdy(at)));
		vec3 q = fract(at / 256.0) * 256.0;
		float wall = 1.0 - smoothstep(0.2, 0.5, abs(out_.y));
		float broad = ware_speck3(q * 0.31) * 0.6 + ware_speck3(q * 0.93 + 7.0) * 0.4;
		float mid = ware_speck3(q * 3.7 + 3.0) * (1.0 - smoothstep(0.12, 0.4, pixel));
		float fine = ware_speck3(q * 38.0) * (1.0 - smoothstep(0.009, 0.03, pixel)) + ware_speck3(q * 150.0) * 0.8 * (1.0 - smoothstep(0.002, 0.008, pixel));
		float tone = broad * 0.16 + mid * 0.09 + fine * 0.13;
		float along = abs(out_.x) > abs(out_.z) ? q.z : q.x;
		float thread = ware_speck3(vec3(along * 5.3, q.y * 0.22, 3.0)) + 0.5 * ware_speck3(vec3(along * 17.0, q.y * 0.4, 9.0)) * (1.0 - smoothstep(0.02, 0.08, pixel));
		float streak = smoothstep(0.12, 0.6, thread) * wall * (1.0 - smoothstep(0.05, 0.35, pixel));
		float foot = (1.0 - smoothstep(0.0, 1.3, h_mod - 0.1 + ware_speck3(vec3(along * 1.7, 1.0, 2.0)) * 0.9)) * wall;
		colour *= 1.0 + tone * worn;
		colour = mix(colour, colour * vec3(0.62, 0.59, 0.54), (streak * 0.42 + foot * 0.34) * worn);
		if (joints.x > 0.0 && wall > 0.5) {
			vec2 cell = vec2(along, h_mod) / joints;
			vec2 gap = (0.5 - abs(fract(cell) - 0.5)) * joints;
			float line = min(gap.x, gap.y);
			float share = clamp(0.012 / max(pixel, 0.012), 0.0, 1.0);
			colour *= 1.0 - 0.38 * share * (1.0 - smoothstep(0.004, 0.012 + pixel, line));
			colour *= 1.0 + (ware_dot3(vec3(floor(cell), 4.0)) - 0.5) * 0.045;
		}
		if (up > 0.9 && h_mod < 0.4) {
			float rub = smoothstep(0.05, 0.42, broad + mid * 0.7);
			colour = mix(colour, mix(colour, vec3(dot(colour, vec3(0.33))) * 1.25, 0.35), rub * 0.6 * worn);
			float scuff = smoothstep(0.37, 0.48, ware_speck3(vec3(q.x * 2.1 + q.z * 1.3, 5.0, q.z * 9.0 - q.x * 4.0))) * (1.0 - smoothstep(0.03, 0.12, pixel));
			colour *= 1.0 - 0.22 * scuff * worn;
			rough = clamp(rough + 0.12 * rub - 0.05 * mid, 0.25, 1.0);
			float pool = wet * smoothstep(-0.1, 0.22, broad + wet * 0.35 - 0.12);
			colour *= mix(1.0, 0.62, wet);
			rough = mix(mix(rough, 0.45, wet), 0.05, pool);
		} else {
			colour *= mix(1.0, 0.82, wet * (0.4 + 0.6 * up));
			rough = mix(rough, 0.4, wet * 0.6);
		}
		float bump = fine * 0.0005 + mid * 0.0018;
		vec3 dx = dFdx(VERTEX), dy = dFdy(VERTEX);
		vec3 r1 = cross(dy, NORMAL), r2 = cross(NORMAL, dx);
		float det = dot(dx, r1);
		vec3 slope = sign(det) * (dFdx(bump) * r1 + dFdy(bump) * r2);
		NORMAL = normalize(abs(det) * NORMAL - slope * worn * (1.0 - wet * 0.7));
	} else {
		if (grain > 0.0 && a > 0.8) {
			float pixel = max(length(dFdx(at)), length(dFdy(at))), earth = smoothstep(0.93, 0.96, a);
			vec3 q = fract(at / 64.0) * 64.0;
			float g = speck(q * 9.0) * 0.5 + speck(q * 41.0) * (1.0 - smoothstep(0.01, 0.03, pixel)) + speck(q * 170.0) * (1.0 - smoothstep(0.002, 0.008, pixel));
			colour *= 1.0 + g * grain * mix(0.45, 1.1, earth);
		}
		if (wet > 0.0) {
			colour *= 1.0 - wet * mix(0.15, 0.55, up);
			rough = mix(rough, 0.4, 0.7 * wet * step(0.3, a));
		}
	}
	if (a < 0.02) {
		ALBEDO = vec3(0.6);
		ROUGHNESS = 0.2;
		EMISSION = lamp * lit;
	} else {
		ALBEDO = colour;
		ROUGHNESS = clamp(a + 0.15 * low, 0.2, 1.0);
		if (worn > 0.0 || wet > 0.0) ROUGHNESS = rough;
		METALLIC = a < 0.3 ? 0.85 : 0.0;
		EMISSION = colour * anka_lamplight(at, CAMERA_POSITION_WORLD);
	}
}
