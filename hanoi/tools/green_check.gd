extends SceneTree
## Whether what tools/green.py and tools/furniture.py have set stands on ground that a walker's feet know: not in a house, in water or in the air.
##   godot --headless --path game --script $PWD/tools/green_check.gd
## The rasters of the tools are half a metre coarse, so a few in ten thousand may fail. More is a fault.

func _init() -> void:
	var F = load("res://addons/anka_world/streets/footing.gd").new()
	var plan = JSON.parse_string(FileAccess.get_file_as_string("res://data/town/town.json"))
	F.open(plan, "res://data/town")
	var book: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ground/plants.json"))
	var rows := FileAccess.get_file_as_bytes("res://data/ground/plants.bin").to_float32_array()
	var all := {}
	# What is set into the lawn on purpose, for its size (green.json).
	var sunk: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/green.json")).rules.sunk
	for kind in book.kinds:
		var l := []
		for i in range(int(book.kinds[kind][0]), int(book.kinds[kind][0] + book.kinds[kind][1])): l.append([rows[i*5], rows[i*5+1] + rows[i*5+4] * sunk.get(kind, 0.0), rows[i*5+2]])
		all[kind] = l
	var set_: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ground/set.json")).set
	for k in set_: if k != "kerb_high": all[k] = set_[k]
	var bad := 0
	var count := 0
	for kind in all:
		var got := {}
		var l: Array = all[kind]
		l.sort_custom(func(a, b): return Vector2i(floori(a[0]/64), floori(a[2]/64)) < Vector2i(floori(b[0]/64), floori(b[2]/64)))
		var off := 0
		for p in l:
			var k: int = F.kind(p[0], p[2]); got[k] = got.get(k, 0) + 1
			var y: float = F.floor_height_at(Vector3(p[0], 0, p[2]))
			if not is_nan(y) and absf(y - p[1]) > 0.02: off += 1
		var wrong: int = got.get(0, 0) + got.get(3, 0) + got.get(4, 0) + (off if kind != "drain" else 0)
		bad += wrong
		count += l.size()
		if wrong or off: print(kind, " nothing/house/wet: ", got.get(0,0), "/", got.get(3,0), "/", got.get(4,0), " of ", l.size(), " wrong height ", off)
	var ok := bad * 2000 <= count
	print("%s %d of %d things stand wrong" % ["GREEN OK" if ok else "GREEN FAILED", bad, count])
	quit(0 if ok else 1)
