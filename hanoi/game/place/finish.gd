extends Node3D
# What makes Ocean Park look lived in: aged ground, fronts with rooms and shops, litter, cloud. Atum World's finish/ puts it together out of data/finish,
# which tools/dress.py makes from a pack and from what was measured here. Trees, palms, hedges and flowers are our own kinds in our own places (data/green.json,
# tools/green.py). --middle or --cheap after -- is the way for weaker hardware.

const Paving := preload("res://addons/anka_world/paving/paving.gd")
const DATA := "res://data/ground/"
const Finish := preload("res://addons/anka_world/finish/finish.gd")
const Kit := preload("res://addons/anka_world/roadside/kit.gd")
const Spread := preload("res://addons/anka_world/roadside/spread.gd")

var main: Node
## What the lights of the towers show today, a name in data/finish.json `shows` or nothing.
var show := ""
var finish := Finish.new()
var fronts: Node3D


func setup(to: Node) -> void:
	main = to
	fronts = finish.fronts
	add_child(finish)
	finish.cheap = OS.get_cmdline_user_args().has("--cheap")
	finish.middle = OS.get_cmdline_user_args().has("--middle")
	if not finish.open("res://data/finish", "res://assets/finish"):
		push_error("No data/finish. Run tools/dress.py")
		return
	finish.dress(main.town)
	# Large cloths over the tables of cafés, seen from further than the chairs below them.
	var cloth: Dictionary = finish.how.things.get("company", {}).get("sunshade", {})
	if cloth: Spread.lay(self, Kit.parasol(cloth), finish.poses("sunshade"), finish.ware, 160.0, true, PackedColorArray(), "sunshades")
	_put_on(JSON.parse_string(FileAccess.get_file_as_string("res://data/finish.json")).get("shows", {}))
	mow()
	finish.sky(main.rig)


## Blades at one's feet, wherever tools/green.py says lawn or weeds.
func mow() -> void:
	if finish.cheap: return
	var at: Array = JSON.parse_string(FileAccess.get_file_as_string(DATA + "plants.json")).town.near
	var tones: Dictionary = finish.how.ground.rows.grass
	add_child(finish.lawn)
	finish.lawn.setup(Paving.map(DATA + "lawn.bin"), Vector4(at[0], at[1], at[2], at[3]), {"ground": main.town.plan.kerb, "low": Finish.colour(tones.low), "high": Finish.colour(tones.high), "turf": "res://assets/plants/street", "drift": Paving.drift_of(tones)})


## Holidays have colours of their own: `-- --show NAME`, or by the date.
func _put_on(shows: Dictionary) -> void:
	var args := OS.get_cmdline_user_args()
	var today := Time.get_date_string_from_system().substr(5)
	for name in shows:
		if not shows[name] is Dictionary: continue
		if args.has("--show") and args[args.find("--show") + 1] == name or not args.has("--show") and shows[name].days.has(today): show = name
	if not show: return
	var paint: ImageTexture = fronts._solid.get_shader_parameter("anka_front_paint")
	var image := paint.get_image()
	for style in shows[show].palettes:
		# A paint comes in several tins, "techno", "techno/1" and so on.
		for row in fronts.index.palettes.size():
			var tin: String = fronts.index.palettes[row]
			if tin != style and not (tin.begins_with(style) and tin.trim_prefix(style).strip_edges().trim_prefix("/").trim_prefix("~").trim_prefix("#").is_valid_int()): continue
			for slot in shows[show].palettes[style]:
				var said: Array = shows[show].palettes[style][slot]
				var c := Color(said[0]).srgb_to_linear()
				c.a = said[1]
				image.set_pixel(fronts.Cells.SLOTS[slot], row, c)
	fronts.tell("anka_front_paint", ImageTexture.create_from_image(image))


## How far the lights on the outside of towers are up, by the hour.
func show_now() -> float: return Finish.between(finish.how.night.show, main.hour) if finish.how else 0.0


func step(_dt: float, eye: Vector3) -> void:
	if finish.how.is_empty(): return
	finish.weather(main.wet)
	finish.follow(eye)


func fill(eye: Vector3) -> void:
	if finish.how.is_empty(): return
	finish.weather(main.wet)
	finish.fill(eye)


func lit(_sun: float) -> void:
	if finish.how.is_empty(): return
	finish.light(main.rig, main.hour)
