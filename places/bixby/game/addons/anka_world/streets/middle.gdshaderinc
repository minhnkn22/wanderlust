// Where a point of the ground lies on the through road, for every corner of a mesh that knows nothing of it: middle.gd makes the two pictures out of the lanes.
// anka_middle(corner) is metres along, metres to the right of the middle and the width of a lane. Corners may be some metres apart: the card draws straight lines between them.
uniform highp sampler2D anka_middle_line : filter_nearest, repeat_disable;     // x, z, metres along, width of a lane
uniform highp sampler2D anka_middle_cells : filter_nearest, repeat_disable;    // first piece and number of pieces, twice
// Corner of the cells, one over their size, and cells from left to right. 0 for a town without a through road.
uniform vec4 anka_middle_frame = vec4(0.0);

vec3 anka_middle(vec3 corner) {
	vec3 best = vec3(0.0, 30.0, 3.6);
	if (anka_middle_frame.w < 0.5) return best;
	ivec2 cell = ivec2(floor((corner.xz - anka_middle_frame.xy) * anka_middle_frame.z));
	ivec2 size = textureSize(anka_middle_cells, 0);
	if (cell.x < 0 || cell.y < 0 || cell.x >= size.x || cell.y >= size.y) return best;
	vec4 runs = texelFetch(anka_middle_cells, cell, 0);
	int wide = textureSize(anka_middle_line, 0).x;
	float near = 900.0;
	for (int k = 0; k < 2; ++k) {
		int first = int(runs[k * 2] + 0.5);
		int many = min(int(runs[k * 2 + 1] + 0.5), 32);
		if (many == 0) continue;
		vec4 a = texelFetch(anka_middle_line, ivec2(first % wide, first / wide), 0);
		for (int i = 1; i <= many; ++i) {
			int next = first + i;
			vec4 b = texelFetch(anka_middle_line, ivec2(next % wide, next / wide), 0);
			vec2 way = b.xy - a.xy;
			vec2 from = corner.xz - a.xy;
			float on = clamp(dot(from, way) / max(dot(way, way), 1e-6), 0.0, 1.0);
			vec2 off = from - way * on;
			float d = dot(off, off);
			if (d < near) {
				near = d;
				best = vec3(mix(a.z, b.z, on), sqrt(d) * (way.x * off.y - way.y * off.x < 0.0 ? -1.0 : 1.0), a.w);
			}
			a = b;
		}
	}
	return best;
}
