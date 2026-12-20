shader_type spatial;
render_mode unshaded, cull_disabled;

uniform sampler2D rear_view : source_color, filter_linear, repeat_disable;
uniform float curvature;

void fragment() {
	// src/mirrors.js mirrors U in the baked plane. Only V changes for Godot.
	vec2 axis = vec2(UV.x, 1.0 - UV.y) - 0.5;
	vec2 edge = abs(axis) * vec2(1.68, 1.0) - vec2(0.731, 0.391);
	float radius = length(max(edge, vec2(0.0)));
	if (radius > 0.11) discard;
	float border = smoothstep(0.06, 0.088, radius);
	float curve = dot(axis, axis);
	vec2 glass_uv = 0.5 + axis * (1.0 - curvature * curve);
	vec3 color = texture(rear_view, glass_uv).rgb;
	// SubViewport output is already tone mapped. Preserve the dark end.
	float bright = dot(color, vec3(0.2126, 0.7152, 0.0722));
	vec3 tint = vec3(0.93, 0.98, 1.0) * (1.0 - 0.24 * curve) / (1.0 + 0.07 * bright);
	color *= mix(vec3(1.0), tint, smoothstep(0.05, 0.45, bright));
	ALBEDO = mix(color, vec3(0.014, 0.019, 0.024), border);
}
