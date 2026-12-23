shader_type spatial;
render_mode cull_disabled;
#include "res://addons/anka_world/interior/windows.gdshaderinc"

// Opaque, static trim is baked in car metres (+X right, +Y up, -Z forward).
uniform vec3 tint : source_color;
uniform sampler2D base_map : source_color, hint_default_white, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D rough_map : hint_default_white, filter_linear_mipmap_anisotropic;
uniform bool painted;
uniform bool textured;
uniform float relief;
uniform float rough;
uniform float metal;
uniform vec4 sun; // local direction and relative direct energy
uniform float day;
uniform float aperture;
// Light of the open sky on a level white surface, and of the sun.
uniform vec3 skylight = vec3(1.);
uniform vec3 sunlight = vec3(0.);
// Pebble grain of moulded and coated trim, in repeats per metre.
uniform sampler2D grain : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float grain_scale = 9.;
uniform float grain_depth = 0.;
varying vec3 car_pos;
varying vec3 car_normal;
varying float sun_pass;

void vertex() {
	car_pos = VERTEX;
	car_normal = NORMAL;
}

// src/cabinLight.js. The exported visors are fixed at their stowed angle.
float pane(float x, float lo, float hi) {
	return smoothstep(lo - .018, lo + .014, x) * (1. - smoothstep(hi - .014, hi + .018, x));
}

float transmission(vec3 p, vec3 d) {
	vec3 sky = p + d * ((1.69 - p.y) / max(.001, d.y));
	float light = .087 * pane(sky.x, -.757, .757) * pane(sky.z, -.38, 1.33);
	vec3 w = p + d * ((.88 - sign(d.x) * p.x) / max(.001, abs(d.x)));
	float glass = step(sign(d.x) * p.x, .88) * pane(w.y, 1.023, 1.639) * pane(w.z, -1.29 + 1.26 * (w.y - 1.), 1.29);
	glass *= 1. - pane(w.z, .358, .518);
	float gap = step(d.x, 0.) * step(w.z, .36) * smoothstep(1.67, 1.7, w.y + aperture * .79);
	light = max(light, glass * mix(.69, 1., gap));
	float t = (p.z + 1.32 - 1.27 * (p.y - 1.02)) / max(.001, 1.27 * d.y - d.z);
	vec3 wind = p + t * d;
	float width = .83 - .12 * (wind.y - 1.06);
	float clear = step(0., t) * pane(wind.x, -width, width) * pane(wind.y, 1.05, 1.61);
	light = max(light, .87 * clear * (1. - .62 * smoothstep(1.499, 1.618, wind.y)));
	vec3 rear = p + d * ((1.74 - p.z) / max(.001, d.z));
	light = max(light, .29 * pane(rear.x, -.72, .72) * pane(rear.y, 1.12, 1.46));

	vec3 n = vec3(0., cos(-.072), sin(-.072));
	vec3 pivot = vec3(0., 1.607, -.521);
	float slope = dot(n, d);
	float hit = dot(pivot - p, n) * sign(slope) / max(.001, abs(slope));
	vec3 v = p + hit * d - pivot;
	light *= 1. - step(.001, hit) * pane(abs(v.x) - .436, -.222, .222)
		* pane(dot(v.yz, vec2(-n.z, n.y)), 0., .208);
	return mix(light, 1., smoothstep(.87, .97, abs(p.x)));
}

// Grain laid on from the three sides. x and y tilt the normal in car space,
// w is how much of the relief is too fine to see and turns to roughness.
vec4 pebble(vec3 p, vec3 n) {
	vec3 w = abs(n);
	w = w * w * w;
	w /= w.x + w.y + w.z;
	vec3 a = texture(grain, p.zy * grain_scale).xyz * 2. - 1.;
	vec3 b = texture(grain, p.xz * grain_scale).xyz * 2. - 1.;
	vec3 c = texture(grain, p.xy * grain_scale).xyz * 2. - 1.;
	vec3 tilt = vec3(0., a.y, a.x) * w.x + vec3(b.x, 0., b.y) * w.y + vec3(c.x, c.y, 0.) * w.z;
	return vec4(tilt, 1. - (length(a) * w.x + length(b) * w.y + length(c) * w.z));
}

