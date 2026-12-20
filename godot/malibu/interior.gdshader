shader_type spatial;
render_mode cull_disabled;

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
varying vec3 car_pos;
varying vec3 car_normal;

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

void fragment() {
	ALBEDO = tint * texture(base_map, UV).rgb * (painted ? COLOR.rgb : vec3(1.));
	METALLIC = metal;
	ROUGHNESS = rough * texture(rough_map, UV).g;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	NORMAL_MAP_DEPTH = relief;
	vec3 p = car_pos;
	vec3 n = normalize(car_normal) * (FRONT_FACING ? 1. : -1.);
	float upper = smoothstep(.52, 1.14, p.y);
	float sky = .64 + .34 * max(0., n.y) + .16 * smoothstep(.15, .81, abs(p.x));
	float well = 1. - .28 * exp(-abs(p.y - .94) * 26.) * smoothstep(.34, .60, -p.z);
	// Keep Godot's native BRDF, maps and exterior shadow test. Approximate
	// window occlusion using the fraction of incident light facing the sun.
	float face = max(0., dot(n, sun.xyz));
	float shade = 0.;
	if (sun.w > 0.) shade = sun.w * face * (1. - transmission(p, sun.xyz));
	float fill = sky * mix(.27, .97, upper) * well;
	AO = mix(1., min(1., fill) * (1. - .51 * shade), .9);
	AO_LIGHT_AFFECT = mix(.21, .84, day);

	float rim = exp(-abs(p.z + .638) * 12. - abs(p.y - 1.029) * 30.)
		+ exp(-abs(abs(p.x) - .803) * 15. - abs(p.y - .978) * 28.);
	float side = smoothstep(.6, .8, abs(p.x));
	vec3 spill = vec3(1., .083, .019) * rim * mix(3.4, .08, day) * mix(1., .22, side);
	vec3 screen = vec3(.033, 1.076, -.54) - p;
	float r2 = dot(screen, screen);
	float bounce = max(0., dot(n, screen) * inversesqrt(r2 + .0001)) * smoothstep(0., .15, -screen.z);
	spill += vec3(.013, .019, .024) * mix(.29, 1., day) * bounce / (.041 + r2);
	float dusk = 1. - smoothstep(.072, .46, sun.y);
	vec3 earth = mix(vec3(.13, .088, .063), vec3(.21, .082, .032), dusk);
	spill += earth * day * upper * max(0., .58 - .72 * n.y) * (1. + .34 * face);
	float head = smoothstep(1.10, 1.58, p.y);
	// Soft scanned upholstery scatters more light than the rigid console.
	// Limit the extra sky term on pale leather and polished trim.
	float fabric = (textured ? 1. : mix(.08, .34, day)) * (1. - smoothstep(.04, .22, tint.g));
	vec3 roof = mix(vec3(.78, .99, 1.67), vec3(1.69, 1.82, 2.27), day);
	spill += roof * head * mix(.04, 1., fabric) * (.48 + .52 * max(0., -n.y));
	spill += vec3(.092, .146, .297) * (1. - day) * upper * (1. - head) * fabric * (1. - side);
	EMISSION = ALBEDO * (1. - metal) * spill;
}
