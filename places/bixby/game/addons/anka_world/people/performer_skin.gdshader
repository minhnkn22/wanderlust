shader_type spatial;
// The head of a performer: face, ears, neck, eyes and mouth in one mesh (tools/people/performer.py). Their picture holds only the face; its alpha is how deep a
// fold lies, the relief holds the slope and the gloss. On the vertices: R open sky, G how sharply the surface curves, B eye, and on the scalp how dense the roots
// are, A mouth. UV2: what it is, and how far inside the hairline.
#include "performer.gdshaderinc"
uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D pores : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 roots = vec3(0.012, 0.008, 0.006);
uniform vec3 flesh = vec3(0.45, 0.24, 0.16);	// where there is no picture: neck, ears, back
uniform vec3 dye = vec3(0.04, 0.018, 0.008);	// of the iris
uniform vec3 sheet = vec3(0.30, 0.30, 0.0);	// metres of the picture, across and down
uniform float seed = 0.0;
uniform vec3 tint = vec3(1.0);	// another skin than that of the picture, as a share of it
uniform float bald = 0.0;
uniform vec3 eyes[2];
// Where the eyes look beyond the head: aside and up, radians.
uniform vec2 eye_look = vec2(0.0);
varying flat int kind;
varying vec3 own_n;

void vertex() {
	kind = int(UV2.x + 0.5);
	vec3 v = VERTEX, n = NORMAL, t = TANGENT;
	shaped(VERTEX_ID, v, n);
	if (kind == 2) {
		vec3 middle = v.x < 0.0 ? (eyes[0].x < 0.0 ? eyes[0] : eyes[1]) : (eyes[0].x < 0.0 ? eyes[1] : eyes[0]);
		v = looking(v - middle, eye_look) + middle;
		n = looking(n, eye_look);
	}
	float hand = dot(cross(NORMAL, TANGENT), BINORMAL) < 0.0 ? -1.0 : 1.0;
	posed(CUSTOM0, v, n, t);
	VERTEX = v;
	NORMAL = n;
	TANGENT = t;
	BINORMAL = cross(n, t) * hand;
	own_n = n;
}

