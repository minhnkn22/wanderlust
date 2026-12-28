extends RefCounted
## The lights of a crossing whose roads take turns by the clock, with or without anybody there. signals.gd shows them. For a crossing that waits for somebody to press see signal_clock.gd.
##
##   var cycle := Cycle.new([Cycle.turn(14.0, 24.0, 18.0), Cycle.turn(11.0, 14.0, 12.0)], 7.0)     # two roads, and how far on the crossing is when the clock begins
##   for row in cycle.at(seconds): signals.show_as("pico/%d" % k, row.lamp, row.walk, row.hand, row.left)
##
## Nothing is counted on from frame to frame: the same second gives the same lights, after a save, a sleep or a leap.

const Clock := preload("signal_clock.gd")
var turns: Array
var offset := 0.0
var length := 0.0


## One road's turn. `speed` metres a second at which its drivers come, `wide` metres to walk along with it over the other road, `green` seconds at least.
static func turn(speed: float, wide: float, green: float) -> Dictionary:
	var times := Clock.times(speed, wide)
	return {"green": maxf(green, 7.0 + times.hurry), "amber": times.amber, "clear": 1.0, "hurry": times.hurry}


func _init(turns_: Array, offset_ := 0.0) -> void:
	turns = turns_
	offset = offset_
	for one in turns: length += one.green + one.amber + one.clear


## For each road {"lamp", "walk", "hand", "left"}: its lights, and what people see who want to cross it. They go while another road has green, as nobody turns here.
func at(seconds: float) -> Array:
	var t := fposmod(seconds + offset, length)
	var out := turns.map(func(_one): return {"lamp": "red", "walk": "wait", "hand": true, "left": 0.0})
	for k in turns.size():
		var one: Dictionary = turns[k]
		var all: float = one.green + one.amber + one.clear
		if t >= all:
			t -= all
			continue
		if t < one.green + one.amber: out[k].lamp = "green" if t < one.green else "amber"
		if t < one.green:
			var left: float = one.green - t
			for other in turns.size():
				if other == k: continue
				out[other].walk = "hurry" if left <= one.hurry else "walk"
				out[other].left = left if left <= one.hurry else 0.0
				out[other].hand = left <= one.hurry and fposmod(left, 1.0) > 0.5
		break
	return out
