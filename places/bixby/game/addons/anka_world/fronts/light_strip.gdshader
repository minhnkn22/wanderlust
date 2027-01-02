shader_type spatial;
render_mode diffuse_lambert, shadows_disabled;
// Architectural exterior light strip or fin: bright across a skyline when thinner than a pixel,
// calm and tubular with segmented diffuser joints when viewed from nearby.
uniform vec3 tone : source_color = vec3(0.9, 0.9, 1.0);
uniform vec3 unlit : source_color = vec3(0.8);
// Far emission strength (0 when switched off).
uniform float strength = 0.0;
// Peak emission strength up close (scaled by strength / far_ref so dimming remains proportional).
uniform float near_cap = 1.9;
uniform float far_ref = 7.0;
// Length of one diffuser tube segment in metres.
uniform float segment_length = 2.4;
// Distance intervals (metres): detail fade (x = full detail, y = smooth far) and emission ramp (x = calm near, y = full far).
uniform vec2 detail_span = vec2(35.0, 150.0);
uniform vec2 strength_span = vec2(30.0, 260.0);
varying vec3 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float away = distance(at, CAMERA_POSITION_WORLD);
	float close = 1.0 - smoothstep(detail_span.x, detail_span.y, away);
	float middle = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float piece = at.y / max(segment_length, 0.1);
	float step_v = max(fwidth(piece), 1.0e-4);
	// 2 cm dark joint between tube segments, anti-aliased as it becomes sub-pixel.
	float gap = abs(fract(piece) - 0.5) - 0.5 + 0.004;
	float joint = clamp(gap / step_v + 0.5, 0.0, 1.0) * clamp(0.008 / step_v, 0.0, 1.0);
	float own = fract(sin(floor(piece) * 12.9898 + floor(at.x + at.z) * 4.1) * 43758.5453);
	float shape = mix(0.35, 1.0, middle * middle) * (1.0 - 0.8 * joint) * (0.93 + 0.1 * own);
	ALBEDO = unlit * (1.0 - 0.5 * joint * close);
	ROUGHNESS = 0.35;
	float near_s = min(strength, near_cap * strength / max(far_ref, 0.01));
	float calm = 1.0 - smoothstep(strength_span.x, strength_span.y, away);
	EMISSION = tone * mix(strength, near_s, calm) * mix(1.0, shape, close);
}
