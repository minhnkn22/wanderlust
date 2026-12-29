extends SceneTree
## The first contact takes 1.45 seconds. A follow-up pressed on the way
## back down should have exactly one effect even when keys repeat.
const Hands := preload("res://story/hands.gd")
const Journey := preload("res://journey.gd")

class Table:
	extends Node3D
	var ride
	var journey := Journey.new()
	var _crossing := ""
	var ears
	var hud
	var shoulder
	var n := 0
	func say(_words, _level) -> void: pass
	func _save_now() -> void: n += 1


func _initialize() -> void:
	var table := Table.new()
	table.ears = table
	table.hud = table
	var hands := Hands.new()
	hands.setup(table)
	var trip = table.journey.trip
	table.journey.open("res://data/journey.json")
	trip.pack_order(["meal","coffee"],"lunch")
	hands.pack()
	hands.act("eat")
	for i in 38: hands.step(.05,false)
	var ok: bool = table.n == 1 and trip.serving("eat").remaining == 2
	for i in 5: hands.act("sip")
	for i in 140: hands.step(.05,false)
	ok = ok and table.n == 2 and trip.serving("sip").remaining == 2 and hands.phase == 0
	if ok: print("NEXT BITE OK")
	else: push_error("A second action was lost or repeated")
	table.free()
	quit(0 if ok else 1)
