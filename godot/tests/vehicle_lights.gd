extends SceneTree
const Lights = preload("res://vehicle_lights.gd")

func _initialize():
	run.call_deferred()

func run():
	var car := Node3D.new()
	root.add_child(car)
	var rig := Lights.new()
	car.add_child(rig)
	var driver := rig.driver_bounce
	assert(not driver.shadow_enabled and driver.light_cull_mask == Lights.DRIVER_MASK)
	assert((driver.light_cull_mask & 3) == 0)
	var image := Lights.pattern()
	assert(image.get_pixel(128, 150).r > 3 * image.get_pixel(128, 100).r)
	assert(image.get_pixel(180, 120).r > image.get_pixel(76, 120).r)
	for yaw in [1.372, -1.82]:
		car.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(505, 2, -31))
		var beam := rig.beam
		rig.update(true, true, 1.0, 0.0)
		assert(not beam.visible and rig.bounce.visible and rig.bounce.light_cull_mask == 2)
		assert(not driver.visible)
		rig.update(true, true, 0.5, 0.0)
		assert(driver.visible)
		var dusk := driver.light_energy
		rig.update(true, true, 0.0, 0.0)
		assert(driver.visible and is_equal_approx(driver.light_energy, 2.0 * dusk))
		assert(beam.visible and rig.bounce.visible)
		var target := car.to_global(Vector3(0, 0.21, -26))
		assert(beam.global_position.direction_to(target).is_equal_approx(-beam.global_basis.z))
		var night := beam.light_energy
		var interior := rig.bounce.light_energy
		rig.update(true, false, 0.0, 1.0)
		assert(not driver.visible)
		assert(beam.light_energy > night and rig.bounce.light_cull_mask == 1)
		rig.update(true, true, 1.0, 1.0)
		assert(not driver.visible)
		assert(beam.visible and rig.bounce.light_energy < interior and beam.light_energy < night)
		rig.update(false, false, 0.0, 1.0)
		assert(not beam.visible and not rig.bounce.visible and not driver.visible)
	print("Automatic beam aim, cutoff, rain, cabin and on-foot checks passed")
	quit()
