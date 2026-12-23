extends SceneTree
# With every window up, no straight line leaves the car from where a head can
# be. A hole here shows as a sliver of road beside a pillar or under the dash.
const CarRig := preload("car_rig.gd")
const EYES := [Vector3(-0.38, 1.24, 0.02), Vector3(-0.62, 1.22, -0.12), Vector3(0.38, 1.24, 0.02), Vector3(0, 1.2, 0.7)]
const RAYS := 9000
# A sixth of a degree: 2 mm at an arm's length.
const SPREAD := 0.003


func _initialize():
	run.call_deferred()


func run():
	var holder := Node3D.new()
	root.add_child(holder)
	var car = CarRig.build(root, holder)
	var faces := PackedVector3Array()
	for part in car.bodywork.parts:
		faces.append_array(CarRig.faces(car, part))
	var shell := TriangleMesh.new()
	assert(shell.create_from_faces(faces))
	var failed := false
	for eye in EYES:
		var out := []
		for i in RAYS:
			# Evenly spread directions.
			var y := 1.0 - 2.0 * (i + 0.5) / RAYS
			var turn := i * 2.399963
			var way := Vector3(cos(turn) * sqrt(1 - y * y), y, sin(turn) * sqrt(1 - y * y))
			if not shell.intersect_ray(eye, way).is_empty(): continue
			# Parts that only touch leave hairlines. A hole stays open around it.
			var side := way.cross(Vector3.UP if absf(way.y) < 0.9 else Vector3.RIGHT).normalized()
			var open := 0
			for k in 6:
				var near := (way + side.rotated(way, TAU * k / 6) * SPREAD).normalized()
				open += int(shell.intersect_ray(eye, near).is_empty())
			if open >= 4: out.append(way)
		print("From ", eye, " open ", out.size(), " of ", RAYS)
		for way in out.slice(0, 12): print("   toward ", way.snapped(Vector3.ONE * 0.01))
		failed = failed or not out.is_empty()
	if not failed: print("Sealed passed")
	quit(int(failed))
