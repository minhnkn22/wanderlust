shader_type canvas_item;
render_mode unshaded;

// src/parkingCamera.js in top-left canvas UVs. Mirror the image once,
// then intersect each displayed ray with the flat ground in car metres.
uniform vec4 optics;
uniform float curvature;

void fragment() {
	vec3 image = texture(TEXTURE, vec2(1.0 - UV.x, UV.y)).rgb;
	vec2 ray = (UV * 2.0 - 1.0) * optics.x * vec2(1.5, -1.0);
	float down = optics.y - ray.y * optics.z;
	vec2 p = vec2(ray.x, optics.z + ray.y * optics.y) * optics.w / max(0.001, down);
	float d = p.y + 0.8;
	float x = p.x + curvature * d * d / (1.0 + sqrt(max(0.01, 1.0 - curvature * curvature * d * d)));
	float rail = abs(abs(x) - 0.99);
	float rung = min(abs(p.y - 1.0), min(abs(p.y - 2.0), abs(p.y - 3.0)));
	float path = min(rail, max(rung, abs(abs(x) - 0.85) - 0.14));
	float line = 1.0 - smoothstep(0.026, 0.046 + max(0.0, p.y) * 0.004, path);
	float mask = smoothstep(0.48, 0.61, p.y) * (1.0 - smoothstep(3.7, 4.0, p.y));
	vec3 dye = p.y < 1.12 ? vec3(1.0, 0.08, 0.04) : vec3(1.0, 0.94, 0.79);
	// Preserve contrast on the sunlit concrete apron at cockpit scale.
	float edge = 1.0 - smoothstep(0.046, 0.062 + max(0.0, p.y) * 0.008, path);
	image *= 1.0 - 0.65 * mask * edge * (1.0 - line);
	COLOR = vec4(mix(image, dye, line * mask * 0.92), 1.0);
}
