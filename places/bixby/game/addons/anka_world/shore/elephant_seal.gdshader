shader_type spatial;

uniform float seconds = 0.0;
uniform float caller = -1.0;
uniform float call_pose = 0.0;
varying vec3 hide;
varying float salt;

mat2 turn(float a) {
	float c = cos(a), s = sin(a);
	return mat2(vec2(c, s), vec2(-s, c));
}

float gesture(float t, float duration) {
	return smoothstep(0., .78, t) * (1. - smoothstep(duration - 1.22, duration, t));
}

void vertex() {
	vec3 p = VERTEX;
	vec3 phase = INSTANCE_CUSTOM.rgb;
	float age = seconds + 144. * phase.x;
	salt = phase.z;
	hide = p;

	// Juveniles at rest breathe in bouts at ~9.2/min. Leave long quiet spells.
	float breaths = (9.2 + 2.6 * (phase.y - .5)) * age / 60.;
	float breath = gesture(mod(age, 112.), 30.) * (.5 - .5 * cos(TAU * breaths));
	float ribs = 1. - smoothstep(.1, 1.14, abs(p.x - .45));
	p.y += max(0., p.y) * .052 * breath * ribs;
	p.z *= 1. + .018 * breath * ribs;

	// A relaxed lateral curl, then a head lift which rotates the whole muzzle
	// and eyes with the spine. Callers rise ahead of the first audible pulse.
	float lift = gesture(mod(age, 29. + 23. * phase.y), 4.6) * (.15 + .58 * phase.z);
	if (abs(INSTANCE_CUSTOM.a * 255. - caller) < .5) lift = max(lift, call_pose);
	float neck = smoothstep(.43, 1.72, p.x);
	float yaw = (phase.y - .5) * .34 + .15 * lift * sin(age * 2.25);
	mat2 up = turn(neck * lift);
	mat2 side = turn(yaw * neck);
	p.xy = up * (p.xy - vec2(.86,.22)) + vec2(.86,.22);
	p.xz = side * (p.xz - vec2(.86,0.)) + vec2(.86,0.);
	NORMAL.xy = up * NORMAL.xy;
	NORMAL.xz = side * NORMAL.xz;

	// Opposed hind fans flex. The exposed fore flipper sweeps back and up.
	if (UV.x > 1.5) {
		float flex = gesture(mod(age, 46. + 11. * phase.z), 3.7);
		float wrist = smoothstep(.45,.95,1.5 - p.x);
		if (p.z * (phase.z - .5) > 0.) {
			mat2 sweep = turn(-flex * wrist * (.68 + .36 * sin(5.5 * age)));
			p.xy = sweep * (p.xy - vec2(1.03,.24)) + vec2(1.03,.24);
			NORMAL.xy = sweep * NORMAL.xy;
		}
	} else if (UV.x > .5) {
		float fan = gesture(mod(age, 37. + phase.x * 19.), 3.5);
		float angle = fan * (.28 + .19 * sin(4.2 * age + sign(p.z)));
		mat2 kick = turn(-angle * smoothstep(1.76,2.08,-p.x));
		p.xy = kick * (p.xy - vec2(-1.8,.12)) + vec2(-1.8,.12);
		NORMAL.xy = kick * NORMAL.xy;
	}
	VERTEX = p;
}

float grain(vec3 p) {
	p = fract(p * .1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	// Fine flecks of dry sand settle above the flanks. Attenuate subpixel grain.
	float scale = max(length(dFdx(hide)), length(dFdy(hide)));
	float freckle = grain(floor(hide * 64. + salt * 50.)) - .5;
	float speck = freckle * (1. - smoothstep(.008,.04,scale));
	float dry = smoothstep(.12,.49,hide.y + speck * .13);
	float fold = smoothstep(.82,1.53,hide.x) * (1. - smoothstep(1.55,1.87,hide.x));
	float crease = .045 * fold * sin(60. * hide.x + hide.z * hide.z * 10. - 4. * hide.y);
	float light = .71 + .17 * dry + crease + speck * .18;
	vec3 colour = COLOR.rgb * light;
	ALBEDO = OUTPUT_IS_SRGB ? colour : pow(max(colour, vec3(.0)), vec3(2.2));
	ROUGHNESS = .51 + .31 * dry;
	SPECULAR = .27;
}
