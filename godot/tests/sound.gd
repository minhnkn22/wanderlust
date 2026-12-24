extends SceneTree
# What is heard, checked against what is drawn: shoes, doors, blades, waves
# and passing cars. Nothing here judges how it sounds.
const Road := preload("res://road.gd")
const Sound := preload("res://pacific_sound.gd")
const Foley := preload("res://foley.gd")
const Passes := preload("res://addons/anka_world/audio/passes.gd")
const DT := 1.0 / 60.0

class Listener extends "res://addons/anka_world/audio/voices.gd":
	var heard: Array[String] = []
	func play(name: String, level: float, at = null, bus := &"Master", vary := 0.04, from := 0.0) -> Node:
		heard.append(name)
		return super(name, level, at, bus, vary, from)

var game
var people
var sound
var foley
var door := 0.0


func _initialize() -> void:
	run.call_deferred()


func step(dt := DT, forward := 0.0, fast := false) -> void:
	game.advance(dt, forward, 0.0, fast)
	people.update_people(game, dt)
	sound.global_position = game.camera.global_position
	sound.cabin = game.driver_view
	sound.speed = absf(game.speed)
	sound.aperture = game.aperture
	foley.update(game, people, door, dt)


func count(name: String) -> int:
	return sound.voices.heard.count(name)


