extends SceneTree
# Whoever reads a sign looks into that shop: for every front of the town the trade on the board is the trade behind the pane, near and from afar,
# and none of them is only somebody who stands in. The shaders draw both by one number, which this works out as the graphics card does, in 32 bits.


func _initialize() -> void:
	run.call_deferred()


static func short(v: float) -> float:
	return PackedFloat32Array([v])[0]


static func part(v: float) -> float:
	return short(v - floorf(v))


## The row of the picture of signs that a shop wears: anka_row() in front.gdshaderinc.
static func row_of(seed_: float, rows: int) -> int:
	return int(short(short(part(short(seed_ * 3.0)) * rows) * short(0.9999)))


func run() -> void:
	var main: Node3D = load("res://main.tscn").instantiate()
	main.saves = "user://test-shops"
	root.add_child(main)
	await process_frame
	var fronts = main.parts.finish.finish.fronts
	var words: Array = main.parts.finish.finish.how.walls.signs
	var shader: ShaderMaterial = fronts._solid
	var shown: PackedInt32Array = shader.get_shader_parameter("anka_front_trade")
	var scenes = shader.get_shader_parameter("anka_front_scene")
	var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/goods/shops/rooms/rooms.json"))
	var wrong := []
	# Every trade that a sign names has pictures of its own.
	for i in words.size():
		var trade: String = words[i].get("trade", "")
		var got: String = fronts._trades[shown[i]] if shown[i] >= 0 else "whatever the lot gives"
		if got != trade: wrong.append("%s should sell as a %s and shows %s" % [words[i].say, trade, got])
		var room: int = scenes[shown[i]] if scenes and shown[i] >= 0 else -1
		if (book.kinds[room] if room >= 0 else "") != (trade if trade in book.kinds else ""): wrong.append("%s has the wrong room" % words[i].say)
	var kinds: Array = fronts.index.kinds
	var signed := 0
	var split := 0
	var seen := {}
	var r: PackedFloat32Array = fronts._records
	for section in fronts.index.sections:
		for i in range(int(section.strips[0]), int(section.strips[0] + section.strips[1])):
			var kind: Dictionary = main.parts.finish.finish.how.walls.get("kinds", {}).get(kinds[int(r[i * 20 + 12])], {}) if kinds[int(r[i * 20 + 12])] is String else kinds[int(r[i * 20 + 12])]
			if kind.get("hood_slot", "") != "sign" or float(kind.get("room", 4.5)) <= 7.0: continue
			for storey in int(r[i * 20 + 14]):
				# Near by fronts.gd, afar by shell.gdshader.
				var near := row_of(short(fposmod(r[i * 20 + 19] + storey * 0.61803, 1.0)), words.size())
				var afar := row_of(part(short(r[i * 20 + 19] + short(storey * short(0.61803)))), words.size())
				signed += 1
				split += int(near != afar)
				seen[near] = seen.get(near, 0) + 1
	if signed == 0: wrong.append("no front has a sign")
	if split: wrong.append("%d of %d shops change their trade as one comes near" % [split, signed])
	for text in wrong: print("FAIL ", text)
	print("SHOPS %s: %d shops with %d of %d signs" % ["OK" if wrong.is_empty() else "WRONG", signed, seen.size(), words.size()])
	quit(int(not wrong.is_empty()))
