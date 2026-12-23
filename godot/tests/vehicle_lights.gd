extends SceneTree
# The car's lamps as the game's own sheet places them. Atum World's tests hold the rest.
const Lights := preload("res://addons/anka_world/vehicles/lights.gd")


# The finishes of a car that nobody draws.
class Body:
	var shown := {}
	func light(finish: String, power: float, _colour := Color.WHITE): shown[finish] = power


func _initialize():
	run.call_deferred()


func run():
	var car := Node3D.new()
	root.add_child(car)
	var rig := Lights.new()
	car.add_child(rig)
	rig.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/body.json")).lights)
	var body := Body.new()
	var image := Lights.pattern()
	assert(image.get_pixel(128, 150).r > 3 * image.get_pixel(128, 100).r)
	assert(image.get_pixel(180, 120).r > image.get_pixel(76, 120).r)
	var show := func(awake: bool, inside: bool, daylight: float, rain: float, turn := 0):
		rig.sync(body, 0.01, awake, false, turn, daylight, rain, 0, inside)
	for yaw in [1.372, -1.82]:
		car.transform = Transform3D(Basis(Vector3.UP, yaw), Vector3(505, 2, -31))
		var beam := rig.beam
		show.call(true, true, 1.0, 0.0)
		# The cabin lights itself. What it sheds outside starts at dusk.
		assert(not beam.visible and not rig.bounce.visible and body.shown.beam == 0.0 and body.shown.drl > 0.0)
		show.call(true, true, 0.0, 0.0)
		assert(beam.visible and not rig.bounce.visible and body.shown.beam > 0.0)
		var target := car.to_global(Vector3(0, 0.21, -26))
		assert(beam.global_position.direction_to(target).is_equal_approx(-beam.global_basis.z))
		var night := beam.light_energy
		show.call(true, false, 0.0, 1.0)
		assert(beam.light_energy > night and rig.bounce.visible)
		show.call(true, true, 1.0, 1.0)
		assert(beam.visible and not rig.bounce.visible and beam.light_energy < night)
		# Both indicators warn from an empty car too.
		show.call(false, false, 0.0, 1.0, 2)
		assert(not beam.visible and not rig.bounce.visible and rig.ticking and body.shown["turn-fl"] > 0.0 and body.shown["turn-rr"] > 0.0)
		show.call(false, false, 0.0, 1.0)
		assert(not rig.ticking and body.shown.tail == 0.0)
	print("Automatic beam aim, cutoff, rain, cabin, indicator and on-foot checks passed")
	quit()
