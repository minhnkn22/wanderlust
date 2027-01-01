shader_type spatial;
// What stands on a floor whose light was baked without it: a soft darkness under its feet.
render_mode unshaded, fog_disabled, depth_draw_never, blend_mix;

void fragment() {
	vec2 p = UV*2.-1.;
	float far = length(p);
	// Two soles, and the body over them.
	float soles = max(1.-smoothstep(.10, .42, length((p-vec2(-.24, .0))*vec2(1.5, .9))), 1.-smoothstep(.10, .42, length((p-vec2(.24, .0))*vec2(1.5, .9))));
	ALBEDO = vec3(0.);
	ALPHA = clamp(.55*soles+.26*(1.-smoothstep(0., 1., far)), 0., .8);
}
