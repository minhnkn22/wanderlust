extends SceneTree
const Lights = preload("res://vehicle_lights.gd")

func _initialize():
	run.call_deferred()

func run():
	var car := Node3D.new()
	root.add_child(car)
	var rig := Lights.new()
	car.add_child(rig)
	var image := Lights.pattern()
	assert(image.get_pixel(128, 150).r > 3 * image.get_pixel(128, 100).r)
	assert(image.get_pixel(180, 120).r > image.get_pixel(76, 120).r)
	for yaw in [1.372, -1.82]:
		car.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(505, 2, -31))
		var beam := rig.beam
		rig.update(true, true, 1.0, 0.0)
		assert(not beam.visible and rig.bounce.visible and rig.bounce.light_cull_mask == 2)
		rig.update(true, true, 0.0, 0.0)
		assert(beam.visible and rig.bounce.visible)
		var target := car.to_global(Vector3(0, 0.21, -26))
		assert(beam.global_position.direction_to(target).is_equal_approx(-beam.global_basis.z))
		var night := beam.light_energy
		var interior := rig.bounce.light_energy
		rig.update(true, false, 0.0, 1.0)
		assert(beam.light_energy > night and rig.bounce.light_cull_mask == 1)
		rig.update(true, true, 1.0, 1.0)
		assert(beam.visible and rig.bounce.light_energy < interior and beam.light_energy < night)
		rig.update(false, false, 0.0, 1.0)
		assert(not beam.visible and not rig.bounce.visible)
	print("Automatic beam aim, cutoff, rain, cabin and on-foot checks passed")
	quit()
