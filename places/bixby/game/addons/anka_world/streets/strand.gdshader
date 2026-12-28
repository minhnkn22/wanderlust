shader_type spatial;
render_mode blend_mix, cull_disabled, skip_vertex_transform;
// Ropes, bars and wires far away: two triangles a strand, turned to the eye and shaded as a round bar. A strand thinner than a dot of
// the screen is drawn a dot and a half wide and as much fainter, so a hanger at a kilometre is a steady faint line and not a row of
// sparks. tools/streets/suspension.py lays them out: NORMAL is the way the strand runs, UV.x the side (-1 or 1), UV2.x half its
// thickness in metres, COLOR its paint. UV2.y is 1 for a lamp: a dot that is kept a dot in both directions and shines by `lamps`.
// How many dots of the screen the thinnest strand is wide.
uniform float least = 1.5;
uniform float roughness = 0.6;
// Light of its own, for a lit bridge at night: added to what the lamps of the scene give.
uniform vec3 glow : source_color = vec3(0.0);
// How brightly the lamps among the strands burn: 0 by day.
uniform float lamps = 0.0;
varying float lit;
varying float share;
varying float across;
varying vec3 flank;
varying vec3 front;

void vertex() {
	vec3 run = normalize((MODELVIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	vec3 middle = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 eye = normalize(-middle);
	vec3 out_of = cross(run, eye);
	float size = length(out_of);
	// Seen along itself a strand has no side: any will do.
	flank = size > 0.001 ? out_of / size : normalize(cross(run, vec3(0.0, 1.0, 0.0)) + vec3(0.0001));
	front = normalize(cross(flank, run));
	float dot_here = 2.0 * max(-middle.z, 0.05) / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float half_wide = max(UV2.x, 0.5 * least * dot_here);
	share = UV2.x / half_wide;
	across = UV.x;
	lit = UV2.y;
	// A lamp is as short as it is thin: it grows along itself as well, and is fainter by both.
	middle += run * (UV.y * 2.0 - 1.0) * (half_wide - UV2.x) * lit;
	share *= mix(1.0, share, lit);
	VERTEX = middle + flank * UV.x * half_wide;
	NORMAL = front;
}

void fragment() {
	// A broad strand is round. One that is all coverage looks at the eye: its sides are not there to be seen.
	float bend = clamp(across, -1.0, 1.0) * 0.92 * step(0.999, share);
	NORMAL = normalize(front * sqrt(1.0 - bend * bend) + flank * bend);
	// The paint is written as it looks, the light reckons with what it reflects.
	vec3 paint = pow(COLOR.rgb, vec3(2.2));
	ALBEDO = paint * (1.0 - lit);
	ROUGHNESS = roughness;
	// A lamp that is smaller than a dot gives the dot its light: as much of it as its share, and all of the dot once that is more than it can show.
	float light = lamps * share;
	EMISSION = glow * paint * (1.0 - lit) + paint * max(light, 1.0) * lit * step(0.001, lamps);
	ALPHA = mix(share, clamp(max(light, share), 0.0, 1.0), lit);
}
