extends SceneTree
## Fixed physical dimensions for the recorded motorway comparisons. A new
## distant render mesh must not change the approach to the column or shop.
const Wreck := preload("res://addons/anka_world/vehicles/wreck.gd")
const FILE := "res://tools/impact/crush_grid.bin"
const FIELDS := ["from", "size", "many", "step", "near", "top", "lid", "room"]
static var _grids: Dictionary

static func for_car(folder: String) -> Dictionary:
	if _grids.is_empty():
		var source := FileAccess.open(FILE, FileAccess.READ)
		_grids = source.get_var()
	return _grids.get(folder, {})

## Rebuild from the 12.0 source car folders. See README for the exact revision.
func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2:
		push_error("Expected the source cars directory and the output filename")
		quit(1)
		return
	var grids := {}
	for model in ["model_y", "defender_110", "volvo_s90"]:
		var form := Wreck.shape_of(args[0].path_join(model))
		if not form.has_all(FIELDS):
			quit(1)
			return
		var grid := {}
		for key in FIELDS: grid[key] = form[key]
		grids["res://assets/cars/"+model] = grid
	var file := FileAccess.open(args[1], FileAccess.WRITE)
	if not file:
		push_error("Unable to write the contact grids")
		quit(1)
		return
	file.store_var(grids)
	quit()
