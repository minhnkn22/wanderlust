extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var actual := inspect_car(false)
	if actual.tagged:
		var legacy := inspect_car(true)
		assert(actual.groups == legacy.groups, "Legacy and current material assignments differ")
		print("Identical finish roles on all eight groups")
	quit()

func inspect_car(strip_roles: bool) -> Dictionary:
	var scenery=preload("res://scenery.gd").new()
	root.add_child(scenery)
	scenery.world=JSON.parse_string(FileAccess.get_file_as_string("res://data/world.json"))
	var cabin=JSON.parse_string(FileAccess.get_file_as_string("res://data/cabin.json"))
	scenery.world.rig.merge(cabin.rig)
	scenery.world.specs.merge(cabin.specs)
	var tagged := false
	for spec in scenery.world.specs.values():
		spec.map=null
		if spec.has("coachwork"):
			tagged = true
			if strip_roles: spec.erase("coachwork")
	var car=scenery.model("vehicle")
	var inside=scenery.model("cockpit")
	root.add_child(car)
	root.add_child(inside)
	scenery.setup_window(car,inside)
	var coating=preload("res://coachwork.gd").new()
	scenery.facade.shader=load("res://facade.gdshader")
	var cabin_mat=scenery.driver_window.material_override
	coating.setup(car,scenery)
	assert(scenery.driver_window.material_override==cabin_mat)
	var counts:={}
	var groups:={}
	for node in car.find_children("*","MeshInstance3D",true,false):
		var role=coating.finishes.find_key(node.material_override)
		if role:
			counts[role]=counts.get(role,0)+1
			groups[str(car.get_path_to(node))]=role
	print("Tagged " if tagged and not strip_roles else "Legacy ",counts)
	assert(counts.moving==1 and counts.sideGlass==2 and counts.windscreen==1 and counts.lacquer==4)
	assert(scenery.panes[0].material_override==coating.finishes.moving)
	for weather in [[1.,0.],[.55,.25],[0.,1.]]:
		coating.weather(weather[0],weather[1])
		for mat in coating.finishes.values():
			assert(mat.get_shader_parameter("daylight")==weather[0])
			assert(mat.get_shader_parameter("drizzle")==weather[1])
	print("Weather, cabin isolation and moving glass passed")
	car.free()
	inside.free()
	scenery.free()
	return {"tagged": tagged and not strip_roles, "groups": groups}