void fragment() {
	bool pictured = kind == 0;
	float mask = pictured ? 1.0 - smoothstep(0.970, 0.995, UV.x) : 0.0;
	vec4 base = texture(picture, UV);
	vec3 r = texture(relief, UV).rgb;
	float eye = kind == 2 ? 1.0 : 0.0;
	float tooth = kind == 5 ? 1.0 : 0.0;
	float skin = 1.0 - eye - tooth;
	float fold = (1.0 - base.a) * mask;
	vec3 smooth_normal = normalize(NORMAL);
	vec2 slope = (r.rg * 2.0 - 1.0) * 0.3 * mask;
	vec3 c = mix(flesh, base.rgb, mask) * tint * (1.0 - 0.45 * fold);
	vec2 metres = pictured ? UV * sheet.xy : UV * 0.30;
	float shine = mix(0.35, r.b, mask);
	// The brows of the picture. Hair does not shine as skin does.
	const vec3 SEEN = vec3(0.30, 0.59, 0.11);
	float drawn = mask * (1.0 - smoothstep(0.30, 0.62, dot(base.rgb, SEEN) / dot(flesh, SEEN)));
	float pore = 0.5;
	float wet = 0.0;
	float locks = 0.0;
	float glint = 0.0;
	if (kind <= 1) {
		// What the camera did not see: how blood and pores vary, finer than the picture.
		vec2 fine = metres / 0.30;
		float blood = noise(fine * 38.0 + seed * 1.7) * 0.6 + noise(fine * 105.0 + seed) * 0.4 - 0.5;
		c *= vec3(1.0) + vec3(0.06, -0.12, -0.14) * blood * mix(1.5, 0.3, mask);
		// A neck sees less of the sun than a face, and is never as even as paint.
		c *= mix(vec3(0.89, 0.91, 0.91) * (0.92 + 0.16 * noise(fine * 190.0 + seed)), vec3(1.0), mask);
		vec4 a = texture(pores, fine * 9.0);
		vec4 b = texture(pores, fine.yx * 23.0);
		slope += ((a.rg - 0.5) * 0.80 + (b.gr - 0.5) * 0.65) * mix(0.9, 0.45, mask);
		c *= 1.0 + (a.a - 0.5) * mix(0.14, 0.05, mask);
		pore = a.a;
		if (pictured) {
			// Roots on the scalp, so that nothing pale shows between the strips. UV2.y is 0.5 where they begin and one more is 24 mm.
			float inside = (UV2.y - 0.5) * 24.0 + (noise(metres * 900.0) - 0.5) * 3.0;
			float dense = mix(COLOR.b, 0.98, smoothstep(3.0, 11.0, inside) * smoothstep(0.5, 0.8, COLOR.b)) * (1.0 - bald);
			locks = dense * (0.66 * smoothstep(-5.8, 8.8, inside) + 0.34 * smoothstep(1.5, 11.2, inside)) * (0.90 + 0.10 * noise(metres * 2600.0));
		}
	} else if (kind == 6) {
		// The rims of the lids and the corner of the eye.
		c = mix(flesh, vec3(0.42, 0.17, 0.13), 0.45) * tint;
		shine = 1.0;
	} else if (kind == 3) {
		c = vec3(0.17, 0.045, 0.040);
		shine = 1.0;
	} else if (kind == 4) {
		c = vec3(0.34, 0.120, 0.105) * (0.85 + 0.3 * noise(metres * 2400.0));
		shine = 0.9;
	} else if (kind == 5) {
		c = vec3(0.64, 0.575, 0.485);
	} else {
		// Drawn, not pictured. One unit of the sheet is 0.30 m on the ball; an iris is 11.3 mm across.
		vec2 e = UV - vec2(0.5);
		float mm = length(e) * 1000.0;	// iris 19, pupil 6
		float turn = atan(e.y, e.x);
		float low = COLOR.g * 8.0;	// mm above the lower lid
		float corner = smoothstep(18.0, 46.0, abs(e.x) * 1000.0);
		c = mix(vec3(0.46, 0.41, 0.36), vec3(0.36, 0.21, 0.17), corner * 0.75);
		float vein = (1.0 - smoothstep(0.0, 0.075, abs(noise(vec2(turn * 9.0 + 1.6 * noise(e * 90.0 + seed), mm * 0.063) + seed) - 0.5))) * smoothstep(20.0, 40.0, mm);
		c = mix(c, vec3(0.40, 0.13, 0.09), vein * (0.12 + 0.20 * corner));
		float streak = noise(vec2(turn * 11.0, mm * 0.10 + 3.0)) * 0.6 + noise(vec2(turn * 26.0, mm * 0.25)) * 0.4;
		vec3 brown = mix(dye * 1.15, dye * 0.42, smoothstep(8.0, 17.0, mm)) * (0.50 + 1.0 * streak);
		brown *= mix(1.0, 0.25, smoothstep(14.5, 18.5, mm));
		brown = mix(vec3(0.0015), brown, smoothstep(5.6, 6.6, mm));
		c = mix(c, brown, (1.0 - smoothstep(17.6, 20.6, mm)));
		c *= mix(0.16, 1.0, COLOR.r);
		// Tears stand along the lower lid.
		wet = (1.0 - smoothstep(0.35, 1.1, low)) * smoothstep(-0.7, 0.0, low);
		vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
		NORMAL = normalize(mix(smooth_normal, normalize(smooth_normal + up * 0.9), wet));
		glint = 1.0;
	}
	locks *= skin;
	skin -= locks;
	if (skin > 0.001) NORMAL = normalize(smooth_normal + TANGENT * slope.x + BINORMAL * slope.y);
	c = mix(c, roots, locks);
	flat_n = smooth_normal;
	strand = normalize(BINORMAL + TANGENT * 0.2);
	// The lips keep sun and lamps out of the mouth.
	float inside_ = kind == 3 || kind == 4 ? 1.0 : 0.0;
	part = vec4(skin * (1.0 - 0.7 * drawn) * (1.0 - 0.65 * inside_), locks, eye, tooth * 0.8);
	float open_ = mix(COLOR.r, max(COLOR.r, 0.55), tooth);
	misc = vec4(mix(open_, 1.0, eye) * 0.25, 0.0, 0.0, 0.02);
	wrap = clamp(FREE_PATH * max(COLOR.g * 200.0 * (1.0 - eye), 14.0), vec3(0.0), vec3(0.55));
	float rough = clamp(mix(0.62, 0.36, shine) + 0.15 * fold + (pore - 0.5) * 0.14 + 0.25 * drawn, 0.2, 0.8) * skin + 0.5 * locks + 0.09 * eye + 0.24 * tooth;
	float gloss = 0.418 * skin * (1.0 - 0.8 * drawn) * (1.0 - 0.9 * inside_) + 0.08 * locks + 0.395 * eye + 0.42 * tooth;
	float shade = mix(0.22, 1.0, smoothstep(0.0, 0.75, open_)) * (1.0 - fold) * mix(1.0, 0.5, COLOR.a * (1.0 - 0.6 * tooth)) * mix(1.0, 0.45, locks);
	vec3 lit = vec3(0.0);
	if (baked > 0.5) {
		mat3 home = homeward(MODEL_MATRIX, INV_VIEW_MATRIX);
		vec3 n = normalize(home * NORMAL), s = normalize(home * smooth_normal), v = normalize(home * VIEW);
		// Red light spreads under the skin: it knows the large shape, blue the fine one.
		vec3 sharp = arriving(n), soft = arriving(s);
		vec3 come = vec3(mix(sharp.r, soft.r, 0.7), mix(sharp.g, soft.g, 0.4), mix(sharp.b, soft.b, 0.2));
		// What is shut in is lit by skin and not by the room.
		vec3 bled = pow(vec3(shade), mix(vec3(1.0), vec3(0.86, 1.0, 1.04), skin));
		lit = c * come * bled;
		vec3 back = reflect(-v, n);
		float f = gloss * 0.08 + gloss * 1.6 * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0) * (1.0 - rough) * (1.0 - rough);
		float nh = clamp(dot(n, normalize(key + v)), 0.0, 1.0);
		lit += arriving(back) * f * shade;
		// A window is bright and small, and so is what skin and eyes show of it.
		lit += key_light * (ggx(nh, max(dot(n, v), 0.30), max(dot(n, key), 0.0), max(rough, 0.16)) * max(dot(n, key), 0.0) * gloss * 0.07) * mix(1.0, 7.0, glint) * shade;
	}
	lit += c * glowing(NORMAL, VIEW_MATRIX) * shade;
	EMISSION = lit;
	ALBEDO = c * mix(0.90, 1.0, eye) * (1.0 - baked);
	ROUGHNESS = rough;
	SPECULAR = gloss * (1.0 - baked);
	AO = shade;
	AO_LIGHT_AFFECT = 0.35;
}
