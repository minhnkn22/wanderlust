extends Node
# The sounds of doing things. It watches the trip and never changes it: a
# door is heard because its angle moved, a step because a drawn shoe landed.
const Passes := preload("res://addons/anka_world/audio/passes.gd")
const Outdoors := preload("res://addons/anka_world/audio/outdoors.gd")
const Footfall := preload("res://addons/anka_world/audio/footfall.gd")
const Stride := preload("res://addons/anka_world/walking/stride.gd")

# What each choice at a counter, shelf or switch sounds like, in dB(A) at 1 m.
const USES := {
	"pay": ["till", 56.0], "plug": ["plug", 58.0], "unplug": ["unplug", 58.0],
	"food": ["rustle", 54.0], "water": ["cup", 48.0], "wc": ["flush", 62.0], "wc_home": ["flush", 62.0],
	"brew": ["pour", 54.0], "water_home": ["pour", 54.0], "finish": ["cup", 52.0],
}
const SWALLOWS := {"food": ["crunch", 56.0], "water": ["gulp", 50.0], "coffee": ["sip", 50.0]}

var sound
var passes := Passes.new()
var feet := Footfall.new()
var _was := {}
var _gull := 14.0


func setup(world_sound, game) -> void:
	sound = world_sound
	add_child(passes)
	passes.setup(sound.bank, Outdoors.BUS)
	game.used.connect(func(choice): _use(game, choice))
	game.photographed.connect(func(): sound.voices.play("shutter", 52.0))


func _use(game, choice: String) -> void:
	if USES.has(choice): sound.voices.play(USES[choice][0], USES[choice][1], game.feet + Vector3.UP)
	if choice == "pay":
		_was.serving = game.serve_time


# True once when a value crosses `at` upward since the last look.
func _passed(name: String, value: float, at: float) -> bool:
	var before: float = _was.get(name, value)
	_was[name] = value
	return before < at and value >= at


# Also while the game is paused and update() is not called.
func hush(quiet: bool) -> void:
	passes.silence(quiet)


func update(game, people, home_door: float, dt: float) -> void:
	if sound.muted:
		# A blow nobody heard is over.
		game.bump = 0.0
		return
	if dt <= 0.0: return
	var car: Vector3 = game.car.global_position
	var bus: StringName = &"Master" if sound.cabin else Outdoors.BUS
	_car(game, car, bus)
	_eat(game)
	_walk(game, people, dt)
	# The door slides at 6 m/s, so the recording joins it on the move.
	if absf(home_door - _was.get("home", home_door)) > 0.001 and not _was.get("home_moves", false):
		_was.home_moves = true
		sound.voices.play("slide", 58.0, game.road.home.frame * Vector3(0, 1.2, 4.13))
	elif is_equal_approx(home_door, _was.get("home", home_door)): _was.home_moves = false
	_was.home = home_door
	var near_shop: float = game.feet.distance_to(game.road.shop * Vector3(17, 0, 0))
	sound.beds.fridge.set_level(43.0 - 1.2 * near_shop if game.pedestrian and sound.shelter > 0.4 and near_shop < 14.0 else -100.0, dt)
	var over_water: bool = game.pedestrian and game.road.on_deck(game.feet) and (game.feet * game.road.deck).z > 20.0
	sound.beds.lapping.player.position = Vector3(0, -4, 0)
	sound.beds.lapping.set_level(55.0 if over_water else -100.0, dt, 2.0)
	_birds(game, dt)
	var sources := {}
	for i in game.traffic.size():
		if game.traffic[i].visible: sources[i] = game.traffic[i].global_position + Vector3.UP * 0.4
	passes.update(dt, sound.global_position, sources, sound.loss)


