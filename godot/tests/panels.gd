extends SceneTree
# The panels as somebody plays: none lies on another or leaves the window, the map points where one goes, the buttons do what their keys do.
#   check.mjs runs it without a window.  To look at them:
#   godot --path GAME --resolution 1280x720 --audio-driver Dummy --script .../panels.gd -- --capture-hud FOLDER
const PARTS := ["logo", "stats", "tools", "view_button", "keys_button", "cue", "pace", "chart", "card", "source", "trip", "hint", "supplies"]
var scene
var g
var failed := false


func _initialize(): run.call_deferred()


func check(ok: bool, label: String):
	if ok: return
	failed = true
	push_error(label)


func apart(id: String):
	var seen := {}
	for name in PARTS:
		var part: Control = g.hud.get(name)
		if part.is_visible_in_tree() and part.size.x > 1.0: seen[name] = Rect2(part.global_position, part.size * part.get_global_transform().get_scale())
	check(seen.size() > 4, id + ": hardly anything is shown")
	var window := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	for a in seen:
		check(window.encloses(seen[a]), "%s: %s leaves the window, %s" % [id, a, seen[a]])
		for b in seen: if a < b: check(not seen[a].intersects(seen[b]), "%s: %s lies on %s" % [id, a, b])
	if g.hud.sheet.visible:
		var sheet := Rect2(g.hud.sheet.global_position, g.hud.sheet.size * g.hud.sheet.scale)
		for name in ["stats", "tools", "hint"]: if seen.has(name): check(not sheet.intersects(seen[name]), "%s: the keys lie on %s" % [id, name])


func run():
	var args := OS.get_cmdline_user_args()
	var folder := args[1] if args.size() > 1 else ""
	scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	g = scene.game
	g.autosave = false
	var hud = g.hud
	for row in [["drive", 3, true, 0, 16.0], ["foot", 2, false, 1, 10.0], ["pier", 4, true, 1, 17.9], ["night", 3, true, 2, 21.0], ["travel", 4, false, 1, 13.0], ["pause", 3, true, 0, 13.0], ["empty", 2, false, 1, 13.0], ["charging", 1, true, 0, 13.0]]:
		var id: String = row[0]
		g.preset(row[1])
		g.driving = row[2]
		g.view = row[3]
		g.hour = row[4]
		g.paused = false
		g.choosing = 0.0
		g.muted = false
		if id == "drive": g.speed = 45.0 * g.route.mph
		if id == "travel": g.press(KEY_T)
		if id == "pause": g.press(KEY_ESCAPE)
		if id == "empty":
			g.food = 11.0
			g.muted = true
		if id == "charging":
			g.charging = true
			g.charge_left = 12.0
		g.refresh()
		if folder: scene.sync_world(0, true)
		hud.visible = true
		hud.display(g)
		apart(id)
		if folder:
			for i in 4: await process_frame
			await RenderingServer.frame_post_draw
			check(root.get_texture().get_image().save_jpg(folder.path_join(id + ".jpg"), 0.9) == OK, "No picture of " + id)
		if id == "drive":
			check(hud.pace.text.begins_with("45 mph") and hud.cue.text.contains("mi ") and hud.chart.text.contains("Malibu"), "It says %s, %s, %s" % [hud.pace.text, hud.cue.text, hud.chart.text])
			# The road ahead goes up on the map, whichever way the car stands.
			for way in [1, -1]:
				var pose: Transform3D = g.road.pose(g.station, 5.0, way)
				hud.chart.show_place(Vector2(pose.origin.x, pose.origin.z), pose.basis.get_euler().y, 0.0, "")
				var on: Vector3 = g.road.pose(g.station + way * 60.0, 5.0).origin
				var there: Vector2 = hud.chart._ground.transform * Vector2(on.x, on.z)
				check(there.y < hud.chart._middle().y - 15.0 and absf(there.x - hud.chart._middle().x) < 12.0, "Driving %d, the road ahead is drawn at %s" % [way, there])
			# The route of the map is the road that is driven, to a metre.
			var i: int = roundi((g.station - hud.way.from) / hud.way.step)
			var middle: Vector3 = g.road.frame(hud.way.from + i * hud.way.step).origin
			check(Vector2(middle.x, middle.z).distance_to(Vector2(hud.way.route[i][0], hud.way.route[i][1])) < 1.0, "The map's road lies beside the road")
		if id == "charging":
			check(hud.cue.text.contains("Charging"), "Nothing says that the car is charging: " + hud.cue.text)
			g.charging = false
			g.charge_left = 0.0
	# Every story has its photograph and whose it is, and each is told where it belongs.
	for row in hud.stories: check(hud.photos.has(row.photo) and row.credit != "", "No photograph for " + row.id)
	g.capture = false
	for row in hud.stories:
		if not row.has("s"): continue
		hud._tell(g, row.s)
		check(hud.card.text.contains(row.title) and hud.seen.has(row.id), "At %s the guide tells: %s" % [row.id, hud.card.text])
	hud.card.asked.emit("next")
	hud._tell(g, hud.stories[-1].s)
	check(not hud.card.text.contains(hud.stories[-1].title), "One cannot leaf on")
	# Buttons and keys are one thing.
	g.preset(3)
	for row in [["sound", "muted", true], ["pause", "paused", true], ["pause", "paused", false], ["keys", "guide", true], ["keys", "guide", false]]:
		(hud.keys_button if row[0] == "keys" else hud.tools).pressed.emit(row[0])
		check(g.get(row[1]) == row[2], "The button %s leaves %s at %s" % [row[0], row[1], g.get(row[1])])
	hud.tools.pressed.emit("auto")
	check(g.assist, "The button does not hand over the wheel")
	g.capture = true
	quit(1 if failed else 0)
