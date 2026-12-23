# Copy to the generated project as check_people.gd and run with --headless --script check_people.gd.
extends SceneTree

var car := Node3D.new()
var camera := Camera3D.new()
var feet := Vector3.ZERO
var facing := 0.0
var walking := false
var seated := false
var driving := false
var first_person := false
var driver_view := false
var sips := 0
var sip_time := 0.0
var steer := 0.0
var message := ""
var people := preload("res://people.gd").new()

func interaction() -> String:
	return ""

func notify(value: String):
	message = value

func press(key: Key):
	var event := InputEventKey.new()
	event.pressed = true
	event.keycode = key
	people._unhandled_key_input(event)

func _initialize():
	call_deferred("go")

func bone(part: String) -> Vector3:
	var rig := people.player.root.find_child("Skeleton3D", true, false) as Skeleton3D
	var i := rig.find_bone("Bip01_" + part)
	assert(i >= 0)
	return rig.to_global(rig.get_bone_global_pose(i).origin)

# Measure the visible skin, since a level ankle can still put the toe below
# the deck. Use CPU skinning so this also runs with the headless driver.
func lowest_vertex() -> float:
	var rig := people.player.root.find_child("Skeleton3D", true, false) as Skeleton3D
	var bottom := INF
	for mesh in rig.find_children("*", "MeshInstance3D", true, false):
		var skin: Skin = mesh.skin
		var binds: Array[Transform3D] = []
		for i in skin.get_bind_count():
			var idx := skin.get_bind_bone(i)
			if idx < 0:
				idx = rig.find_bone(skin.get_bind_name(i))
			assert(idx >= 0)
			binds.append(rig.global_transform * rig.get_bone_global_pose(idx) * skin.get_bind_pose(i))
		var surface = mesh.mesh.surface_get_arrays(0)
		var points = surface[Mesh.ARRAY_VERTEX]
		var weights = surface[Mesh.ARRAY_WEIGHTS]
		var bones = surface[Mesh.ARRAY_BONES]
		for i in points.size():
			var p := Vector3.ZERO
			for j in 4:
				p += (binds[bones[i*4+j]] * points[i]) * weights[i*4+j]
			bottom = minf(bottom, p.y)
	return bottom - feet.y

func tick(count := 1):
	for i in count:
		people.update_people(self, 1.0/60)

func go():
	root.add_child(camera)
	root.add_child(car)
	root.add_child(people)
	car.transform = Transform3D(Basis(Vector3.UP, 1.04), Vector3(910, 0, -62))
	camera.position = car.position
	people.setup(self)
	assert(people.crew.size() == 12)
	press(KEY_F6)
	assert(people.avatar_key == "pm")
	press(KEY_F6)
	assert(people.avatar_key == "pf")
	# The cockpit fill must never reach a bystander, a head or a prop.
	var mask := preload("res://vehicle_lights.gd").DRIVER_MASK
	for actor in people.actors.values():
		var receivers := 0
		for part in actor.root.find_children("*", "MeshInstance3D", true, false):
			if not (part.layers & mask): continue
			assert(part.layers & 1 and part.skin != null)
			assert(part.get_active_material(0).resource_name.ends_with("_body"))
			receivers += 1
		assert(receivers == 1)
	for actor in people.crew:
		for part in actor.root.find_children("*", "MeshInstance3D", true, false):
			assert((part.layers & mask) == 0)
		assert(actor.root.is_visible_in_tree() == (actor.spec.frame == "shop"))
		if actor.spec.has("apron"):
			assert(actor.anim.current_animation == "Idle" or not actor.root.visible)
	for key in ["pf", "pm"]:
		people.select_avatar(key)
		assert(people.avatar_key == key)
		feet = Vector3(-1250, 0.019, 120)
		camera.position = feet + Vector3.UP
		facing = 0.5
		driving = false
		driver_view = false
		seated = false
		sips = 0
		tick(15)
		assert(people.player.anim.current_animation == "Idle")
		assert(not people.player.cup.visible)
		assert(bone("LEye").y > 1.5)
		var first = people.crew.front()
		var start: Vector3 = first.root.position
		walking = true
		for i in 30:
			feet += Vector3.FORWARD.rotated(Vector3.UP, facing) * 0.025
			tick()
		assert(people.player.anim.current_animation == "Walk")
		assert(absf(first.root.position.distance_to(start) - 0.605) < 0.01)
		sips = 3
		for i in 24:
			feet.z -= 0.064
			tick()
		assert(people.player.anim.current_animation == "RunCup")
		assert(people.player.cup.visible)
		walking = false
		for sit in [false, true]:
			seated = sit
			tick(25)
			if sit:
				assert(absf(bone("Pelvis").y - feet.y - 0.586) < 0.005)
				var sole := lowest_vertex()
				print(key, " seated sole ", sole)
				assert(absf(sole) < 0.005)
			assert(bone("R_Hand").distance_to(people.player.cup.global_position) < 0.15)
			sip_time = 1.45
			tick()
			var lip := bone("MUpperLip").lerp(bone("MBottomLip"),0.5)
			var gap := lip.distance_to(people.player.cup.to_global(Vector3(0,0.09,-0.026)))
			print(key, " seated=",sit," sip gap ",gap)
			assert(gap < 0.02)
			sip_time = 0
			tick(18)
		seated = false
		driving = true
		driver_view = true
		var sheet: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/body.json"))
		var spot: Array = sheet.cabin.rests.cup
		var hub: Array = sheet.parts.steer.pivot
		for angle in [-1.0, 0.0, 1.0]:
			steer = angle
			tick()
			assert(not people.player.head[0].visible)
			var eye := car.to_local(bone("LEye").lerp(bone("REye"),0.5))
			assert(eye.distance_to(Vector3(-0.394,1.34,0.092)) < 0.004)
			var cup := car.to_local(people.player.cup.global_position)
			assert(cup.distance_to(Vector3(spot[0],spot[1],spot[2])) < 0.002)
			for side in ["L", "R"]:
				var hand := car.to_local(bone(side + "_Hand"))
				assert(hand.distance_to(Vector3(hub[0],hub[1],hub[2])) < 0.29)
		driver_view = false
		sip_time = 1.45
		tick()
		assert(people.player.head[0].visible)
		assert(people.player.anim.current_animation == "DriveSip")
		sip_time = 0.0
		tick()
		assert(people.player.anim.current_animation == "Drive")
	driving = false
	feet = people.crew.front().root.global_position + Vector3.RIGHT
	camera.position = feet + Vector3.UP
	press(KEY_E)
	tick(10)
	assert(message.contains(people.crew.front().spec.tip))
	assert(people.crew.front().anim.current_animation == "Idle")
	print("Passed both drivers, eight walking locals, pier conversation, two café counters and two guests")
	quit()
