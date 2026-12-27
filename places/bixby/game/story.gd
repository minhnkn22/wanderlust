extends Node3D
## Slice 1 story start scene (logic only): plain block room shell, model street, walker, own save prefix.
## First proof: open the guest room in the Compatibility threadless web page and move.

const Rig := preload("res://addons/anka_world/lighting/light_rig.gd")
const Clock := preload("res://addons/anka_world/lighting/clock.gd")
const Walker := preload("res://addons/anka_world/walking/walker.gd")
const Town := preload("res://addons/anka_world/streets/town.gd")
const Keep := preload("res://addons/anka_world/interface/keep.gd")
const Panel_ := preload("res://addons/anka_world/display/panel.gd")
const Shell := preload("res://story/shell.gd")
const StoryHud := preload("res://story/hud.gd")

const WALK := 1.4
const RUN := 3.2
const TOWN_PATH := "res://data/story/town"
const DEFAULT_SHELL := "res://story/shells/sm_dewey.tscn"
const DEFAULT_ORIGIN := Vector3(10.0, 0.13, 64.0)

var saves := "user://story-preview-v1"
var rig := Rig.new()
var clock := Clock.new(34.01, -10.0, 8.1)
var town := Town.new()
var walker := Walker.new()
var camera := Camera3D.new()
var hud: StoryHud
var keep: Keep
var room_shell := Shell.new()
var yaw := PI * 0.5
var pitch := 0.0
var kept := {}


func _ready() -> void:
	add_child(rig)
	rig.setup({"atmosphere": {"aerosol_depth": 0.06}})
	rig.sun.shadow_enabled = false
	var world := WorldEnvironment.new()
	world.environment = rig.environment
	add_child(world)

	add_child(town)
	if not town.open(TOWN_PATH):
		push_error("Story model street failed to open: " + TOWN_PATH)
	_fill_town_threadless()

	room_shell.mount(self, "sm/dewey", DEFAULT_SHELL, DEFAULT_ORIGIN)
	room_shell.attach_to(town.footing)

	walker.setup(town.footing)
	var spawn: Vector3 = room_shell.anchors.get("spawn", DEFAULT_ORIGIN + Vector3(1.8, 0.0, 0.35))
	walker.place(spawn)

	camera.fov = 62.0
	camera.near = 0.05
	camera.far = 2000.0
	add_child(camera)

	rig.sun_direction = clock.sun()
	rig.update_light()
	rig.update_sky()

	Panel_.fit(get_window(), Vector2i(1280, 720))
	hud = StoryHud.new()
	add_child(hud)
	hud.setup(self)
	keep = Keep.new(saves)
	keep.every = 5.0 if OS.has_feature("web") else 12.0
	_restore(keep.read("auto", snapshot()))

	camera.position = walker.eye(yaw)
	camera.rotation = Vector3(pitch, yaw, 0.0)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.curtain = 'open'; window.storyState = { ready: true };")
	print("STORY READY at %s" % [walker.body])


func _fill_town_threadless() -> void:
	# Threadless web exports can stall inside WorkerThreadPool polling; load small model street sections synchronously.
	if not OS.has_feature("web") and DisplayServer.get_name() != "headless":
		town.fill(DEFAULT_ORIGIN)
		return
	var packed: bool = town.plan.get("packed", false)
	for row in town.plan.get("sections", []):
		var id: String = row.id
		if town.shown.has(id):
			continue
		var node := Town._read(TOWN_PATH.path_join(id + ".glb.bin"), packed)
		if node == null:
			push_error("Unreadable section " + id)
			continue
		for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
			for i in mesh.mesh.get_surface_count():
				mesh.set_surface_override_material(i, town.material(mesh.mesh.surface_get_material(i).resource_name))
		node.name = id
		town.shown[id] = node
		town.add_child(node)
		town.came.emit(id, node)


func state() -> String:
	return "foot"


func card_open() -> bool:
	return false


func credit_text() -> String:
	return town.credit() if not town.plan.is_empty() else "Model street (not the real place)"


func hud_dict() -> Dictionary:
	var near_door := _near_door()
	var extra := []
	if near_door:
		extra.append(["E", "Close door" if room_shell.door_open() else "Open door"])
	return {
		"status": "8:06 AM · 2392 Dewey St (Model room) · Pos %.1f, %.1f" % [walker.body.x, walker.body.z],
		"card": {},
		"extra_hints": extra,
		"credit": credit_text(),
	}


func _near_door() -> bool:
	if not room_shell.has_door():
		return false
	var door_at: Vector3 = room_shell.anchors.get("door", Vector3.INF)
	return door_at.is_finite() and walker.body.distance_to(Vector3(door_at.x, walker.body.y, door_at.z)) < 2.2


func act(id: String) -> void:
	match id:
		"use":
			if _near_door():
				var opened := room_shell.toggle_door(town.footing)
				hud.say("Door opened" if opened else "Door closed", 2.0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * 0.0025
		pitch = clampf(pitch - event.relative.y * 0.0025, -1.4, 1.4)
	elif event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("ui_cancel"):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(dt: float) -> void:
	var turn := (1.0 if Input.is_key_pressed(KEY_LEFT) else 0.0) - (1.0 if Input.is_key_pressed(KEY_RIGHT) else 0.0)
	yaw += turn * dt * 1.8
	var wish: Vector2 = hud.keys.way("move", state())
	walker.step(dt, wish, yaw, RUN if hud.keys.held("run", "foot") else WALK)
	camera.position = walker.eye(yaw)
	camera.rotation = Vector3(pitch, yaw, 0.0)
	hud.show_now(dt)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.storyState = { ready: true, x: %.3f, z: %.3f, doorOpen: %s };" % [walker.body.x, walker.body.z, "true" if room_shell.door_open() else "false"])
	if keep and not keep.tick(dt, snapshot):
		hud.say(keep.trouble, 3.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and keep:
		keep.write("auto", snapshot())


func snapshot() -> Dictionary:
	return kept.merged({
		"at": walker.body,
		"yaw": yaw,
		"door_open": room_shell.door_open(),
	}, true)


func _restore(from: Dictionary) -> void:
	if from.is_empty():
		return
	kept = from
	if from.get("door_open", false):
		room_shell.set_doors_open(town.footing, true)
	var at = from.get("at")
	if at is Vector3 and at.is_finite() and not is_nan(town.footing.floor_height_at(at)):
		walker.place(at)
	if from.get("yaw") is float and is_finite(from.yaw):
		yaw = from.yaw
