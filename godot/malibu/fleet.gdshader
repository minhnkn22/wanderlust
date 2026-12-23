shader_type spatial;
render_mode cull_disabled;
// src/fleet.js uses the same IDs in one vertex-painted body per car.
// Per-instance inputs keep one car's turn or brake independent of its peers.
instance uniform vec3 lights = vec3(0.);
void fragment() {
	int part = int(UV.x + .5);
	ALBEDO = COLOR.rgb;
	ROUGHNESS = .68;
	METALLIC = .04;
	if (part == 1) {
		ALBEDO *= vec3(.03955,.08866,.16513);
		ROUGHNESS = .216;
		METALLIC = .29;
	} else if (part == 2) {
		ROUGHNESS = .086;
		METALLIC = .69;
	} else if (part == 3) {
		ROUGHNESS = .32;
		METALLIC = .63;
	} else if (part == 4) {
		EMISSION = vec3(1.,.96,.91)*(.57+5.3*lights.z);
	} else if (part == 5) {
		EMISSION = vec3(1.,.009,.004)*(.29+.68*lights.z+3.4*lights.y);
	} else if (part == 6) {
		ALBEDO *= .08;
		// Two flashes both sides.
		if (lights.x*UV.y > .01 || (lights.x > 1.5 && abs(UV.y) > .01)) EMISSION = vec3(5.8,1.63,.01);
	}
}