func run() -> void:
	game = preload("res://game.gd").new()
	game.capture = true
	game.autosave = false
	root.add_child(game)
	game.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	people = preload("res://people.gd").new()
	root.add_child(people)
	people.setup(game)
	sound = Sound.new()
	sound.voices.free()
	sound.voices = Listener.new()
	root.add_child(sound)
	var tide := PackedByteArray()
	tide.resize(1621 * 471)
	tide.fill(127 - 20) # Twenty metres from the water, everywhere.
	sound.setup(tide)
	foley = Foley.new()
	root.add_child(foley)
	foley.setup(sound, game)
	for name in sound.bank.credits:
		var credit: Dictionary = sound.bank.credits[name]
		assert(credit.license == "CC0-1.0" and credit.by != "" and credit.page.begins_with("https://"))
	for row in [Foley.USES, Foley.SWALLOWS]:
		for key in row: assert(sound.bank.clips.has(row[key][0]), "No recording for " + key)

	# The right ground, and one sound for each drawn shoe.
	game.preset(2)
	game.flow.density = 0
	var road = game.road
	for place in [["step_sand", road.pose(15360.0, -36.0).origin], ["step_stone", road.pose(15360.0, 8.0).origin],
			["step_wood", Road.local_point(road.deck, [0, 0, 30])], ["step_tile", road.shop * Vector3(16.5, 0, -1.5)]]:
		game.feet = place[1]
		game.foot_s = road.project(game.feet, road.shop_s if place[0] == "step_tile" else (road.pier_s if place[0] == "step_wood" else 15360.0))
		game.feet.y = road.floor_y(game.feet, game.foot_s)
		assert(Foley.ground(road, game.feet, game.foot_s) == place[0], "%s: %s" % [place[0], Foley.ground(road, game.feet, game.foot_s)])
	for hz in [30, 60]:
		game.preset(2)
		var frame: Transform3D = road.pose(15360.0, -36.0)
		game.feet = frame.origin
		game.foot_s = 15360.0
		game.feet.y = road.floor_y(game.feet, game.foot_s)
		game.yaw = frame.basis.get_euler().y
		game.facing = game.yaw
		sound.voices.heard.clear()
		var strides := 0.0
		var gait: float = game.gait
		for i in hz * 5:
			step(1.0 / hz, 1.0)
			strides += fposmod(game.gait - gait, 1.0)
			gait = game.gait
		assert(absf(count("step_sand") - strides * 2.0) <= 1.5, "%d steps in %.2f strides" % [count("step_sand"), strides])
		assert(sound.voices.heard.size() == count("step_sand"))

	# Getting out and in again: one latch and one slam each way.
	game.preset(1)
	for i in 90: step()
	sound.voices.heard.clear()
	for way in 2:
		game.board()
		assert(game.boarding != null, "No way out of the car")
		for i in 60 * 12:
			step()
			if not game.boarding: break
		assert(game.boarding == null)
		assert(count("door_open") == way + 1 and count("door_shut") + count("door_shut_in") == way + 1, str(sound.voices.heard))

	# Blades: one stroke out and one back.
	game.rain = 1.0
	game.wiper_mode = 4
	sound.voices.heard.clear()
	var turns := 0.0
	for i in 600:
		step()
		turns += game.wipers.rate * DT / PI
	assert(absf(count("wiper") - turns) <= 1.5, "%d wipes in %.1f strokes" % [count("wiper"), turns])
	game.rain = 0.0

	# Each thing to eat or drink sounds like itself.
	for item in ["food", "water", "coffee"]:
		game.sips = 3
		sound.voices.heard.clear()
		game.consume(item)
		for i in 220: step()
		assert(count(Foley.SWALLOWS[item][0]) == 1, item + str(sound.voices.heard))

	# A blow is heard once, and one nobody could hear is not kept for later.
	for quiet in [false, true]:
		sound.voices.heard.clear()
		sound.set_muted(quiet)
		game.bump = 0.8
		for i in 3: step()
		sound.set_muted(false)
		for i in 3: step()
		assert(count("door_shut") + count("door_shut_in") == int(not quiet), "bump muted=%s %s" % [quiet, sound.voices.heard])
	# A pause stops passing cars although nothing else is updated.
	foley.hush(true)
	assert(foley.passes.muted and foley.passes._going.is_empty())
	foley.hush(false)

	# A breaker is loudest as the drawn one falls, and none is missed.
	sound.cabin = false
	var clock := 0.0
	var falls := []
	var last := [null, null]
	for i in 60 * 90:
		clock += DT
		var coming: float = sound._coming.peak
		sound.mix_at(preload("res://pacific.gd").ORIGIN, clock, 0.0, DT)
		if sound._coming.peak != coming or sound.breakers[1 - sound._turn].stream != last[1 - sound._turn]:
			falls.append(clock + coming)
			last[1 - sound._turn] = sound.breakers[1 - sound._turn].stream
	assert(falls.size() >= 12 and falls.size() <= 15, "%d waves in 90 s" % falls.size())
	for i in range(1, falls.size()): assert(falls[i] - falls[i - 1] > 4.0 and falls[i] - falls[i - 1] < 9.0)

	# Real traffic, standing on the pavement.
	game.preset(2)
	game.flow.density = 2
	game.flow.place(game)
	var spot: Transform3D = road.pose(15700.0, road.kerb + 1.7)
	game.feet = spot.origin
	game.foot_s = 15700.0
	var ear: Vector3 = spot.origin + Vector3.UP * 1.6
	var passes: Passes = Passes.new()
	root.add_child(passes)
	passes.setup(sound.bank, &"Master")
	var due := {}
	var nearest := {}
	var error := 0.0
	var heard := 0
	for i in 60 * 60:
		game.flow.update(game, DT)
		var sources := {}
		for k in game.traffic.size(): if game.traffic[k].visible: sources[k] = game.traffic[k].global_position
		passes.update(DT, ear, sources)
		for k in passes._going:
			var item = passes._going[k]
			if item.fading: continue
			var near: float = ear.distance_to(sources[k])
			if not due.has(k):
				due[k] = i * DT + item.ends
				nearest[k] = [INF, 0.0]
			if near < nearest[k][0]: nearest[k] = [near, i * DT]
			elif i * DT > due[k] + 1.0 and due[k] > 0.0:
				error = maxf(error, absf(due[k] - nearest[k][1]))
				heard += 1
				due[k] = -INF
		for k in due.keys(): if not passes._going.has(k): due.erase(k)
	assert(heard >= 5, "only %d cars heard" % heard)
	assert(error < 0.5, "a car was %.2f s from its sound" % error)

	sound.set_muted(true)
	foley.update(game, people, door, DT)
	for player in sound.find_children("*", "", true, false):
		if "playing" in player: assert(not player.playing, "Still playing: " + str(player.get_path()))
	print("Sound passed: ", heard, " cars within ", snappedf(error, 0.01), " s, ", falls.size(), " waves in 90 s")
	await create_timer(0.3).timeout
	for node in [passes, foley, sound, people, game]: node.queue_free()
	# The mixer lets go of stopped sounds a moment later.
	await create_timer(0.4).timeout
	quit()
