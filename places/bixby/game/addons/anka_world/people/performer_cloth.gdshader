shader_type spatial;
render_mode cull_disabled;
// Clothes, shoes and hands of a performer. Picture: R light and dark of the cloth beside its own middle (0.5), G where trim runs. Relief: normal in R and G, gloss
// in B. UV2 is metres on the cloth. On the vertices: R open sky, G how far from an edge (1 = 8 cm), B the slot.
#include "performer.gdshaderinc"
uniform sampler2D picture : filter_linear_mipmap_anisotropic;
uniform sampler2D relief : filter_linear_mipmap_anisotropic;
uniform sampler2D weave_top : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D weave_legs : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 top = vec3(0.2);
uniform vec3 trim = vec3(0.2);
uniform vec3 legs = vec3(0.1);
uniform vec3 shoes = vec3(0.3);
uniform vec3 tie = vec3(0.5);
uniform vec3 shirt = vec3(0.7);	// what shows under an open jacket
uniform vec3 leather = vec3(0.05, 0.045, 0.042);
uniform vec3 sole = vec3(0.6);
uniform vec3 sock = vec3(0.5);
uniform vec3 skin = vec3(0.5, 0.3, 0.2);
uniform vec3 tint = vec3(1.0);
// One over metres a tile, roughness, fuzz, strength of relief.
uniform vec4 stuff_top = vec4(25.0, 0.92, 0.75, 0.9);
uniform vec4 stuff_legs = vec4(27.8, 0.80, 0.25, 0.8);
uniform float seed = 0.0;
varying flat float slot_;

void vertex() {
	slot_ = COLOR.b * 10.0;
	vec3 v = VERTEX, n = NORMAL, t = TANGENT;
	float hand = dot(cross(NORMAL, TANGENT), BINORMAL) < 0.0 ? -1.0 : 1.0;
	posed(CUSTOM0, v, n, t);
	VERTEX = v;
	NORMAL = n;
	TANGENT = t;
	BINORMAL = cross(n, t) * hand;
}

void fragment() {
	int slot = int(slot_ + 0.5);
	vec3 pic = texture(picture, UV).rgb;
	vec3 r = texture(relief, UV).rgb;
	NORMAL = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	vec3 n0 = NORMAL;
	vec3 n = vec3(r.rg * 2.0 - 1.0, 0.0);
	n.z = sqrt(max(1.0 - dot(n.xy, n.xy), 0.0));
	NORMAL = normalize(TANGENT * n.x + BINORMAL * n.y + n0 * n.z);
	float light_ = pic.r * 2.0;
	bool bare = slot == 3;
	bool cloth = slot == 0 || slot == 1 || slot == 4 || slot == 5 || slot == 9;
	vec3 c = slot == 0 || slot == 9 ? top : slot == 1 ? legs : slot == 2 ? shoes : bare ? skin * tint : slot == 4 ? tie : slot == 5 ? shirt : slot == 6 ? leather : slot == 7 ? sole : sock;
	float edge = COLOR.g * 0.08;
	if (slot == 0 || slot == 1) c = mix(c, trim, pic.g);
	vec4 table = slot == 1 ? stuff_legs : stuff_top;
	vec4 w = slot == 1 ? texture(weave_legs, UV2 * table.x) : texture(weave_top, UV2 * table.x);
	if (!cloth) {
		w = vec4(0.5, 0.5, 1.0, 0.5);
		table = vec4(1.0, 0.6, 0.0, 0.0);
	}
	vec2 dents = (w.rg * 2.0 - 1.0) * table.w;
	NORMAL = normalize(NORMAL + TANGENT * dents.x + BINORMAL * dents.y);
	float rough = table.y;
	float broad = noise(UV2 * 3.1 + seed * 13.0) * 0.6 + noise(UV2 * 9.0 + seed * 5.0) * 0.4;
	if (bare) {
		float l = clamp(light_, 0.0, 1.5);
		c *= mix(vec3(l), pow(vec3(l), vec3(0.75, 1.05, 1.1)), 0.7);
		c *= vec3(1.0) + vec3(0.05, -0.06, -0.07) * (broad - 0.5) * 1.2;
		rough = mix(0.62, 0.44, smoothstep(0.05, 0.5, r.b));
	} else {
		c *= 1.0 + (w.a - 0.5) * 0.42;
		c *= mix(1.0, w.b, 0.45);
		c *= clamp(light_, 0.0, 1.25);
		if (slot == 0 || slot == 1 || slot == 5) {
			// Turned over and stitched at the hem.
			c *= 1.0 - 0.16 * (1.0 - smoothstep(0.0, 0.0022, abs(edge - 0.018))) * (0.6 + 0.4 * step(0.4, fract(UV2.x * 330.0 + UV2.y * 330.0)));
			c *= 1.0 + 0.04 * (1.0 - smoothstep(0.012, 0.018, edge));
		}
		if (!cloth) rough = mix(0.68, 0.36, smoothstep(0.05, 0.6, r.b));
		if (!FRONT_FACING) c *= 0.72;
	}
	c = clamp(c * (bare ? 0.90 : 0.95), vec3(0.0), vec3(0.80));
	flat_n = n0;
	strand = vec3(0.0, 1.0, 0.0);
	part = vec4(bare ? 1.0 : 0.0, 0.0, 0.0, bare ? 0.0 : 1.0);
	float fuzz = cloth ? table.z : 0.0;
	misc = vec4(COLOR.r, 0.0, fuzz, 0.0);
	wrap = bare ? clamp(FREE_PATH * 45.0, vec3(0.0), vec3(0.16)) : vec3(0.0);
	rough = clamp(rough + (broad - 0.5) * 0.08, 0.15, 1.0);
	float shade = mix(0.16, 1.0, COLOR.r) * mix(1.0, w.b, bare ? 0.0 : 0.6);
	vec3 lit = vec3(0.0);
	if (baked > 0.5) {
		mat3 home = homeward(MODEL_MATRIX, INV_VIEW_MATRIX);
		vec3 m = normalize(home * NORMAL), v = normalize(home * VIEW);
		lit = c * arriving(m) * shade;
		float rim = pow(1.0 - clamp(dot(m, v), 0.0, 1.0), 4.0);
		lit += arriving(reflect(-v, m)) * shade * (0.03 * (1.0 - rough) + rim * mix(0.06, 0.02, rough) + fuzz * rim * 0.05);
	}
	lit += c * glowing(NORMAL, VIEW_MATRIX) * shade;
	EMISSION = lit;
	ALBEDO = c * (1.0 - baked);
	ROUGHNESS = rough;
	SPECULAR = (bare ? 0.418 : 0.38) * (1.0 - baked);
	AO = shade;
	AO_LIGHT_AFFECT = 0.30;
}
