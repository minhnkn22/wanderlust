extends SceneTree
# The highway's own surface: the sheet is read, belongs to this road, and lies the right way round.
const Worn := preload("res://addons/anka_world/streets/worn.gd")
var failed := false


func check(ok: bool, what: String) -> void:
	if ok: return
	push_error(what)
	failed = true


func mean(worn, from: float, to: float, right: float, left: float) -> float:
	var sum := 0.0
	var n := 0
	for i in 40:
		for k in 12:
			sum += worn.light(lerpf(from, to, (i + 0.5) / 40.0), lerpf(right, left, (k + 0.5) / 12.0))
			n += 1
	return sum / n


func _initialize():
	var worn := Worn.new()
	check(worn.open("res://data/road/worn.json"), "the surface of the highway cannot be read")
	if worn.sheet == null: quit(1); return
	check(worn.facts["long"] > 2700.0 and worn.facts.wide >= 12.6, "it is shorter or narrower than the road")
	# A trench cut across the landward lanes at 2283 m, new and dark; the same place towards the sea is old.
	check(mean(worn, 2282.2, 2283.4, -6.8, -2.6) < 0.88 * mean(worn, 2276.0, 2280.0, -6.8, -2.6), "the trench at 2283 is missing")
	# The patch at 1782 lies on the landward side.
	check(mean(worn, 1781.0, 1784.0, -7.4, -6.2) < 0.92 * mean(worn, 1786.5, 1792.0, -7.4, -6.2), "the patch at 1782 lies elsewhere: mirrored?")
	# No paint, no car and no shadow is left in it. Beyond the seaward lanes there are slabs of real concrete before the pier's car park.
	for i in 2700:
		for k in 7:
			var light: float = worn.light(i + 0.5, -10.5 + k * 3.0)
			if light < 0.25 or light > 1.9: check(false, "something stands on the road at %d m" % i); break
		if failed: break
	# The end goes on as a mirror.
	check(absf(worn.light(2741.0, 3.0) - worn.light(2739.0, 3.0)) < 0.05 and absf(worn.light(-7.0, 3.0) - worn.light(7.0, 3.0)) < 0.05, "the road jumps where the photograph ends")
	print("ROAD SURFACE OK" if not failed else "ROAD SURFACE FAILED")
	quit(1 if failed else 0)