func _car(game, car: Vector3, bus: StringName) -> void:
	# A blade is at the end of its travel twice in each turn of the crank.
	var back: bool = game.wipers.phase >= PI
	var parked: bool = game.wipers.phase == 0.0
	if not parked and (back != _was.get("back", false) or _was.get("parked", true)):
		var wipe = sound.voices.play("wiper", 47.0 if sound.cabin else 44.0, null if sound.cabin else car, bus)
		if wipe: wipe.pitch_scale *= clampf(game.wipers.rate / 4.2, 0.85, 1.3)
	_was.back = back
	_was.parked = parked
	# Sheet metal on sheet metal is a hard slam, lower the harder it is.
	if game.bump > 0.0:
		var hit = sound.voices.play("door_shut_in" if sound.cabin else "door_shut", 66.0 + 18.0 * game.bump, null if sound.cabin else car, bus)
		if hit: hit.pitch_scale *= lerpf(0.9, 0.62, game.bump)
		game.bump = 0.0
	var ajar: float = game.boarding.opening if game.boarding else 0.0
	var before: float = _was.get("door", 0.0)
	var hinge: Vector3 = game.car.global_transform * Vector3(-1.0, 0.9, 0.0)
	if before <= 0.02 and ajar > 0.02: sound.voices.play("door_open", 62.0, hinge)
	if before > 0.02 and ajar <= 0.02 and game.boarding:
		sound.voices.play("door_shut_in" if sound.cabin else "door_shut", 72.0, null if sound.cabin else hinge)
	_was.door = ajar
	var glass: float = game.aperture
	var moving: bool = not is_equal_approx(glass, _was.get("glass", glass)) and glass > 0.0 and glass < 1.0
	_was.glass = glass
	sound.beds.window.set_level((52.0 if sound.cabin else 40.0) if moving else -100.0, get_process_delta_time(), 30.0)


func _eat(game) -> void:
	var length: float = game.route.goods.coffee[3]
	var done: float = 1.0 - game.sip_time / length if game.sip_time > 0.0 else 0.0
	if _passed("open", done, 0.03) and game.serving == "food": sound.voices.play("rustle", 52.0)
	if _passed("taste", done, 0.42): sound.voices.play(SWALLOWS[game.serving][0], SWALLOWS[game.serving][1])
	# Ice and cold brew go into the cup while the clerk stands with it.
	if game.serve_time > 0.0 and _was.get("serving", 0.0) > 0.0 and game.serve_time < _was.serving * 0.75:
		_was.serving = 0.0
		sound.voices.play("pour", 55.0, game.road.shop * Vector3(18, 1.1, 0))
	if _was.get("collecting", 0.0) > 0.0 and game.pickup_time == 0.0 and game.sips > 0: sound.voices.play("cup", 50.0, game.feet + Vector3.UP)
	_was.collecting = game.pickup_time


# What the shoe is on. The same rules that hold the shoe up decide.
static func ground(road, at: Vector3, hint: float) -> String:
	if road.home.floor_at(at) or road.on_deck(at): return "step_wood"
	var s: float = road.project(at, hint)
	if absf(s - road.shop_s) < 16.0 and (at * road.shop).x > 14.7: return "step_tile"
	var height: float = road.bare_sand(s, (at * road.frame(s)).x)
	return "step_sand" if is_finite(height) and absf(height - at.y) < 0.19 else "step_stone"


func _walk(game, people, dt: float) -> void:
	var landed: bool = game.foot.state == Stride.SETTLE and _was.get("state", 0) == Stride.FLIGHT
	_was.state = game.foot.state
	if not game.pedestrian or not people: return
	var side := 0.0
	if game.walking and not game.foot.air: side = people.planted_shoe(game.feet).w
	var stepped := feet.landed(side, game.walking, game.feet, dt)
	if not stepped and not landed: return
	var level: float = 50.0 + 7.0 * game.foot.run + (9.0 * game.foot.impact if landed else 0.0)
	sound.voices.play(ground(game.road, game.feet, game.foot_s), level, game.feet, &"Master", 0.06)


# Gulls call by day over the shore, from somewhere above and out of sight.
func _birds(game, dt: float) -> void:
	_gull -= dt
	if _gull > 0.0: return
	_gull = randf_range(11.0, 38.0)
	if sound.night > 0.4 or game.rain > 0.5 or not sound.beds.shore.player.playing: return
	var way: Vector3 = sound.beds.shore.player.position * Vector3(1, 0, 1)
	var at: Vector3 = way.normalized().rotated(Vector3.UP, randf_range(-1.2, 1.2)) * randf_range(18.0, 60.0) + Vector3.UP * randf_range(9.0, 20.0)
	sound.voices.play("gull", 84.0 - sound.loss, sound.global_position + at, Outdoors.BUS, 0.05)