void fragment() {
	ALBEDO = tint * texture(base_map, UV).rgb * (painted ? COLOR.rgb : vec3(1.));
	METALLIC = metal;
	vec3 p = car_pos;
	vec3 n = normalize(car_normal) * (FRONT_FACING ? 1. : -1.);
	vec4 skin = pebble(p, n) * grain_depth;
	// Hands and dust leave no panel evenly dull.
	float handled = texture(grain, p.xz * .61 + p.y * .37, 5.).x - .5;
	ROUGHNESS = clamp(rough * texture(rough_map, UV).g + handled * .5 * (1. - metal) + skin.w * 1.6, .06, 1.);
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = relief;
	if (grain_depth > 0. && relief <= 0.)
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * MODEL_MATRIX * vec4(skin.xyz, 0.)).xyz * (FRONT_FACING ? 1. : -1.));

	float upper = smoothstep(.52, 1.14, p.y);
	float well = 1. - .28 * exp(-abs(p.y - .94) * 26.) * smoothstep(.34, .60, -p.z);
	// The exterior is not drawn from inside, so its shadow is worked out.
	sun_pass = sun.w > 0. ? transmission(p, sun.xyz) : 1.;
	// The sky as the windows show it, then what the cabin passes on: seats
	// and floor send back a little of everything that comes in.
	vec3 from;
	float open = anka_window_light(p, n, from);
	// Trim outside the glass, such as the mirrors, stands in the open.
	float outside = smoothstep(.87, .97, abs(p.x));
	open = mix(open, .5 + .5 * n.y, outside);
	vec3 passed = (skylight * .13 + sunlight * .045) * (.55 + .45 * upper);
	IRRADIANCE = vec4(skylight * open + passed, 1.);
	vec3 mirror = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.)).xyz * mat3(MODEL_MATRIX);
	float clear = mix(transmission(p, normalize(mirror)), open, clamp(ROUGHNESS * 1.15, 0., 1.));
	RADIANCE = vec4(passed * .5, 1. - mix(clear, 1., outside));
	AO = well;
	AO_LIGHT_AFFECT = 0.;

	float rim = exp(-abs(p.z + .638) * 12. - abs(p.y - 1.029) * 30.)
		+ exp(-abs(abs(p.x) - .803) * 15. - abs(p.y - .978) * 28.);
	float side = smoothstep(.6, .8, abs(p.x));
	vec3 spill = vec3(1., .083, .019) * rim * mix(3.4, .08, day) * mix(1., .22, side);
	vec3 screen = vec3(.033, 1.076, -.54) - p;
	float r2 = dot(screen, screen);
	float bounce = max(0., dot(n, screen) * inversesqrt(r2 + .0001)) * smoothstep(0., .15, -screen.z);
	spill += vec3(.013, .019, .024) * mix(.29, 1., day) * bounce / (.041 + r2);
	float head = smoothstep(1.10, 1.58, p.y);
	spill += vec3(.092, .146, .297) * (1. - day) * upper * (1. - head) * (1. - side) * .3;
	EMISSION = ALBEDO * (1. - metal) * spill;
}

void light() {
	float cosine = clamp(dot(NORMAL, LIGHT), 0., 1.);
	if (cosine > 0.) {
		vec3 energy = LIGHT_COLOR * ATTENUATION * cosine * (LIGHT_IS_DIRECTIONAL ? sun_pass : 1.);
		DIFFUSE_LIGHT += energy / PI;
		vec3 h = normalize(VIEW + LIGHT);
		float nh = clamp(dot(NORMAL, h), 0., 1.);
		float nv = clamp(dot(NORMAL, VIEW), .02, 1.);
		float a = ROUGHNESS * ROUGHNESS;
		float d = (nh * nh) * (a * a - 1.) + 1.;
		float shape = a * a / (PI * d * d);
		float k = .5 / mix(2. * cosine * nv, cosine + nv, a);
		float fresnel = .04 + .96 * pow(1. - clamp(dot(LIGHT, h), 0., 1.), 5.);
		SPECULAR_LIGHT += energy * shape * k * mix(vec3(fresnel), ALBEDO, METALLIC) * SPECULAR_AMOUNT;
	}
}
