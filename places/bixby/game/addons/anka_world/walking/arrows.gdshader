shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
// Arrowheads on the ground that light up one after the other towards the goal: arrows.gd.
uniform vec4 colour : source_color = vec4(1.0, 0.96, 0.86, 1.0);
uniform vec4 rim : source_color = vec4(0.05, 0.09, 0.12, 0.55);
uniform float shown = 1.0;
varying vec2 told; // metres from the beginning of the way, and how near
varying float edge;

void vertex() {
	told = INSTANCE_CUSTOM.xy;
	edge = UV.x;
}

void fragment() {
	float wave = fract(told.x * 0.09 - TIME * 0.55);
	float light = 0.62 + 0.38 * smoothstep(0.55, 1.0, wave);
	float inside = smoothstep(0.30, 0.42, edge);
	ALBEDO = mix(rim.rgb, colour.rgb * light, inside);
	ALPHA = mix(rim.a, colour.a, inside) * smoothstep(0.0, 0.25, told.y) * shown;
}
