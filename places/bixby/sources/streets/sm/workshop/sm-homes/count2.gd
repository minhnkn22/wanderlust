extends SceneTree
# count.gd: draws at 620 m by part of the street: what goes when a part is hidden
const Town := preload("res://addons/anka_world/streets/town.gd")
const Rig := preload("res://addons/anka_world/lighting/light_rig.gd")
const Clock := preload("res://addons/anka_world/lighting/clock.gd")
func _initialize() -> void: run.call_deferred()
func draws() -> int:
	for i in 4: await process_frame
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
func run() -> void:
	var numbers: Array = JSON.parse_string(FileAccess.get_file_as_string(OS.get_cmdline_user_args()[0]))["at"]
	var rig := Rig.new(); root.add_child(rig); rig.setup({"atmosphere": {"aerosol_depth": .06}}); rig.sun.shadow_enabled = true
	var world := WorldEnvironment.new(); world.environment = rig.environment; root.add_child(world)
	rig.sun_direction = Clock.new(34.02, 20.0, 9.5).sun(); rig.haze = 0.0; rig.update_light(); rig.update_sky()
	var town := Town.new(); root.add_child(town); town.open("res://data/story/sm")
	var streets: Node3D = load("res://story/places/sm_streets.tscn").instantiate(); root.add_child(streets); streets.dress(town); streets.lit_by(rig)
	var camera := Camera3D.new(); camera.near = .1; camera.far = 3000.0; camera.fov = 58.0; root.add_child(camera); camera.make_current()
	var k := int(OS.get_cmdline_user_args()[1]); var a := Vector2(numbers[2*k], numbers[2*k+1]); var b := Vector2(numbers[2*k+8], numbers[2*k+9])
	var at := Vector3(a.x, town.footing.base(a.x, a.y) + 1.25, a.y)
	camera.look_at_from_position(at, Vector3(b.x, town.footing.base(b.x, b.y) + 1.15, b.y))
	for part in streets.parts:
		if part.brings == ["sm_homes"] and part.word != "" : part.way = PackedVector2Array([Vector2(1e6, 1e6)])
	town.fill(at); streets.arrive()
	for i in 60:
		town.follow(at); streets._tend(at); await process_frame
	var whole := await draws()
	print("COUNT all ", whole, " triangles ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	for part in streets.parts:
		if part.houses:
			part.houses.visible = false; print("COUNT houses", part.word, " ", whole - await draws()); part.houses.visible = true
	quit(); return
	for from in [town, streets]:
		for one in from.get_children():
			if not one is Node3D or not one.visible: continue
			one.visible = false
			var less: int = whole - await draws()
			if less: print("COUNT ", from.name if from != town else "town", " ", one.name, " ", one.get_script().resource_path.get_file() if one.get_script() else one.get_class(), " ", less, " children ", one.get_child_count())
			one.visible = true
	await draws(); print("COUNT again ", await draws())
	quit()
