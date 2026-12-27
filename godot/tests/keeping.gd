extends SceneTree
# A trip is not lost: by going somewhere else, by a page that closes, by a file that cannot be read.
var failed := false


func check(ok: bool, what: String) -> void:
	if ok: return
	failed = true
	push_error(what)


func _initialize():
	run.call_deferred()


func fresh():
	var main = load("res://main.tscn").instantiate()
	root.add_child(main)
	current_scene = main
	await process_frame
	return main


func run():
	var main = await fresh()
	var g = main.game
	g.save_base = "user://keeping-test"
	_sweep(g)
	for i in 60: await process_frame
	g.autosave = true
	# Every number of the guide, with something of everything.
	var own := {"hour": 15.5, "rain": 1.0, "wiper_mode": 1, "mileage": 4321.0, "battery": 41.0, "food": 33.0, "water": 22.0, "energy": 55.0, "comfort": 44.0, "caffeine": 3.0,
		"cash": 1234, "bag": true, "snacks": 1, "quarters": 7, "order": "paid", "serve_time": 0.0, "receipt": "Coffee", "sips": 2, "serving": "coffee"}
	check(own.size() == g.KEPT.size() and own.has_all(g.KEPT), "The list of what is kept has changed")
	for index in range(1, 7):
		for field in own: g.set(field, own[field])
		g.road.home.lit = true
		g.press(KEY_1 + index - 1, true)
		for field in own: check(g.get(field) == own[field], "Shift and %d changes %s to %s" % [index, field, g.get(field)])
		check(g.road.home.lit and not g.paused, "Shift and %d switches the light off at home" % index)
	# A trip that begins has nothing of the last one.
	g.preset(1)
	check(g.cash == 5000 and g.mileage == 0 and not g.road.home.lit, "A new trip goes on with the old one")
	# What was paid for is on the disk within two seconds, not twelve.
	g.save_timer = 0.0
	g.saved_cash = g.cash
	g.cash -= 595
	var since := Time.get_ticks_msec()
	while not FileAccess.file_exists(g.save_base + ".auto") and Time.get_ticks_msec() - since < 4000: await process_frame
	check(FileAccess.file_exists(g.save_base + ".auto"), "A purchase waits for the next save")
	# Out of sight: saved, silent and still.
	g.mileage = 777.0
	g.leave()
	check(g.paused, "The game goes on where nobody looks")
	var fit: float = g.hud.sheet.scale.x
	for i in 5:
		await process_frame
		g.refresh()
	check(is_equal_approx(g.hud.sheet.scale.x, fit), "The keys are drawn in %.2f of their size" % (fit / g.hud.sheet.scale.x))
	g.mileage = 0.0
	check(g.load_trip("auto") and g.mileage >= 777.0 and g.cash == 4405, "What was there when one left is not kept")
	# The newest comes back, whichever it is.
	await create_timer(1.1).timeout
	g.mileage = 888.0
	g.save_trip()
	g.resume()
	check(is_equal_approx(g.mileage, 888.0), "A trip saved by hand gives way to an older one")
	# And the one before, if that cannot be read.
	g.mileage = 999.0
	g.save_trip()
	for slot in ["manual", "auto"]:
		var file := FileAccess.open(g.save_base + "." + slot, FileAccess.WRITE)
		file.store_string("half a")
		file.close()
	g.mileage = 0.0
	g.toast = ""
	g.resume()
	check(is_equal_approx(g.mileage, 888.0) and g.autosave, "One broken file loses the trip")
	# The one before today's comes before yesterday's by hand.
	_sweep(g)
	g.mileage = 100.0
	g.save_trip()
	for miles in [200.0, 300.0]:
		g.mileage = miles
		g.save_trip("auto")
	_break(g.save_base + ".auto")
	g.resume()
	check(is_equal_approx(g.mileage, 200.0), "Yesterday's trip comes back instead of today's: %.0f" % g.mileage)
	# A trip this game cannot go on with is not lost under the next ones, whoever wrote it.
	for before in [false, true]:
		_sweep(g)
		g.mileage = 400.0
		g.save_trip()
		var strange: Dictionary = g.keeper().read("manual")
		strange.destination = "a place that is gone"
		strange.mileage = 500.0
		if before:
			await create_timer(1.1).timeout
			var file := FileAccess.open(g.save_base + ".auto", FileAccess.WRITE)
			file.store_var(strange)
			file.close()
		else: g.keeper().write("auto", strange)
		g.resume()
		check(is_equal_approx(g.mileage, 400.0) and g.autosave, "A trip to nowhere stops the others")
		for i in 3: check(g.save_trip("auto"), "Nothing is saved any more")
		var kept := _asides(g)
		check(kept.size() == 1 and g.keeper().all([kept[0]])[0].data.mileage == 500.0, "A trip to a place that is gone is lost: %s" % [kept])
	_sweep(g)
	g.mileage = 888.0
	g.save_trip()
	_break(g.save_base + ".manual")
	# Nothing to be read at all: it is left alone.
	g.toast = ""
	g.resume()
	check(not g.autosave, "Files that cannot be read are written over")
	_sweep(g)
	# Who is thirsty is not held back, neither by hand nor by assist.
	for i in 60: await process_frame
	g.preset(3)
	g.water = 0.0
	g.pilot()
	check(g.assist, "It does not drive by itself")
	for i in 1200:
		g.water = 0.0
		g.advance(1.0 / 60.0, 0.0, 0.0, false, false)
	check(g.speed > 25.0, "Without water it drives %.1f m/s by itself" % g.speed)
	# Where to? A new trip asks, T asks again, and a number is enough.
	g.water = 90.0
	g.preset(1)
	g.autosave = true
	g.resume()
	check(g.choosing == INF and not g.paused, "A new trip does not ask where to go")
	g.refresh()
	check(g.hud.places.visible and g.hud.places.text.contains(g.road.home.site.name) and not g.hud.places.text.contains(g.route.destinations[g.road.home.site.parking].name), "The studio is not among the places: " + g.hud.places.text)
	var ids: Array = g.route.destinations.keys()
	for i in ids.size():
		g.preset(3)
		g.press(KEY_T)
		var water: int = g.quarters
		g.press(KEY_1 + i)
		check(g.assist and g.destination == ids[i] and g.choosing == 0.0 and g.quarters == water, "Number %d does not go to %s" % [i + 1, ids[i]])
		check(g.direction == (1 if g.route.destinations[ids[i]].s > g.station else -1), "It drives away from " + ids[i])
	# What does not show does not listen: behind the guide, and with everything hidden, 2 is water.
	for hides in [[KEY_SLASH, true], [KEY_TAB, false]]:
		g.preset(1)
		g.choosing = INF
		g.sip_time = 0.0
		g.press(hides[0], hides[1])
		g.press(KEY_2)
		check(g.choosing == 0.0 and not g.assist and g.sip_time > 0.0 and g.serving == "water", "The hidden list takes 2 for a place")
		g.press(hides[0], hides[1])
	g.sip_time = 0.0
	g.press(KEY_T)
	g.press(KEY_W)
	check(g.choosing == 0.0, "The list stays in front of who drives")
	g.press(KEY_T)
	for i in 400: g.advance(1.0 / 60.0, 0.0, 0.0, false, false)
	check(g.choosing == 0.0, "The list stays for ever")
	g.autosave = false
	_sweep(g)
	print("Keeping ", "failed" if failed else "passed")
	quit(1 if failed else 0)


func _break(path: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("half a")
	file.close()


func _asides(g) -> Array:
	var head: String = g.save_base.get_file() + "."
	return Array(DirAccess.get_files_at(g.save_base.get_base_dir())).filter(func(name): return name.begins_with(head) and name.ends_with(".aside")).map(func(name): return name.trim_prefix(head))


func _sweep(g) -> void:
	for slot in _asides(g): DirAccess.remove_absolute(g.save_base + "." + slot)
	for slot in ["auto", "manual"]:
		for more in ["", ".old", ".tmp"]:
			if FileAccess.file_exists(g.save_base + "." + slot + more): DirAccess.remove_absolute(g.save_base + "." + slot + more)
