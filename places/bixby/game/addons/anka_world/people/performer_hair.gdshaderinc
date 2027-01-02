// Hair, brows and lashes of a performer: each hair is a strip that turns to the eye (tools/people/performer.py).
// UV: which side of the strip, and root to tip. UV2: how wide in millimetres, and a number by which hairs differ. On the vertices: RGB the square root of the
// colour, A how much sky the hair above lets through. NORMAL is that of the whole head of hair, TANGENT goes along the hair.
#include "performer.gdshaderinc"
uniform vec2 gain = vec2(1.0);	// farther off fewer hairs are drawn: how much wider each is then
uniform vec3 dyed = vec3(1.0);	// another colour over their own
uniform float thinnest = 0.35;	// how little of a pixel a hair may cover before it goes
uniform float covered = 0.0;	// helmet coverage 0..1
uniform mat4 shell = mat4(1.0);	// inverse helmet ellipsoid in skeleton space
varying float cover;
varying float thin;
varying float unlike;	// how much hairs differ in what they throw back: far away single ones would flash

void vertex() {
	vec3 v = VERTEX, n = NORMAL, t = TANGENT;
	shaped(VERTEX_ID, v, n);
	posed(CUSTOM0, v, n, t);
	if (covered > 0.001) {
		vec3 in_shell = (shell * vec4(v, 1.0)).xyz;
		float dist_shell = length(in_shell);
		float cap_mask = smoothstep(-0.18, 0.08, in_shell.y);
		if (dist_shell > 0.92 && cap_mask > 0.0) {
			vec3 pressed = in_shell * (mix(dist_shell, 0.92, cap_mask * covered) / dist_shell);
			v = (inverse(shell) * vec4(pressed, 1.0)).xyz;
		}
	}
	vec3 place = (MODEL_MATRIX * vec4(v, 1.0)).xyz;
	bool flat_ = PROJECTION_MATRIX[3][3] > 0.5;
	vec3 eye = flat_ ? INV_VIEW_MATRIX[2].xyz : INV_VIEW_MATRIX[3].xyz - place;
	vec3 along = normalize((MODEL_MATRIX * vec4(t, 0.0)).xyz);
	vec3 across = cross(along, normalize(eye));
	float wide = UV2.x * 0.001;
	thin = 1.0 - smoothstep(0.14, 0.38, UV2.x);
	cover = 1.0;
	unlike = UV2.y - 0.5;
	if (!flat_) {
		float pixel = 2.0 * length(eye) / (VIEWPORT_SIZE.y * abs(PROJECTION_MATRIX[1][1]));
		unlike *= 1.0 - 0.75 * smoothstep(0.0007, 0.003, pixel);
		wide *= mix(mix(1.0, gain.x, smoothstep(0.0016, 0.0023, pixel)), gain.y, smoothstep(0.0068, 0.0099, pixel));
		// No strip is thinner than a pixel. It lets the rest of the light through instead.
		float least = pixel * 1.1 * smoothstep(0.007, 0.072, UV2.x);
		cover = wide / max(max(wide, least), 1e-6);
		wide = max(wide, least);
	}
	v += transpose(mat3(MODEL_MATRIX)) * across / dot(MODEL_MATRIX[0].xyz, MODEL_MATRIX[0].xyz) / max(length(across), 0.0002) * 0.5 * UV.x * wide;
	VERTEX = v;
	NORMAL = n;
	TANGENT = t;
}

void fragment() {
	float edge = UV.x;
	// Hairs side by side on the strip, as many as the picture can show.
	float px = clamp(fwidth(edge), 0.01, 6.0);
	float twist = UV2.y * 731.0 + UV.y * 1.33 + 0.59 * sin(UV.y * 14.0 + UV2.y * 52.0);
	float streak = 0.0;
	if (px < 2.1) streak = (1.0 - smoothstep(0.58, 2.1, px)) * (1.0 - 0.95 * thin) * 0.30 * sin(5.6 * edge + twist);
	if (px < 0.87) streak += (1.0 - thin) * ((1.0 - smoothstep(0.22, 0.87, px)) * 0.47 * sin(13.81 * edge + 1.496 * twist) + (1.0 - smoothstep(0.07, 0.43, px)) * 0.28 * sin(29.7 * edge + 1.84 * twist));
	float a = 1.0 - smoothstep(0.52, 1.17, abs(edge));
	ALPHA = clamp((0.86 + 0.079 * streak + 0.053 * UV2.y) * (0.43 + 0.689 * a) * mix(thinnest, 1.0, cover), 0.0, 1.0);
#ifdef ANKA_LASH
	ALPHA = clamp((1.0 - smoothstep(0.35, 1.0, abs(edge))) * cover * 1.25, 0.0, 1.0);
#else
	ALPHA_SCISSOR_THRESHOLD = 0.214;
	ALPHA_ANTIALIASING_EDGE = 0.139;
	ALPHA_TEXTURE_COORDINATE = vec2(edge, UV.y * 249.0);
#endif
	float open_ = clamp(COLOR.a, 0.14, 1.0);
	vec3 c = COLOR.rgb * COLOR.rgb * dyed * (1.0 + 0.45 * streak);
	flat_n = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	strand = normalize(TANGENT);
	// A hair mirrors a whole ring of the sky, of which the part toward the eye is seen, and each hair stands a little otherwise.
	vec3 b = VIEW - strand * dot(VIEW, strand);
	vec3 n = normalize(flat_n * 0.75 + b * inversesqrt(max(dot(b, b), 1e-4)) * 0.45 + strand * 0.30 * unlike);
	part = vec4(0.0, 1.0, 0.0, 0.0);
	misc = vec4(open_, streak + unlike, 0.0, clamp(dot(c, vec3(0.3, 0.59, 0.11)), 0.004, 0.95));
	wrap = vec3(0.0);
	float shade = mix(0.45, 1.4, open_);
	vec3 lit = vec3(0.0);
	if (baked > 0.5) {
		mat3 home = homeward(MODEL_MATRIX, INV_VIEW_MATRIX);
		vec3 s = normalize(home * flat_n), v = normalize(home * VIEW), l = normalize(home * strand);
		lit = c * arriving(s) * shade * 0.9;
		lit += arriving(normalize(home * n)) * mix(0.010, 0.050, open_) * (1.0 + 0.7 * unlike);
		lit += key_light * hair_shine(l, key, v, max(c, vec3(0.004))) * clamp((dot(s, key) + 0.35) / 1.35, 0.0, 1.0) * open_ * 1.6;
	}
	lit += c * glowing(flat_n, VIEW_MATRIX) * shade * 0.9;
	NORMAL = n;
	EMISSION = lit;
	ALBEDO = c * (1.0 - baked);
	// In the shade dark hair is seen by the sky in it and by little else.
	SPECULAR = mix(0.10, 0.66, open_) * (1.0 + 0.7 * unlike) * (1.0 - baked);
	ROUGHNESS = 0.5;
	AO = min(shade, 1.0);
	AO_LIGHT_AFFECT = 0.3;
}
