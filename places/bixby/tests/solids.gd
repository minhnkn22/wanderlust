extends SceneTree
## Every wall that stops a car in Santa Monica, as the ground of the town was told it: x, z, x, z, top, foot, and the height of the ground at its middle. For tests/envelope.py.
##   timeout 200 GODOT --headless --path GAME --script tests/solids.gd -- FILE     # then python3 tests/envelope.py ATUM FILE
const Town := preload("res://addons/anka_world/streets/town.gd")
func _initialize() -> void: run.call_deferred(OS.get_cmdline_user_args())
func run(args: PackedStringArray) -> void:
	var town := Town.new()
	root.add_child(town)
	town.open("res://data/story/sm")
	var streets: Node3D = load("res://story/places/sm_streets.tscn").instantiate()
	root.add_child(streets)
	streets.dress(town)
	for part in streets.parts: while not part.whole(): part.grow()
	var f = town.footing
	var out := PackedFloat32Array()
	for i in f._walls.size() / 5:
		var w: PackedFloat32Array = f._walls.slice(i * 5, i * 5 + 5)
		w.append(f._feet[i])
		w.append(f.base((w[0] + w[2]) / 2.0, (w[1] + w[3]) / 2.0))
		out.append_array(w)
	FileAccess.open(args[0], FileAccess.WRITE).store_buffer(out.to_byte_array())
	print("SOLIDS ", out.size() / 7)
	quit()
