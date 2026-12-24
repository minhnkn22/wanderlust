extends Node3D
# What makes Ocean Park look lived in: aged ground, fronts with rooms and shops, litter, cloud. Atum World's finish/ puts it together out of data/finish,
# which tools/dress.py makes from a pack and from what was measured here. Trees, palms, hedges and flowers are our own kinds in our own places (data/green.json,
# tools/green.py). --cheap after -- is the way for weak hardware.

const Paving := preload("res://addons/anka_world/paving/paving.gd")
const DATA := "res://data/ground/"
const Finish := preload("res://addons/anka_world/finish/finish.gd")

var main: Node
var finish := Finish.new()
var fronts: Node3D


func setup(to: Node) -> void:
	main = to
	fronts = finish.fronts
	add_child(finish)
	finish.cheap = OS.get_cmdline_user_args().has("--cheap")
	if not finish.open("res://data/finish", "res://assets/finish"):
		push_error("No data/finish. Run tools/dress.py")
		return
	finish.dress(main.town)
	mow()
	finish.sky(main.rig)


## Blades at one's feet, wherever tools/green.py says lawn or weeds.
func mow() -> void:
	if finish.cheap: return
	var at: Array = JSON.parse_string(FileAccess.get_file_as_string(DATA + "plants.json")).town.near
	var tones: Dictionary = finish.how.ground.rows.grass
	add_child(finish.lawn)
	finish.lawn.setup(Paving.map(DATA + "lawn.bin"), Vector4(at[0], at[1], at[2], at[3]), {"ground": main.town.plan.kerb, "low": Finish.colour(tones.low), "high": Finish.colour(tones.high)})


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
