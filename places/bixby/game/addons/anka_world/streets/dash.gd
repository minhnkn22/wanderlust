extends Node2D
## What the screen of the player's car shows: speed, gear, indicators, the streets around it and the way it drives itself, the time and the music.
##
##   dash.setup(ride)                                            # streets/ride.gd. It goes into ride.car.screen by itself
##   dash.show_now({"hour": clock.hour, "music": radio.line()})  # every frame. Draws only when something has changed
##   ride.show_at(dt, camera, {"page": dash.page()})             # so that the picture lights the cabin

const LIT := Color("25c26b")
const ACCENT := Color("2d82f2")

## Metres a second in one unit of speed, and its name.
var unit := 1.0 / 3.6
var unit_name := "km/h"
var gears := ["P", "R", "N", "D"]
## Metres from the car to the top of the map.
var reach := 170.0
var _ride
var _now := {}
var _said := []
var _dark := false
# All lanes, laid once in metres round `_middle`: the edge of the streets, and the streets. Drawn line by line they cost a slow frame every half metre.
var _streets: Array[ArrayMesh] = []
var _middle := Vector2.ZERO


func setup(ride) -> void:
	_ride = ride
	visible = ride.car.screen != null
	# A car without a screen keeps it, and nothing is drawn.
	(ride.car.screen if visible else ride).add_child(self)
	if not visible: return
	var lines: Array[PackedVector2Array] = []
	for id in ride.traffic.net.at.size():
		var line := PackedVector2Array()
		for p: Vector3 in ride.traffic.net.at[id]:
			var at := Vector2(p.x, p.z)
			if line.is_empty() or line[-1].distance_squared_to(at) > 0.0001: line.append(at)
		if line.size() > 1: lines.append(line)
	if lines.is_empty(): return
	_middle = lines[0][0]
	var metre := _scale()
	_streets = [_laid(lines, 6.5 / metre, 1.0 / metre), _laid(lines, 4.5 / metre, 1.0 / metre)]


# Pixels a metre.
func _scale() -> float: return (_ride.car.screen.size.y - 58.0) * 0.68 / reach


# Ribbons with round ends as one mesh. The last `soft` metres fade, which keeps the edges smooth.
func _laid(lines: Array[PackedVector2Array], half: float, soft: float) -> ArrayMesh:
	var points := PackedVector2Array()
	var colours := PackedColorArray()
	var order := PackedInt32Array()
	var across := [-half - soft * 0.5, -half + soft * 0.5, half - soft * 0.5, half + soft * 0.5]
	for line in lines:
		var n := line.size()
		for k in n:
			var way := (line[mini(k + 1, n - 1)] - line[maxi(k - 1, 0)]).normalized()
			var side := way.orthogonal()
			if k > 0 and k < n - 1: side /= maxf(side.dot((line[k + 1] - line[k]).normalized().orthogonal()), 0.5)
			if k:
				var from := points.size() - 4
				for i in 3: order.append_array([from + i, from + i + 1, from + i + 4, from + i + 1, from + i + 5, from + i + 4])
			for i in 4:
				points.append(line[k] - _middle + side * across[i])
				colours.append(Color(1, 1, 1, 0.0 if i in [0, 3] else 1.0))
		for end: Vector2 in [line[0], line[-1]]:
			var hub := points.size()
			points.append(end - _middle)
			colours.append(Color.WHITE)
			for i in 12:
				for ring in 2:
					points.append(end - _middle + Vector2.from_angle(TAU * i / 12.0) * across[2 + ring])
					colours.append(Color(1, 1, 1, 1.0 - ring))
				var a := hub + 1 + i * 2
				var b := hub + 1 + (i + 1) % 12 * 2
				order.append_array([hub, a, b, a, a + 1, b, b, a + 1, b + 1])
	var given := []
	given.resize(Mesh.ARRAY_MAX)
	given[Mesh.ARRAY_VERTEX] = points
	given[Mesh.ARRAY_COLOR] = colours
	given[Mesh.ARRAY_INDEX] = order
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, given)
	return mesh


func gear() -> String:
	if not _ride.seated: return gears[0]
	return gears[1] if _ride.driver.speed() < -0.1 else gears[3]


## `now`: `hour`, `music`, `dark` if the rig knows better than the clock.
func show_now(now := {}) -> void:
	if not _ride or not visible or not is_inside_tree(): return
	_now = now
	var hour: float = now.get("hour", 12.0)
	_dark = now.get("dark", hour < 6.0 or hour >= 18.5)
	var at: Vector3 = _ride.car.position
	var key := [roundi(absf(_ride.driver.speed()) / unit), gear(), _ride.driver.blink(), _ride.car.lights.ticking, _ride.driver.driving_itself(), int(hour * 60), now.get("music", ""), _dark,
		roundi(at.x * 0.5), roundi(at.z * 0.5), roundi(_ride.car.rotation.y * 40.0)]
	if key == _said: return
	_said = key
	queue_redraw()
	_ride.car.screen.render_target_update_mode = SubViewport.UPDATE_ONCE


## How light the picture is, 1 for white.
func page() -> float: return 0.16 if _dark else 0.85


func _text(words: String, x: float, y: float, size: int, colour: Color, wide := -1.0, to := HORIZONTAL_ALIGNMENT_LEFT) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(x, y), words, to, wide, size, colour)


func _draw() -> void:
	if not _ride: return
	var room := Vector2(_ride.car.screen.size)
	var foot := room.y - 58.0
	var ink := Color("eef3f6") if _dark else Color("18242f")
	var quiet := Color("a0afbd") if _dark else Color("596876")
	_map(Rect2(270, 0, room.x - 270, foot))
	draw_rect(Rect2(0, 0, 270, room.y), Color("202930") if _dark else Color("f4f7f8"))
	for i in gears.size(): _text(gears[i], 24 + i * 28, 38, 20, ACCENT if gears[i] == gear() else quiet)
	_text("%d" % roundi(absf(_ride.driver.speed()) / unit), 0, 150, 92, ink, 270, HORIZONTAL_ALIGNMENT_CENTER)
	_text(unit_name, 0, 182, 20, quiet, 270, HORIZONTAL_ALIGNMENT_CENTER)
	for side in [-1, 1]:
		if _ride.driver.blink() not in [2, side] or not _ride.car.lights.ticking: continue
		var tip := Vector2(135 + side * 112, 116)
		draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(-side * 22, -18), tip + Vector2(-side * 22, 18)]), LIT)
	# The car between the lines of its lane, blue while it drives itself.
	var line := ACCENT if _ride.driver.driving_itself() else quiet
	for i in [-1, 1]: draw_line(Vector2(135 + i * 38, 226), Vector2(135 + i * 92, foot - 8), line, 4, true)
	draw_rect(Rect2(111, foot - 110, 48, 78), ink)
	draw_rect(Rect2(117, foot - 92, 36, 26), quiet)
	var bar := Color("131b24")
	draw_rect(Rect2(0, foot, room.x, room.y - foot), bar)
	var music: String = _now.get("music", "")
	if music: _text(music, 24, foot + 37, 22, Color("bbcbd8"), room.x - 170, HORIZONTAL_ALIGNMENT_LEFT)
	var minutes := int(_now.get("hour", 12.0) * 60)
	_text("%02d:%02d" % [minutes / 60 % 24, minutes % 60], room.x - 110, foot + 38, 24, Color.WHITE)


# The way ahead is up.
func _map(on: Rect2) -> void:
	draw_rect(on, Color("313e40") if _dark else Color("dae5d8"))
	var here := Vector2(_ride.car.position.x, _ride.car.position.z)
	var middle := on.position + Vector2(on.size.x * 0.5, on.size.y * 0.72)
	var turn := Transform2D(_ride.car.rotation.y, Vector2.ONE * _scale(), 0.0, middle) * Transform2D(0.0, -here)
	var laid := turn * Transform2D(0.0, _middle)
	var looks := [Color("55656a") if _dark else Color("b9c4c0"), Color("7d8c90") if _dark else Color.WHITE]
	for i in _streets.size(): draw_mesh(_streets[i], null, laid, looks[i])
	var goal: Vector3 = _ride.driver.goal
	if _ride.driver.driving_itself() and goal.is_finite():
		var there := (turn * Vector2(goal.x, goal.z)).clamp(on.position + Vector2.ONE * 16, on.end - Vector2.ONE * 16)
		draw_circle(there, 11, Color.WHITE)
		draw_circle(there, 7, Color("d8453b"))
	draw_circle(middle, 15, Color.WHITE)
	draw_colored_polygon(PackedVector2Array([middle + Vector2(0, -10), middle + Vector2(8, 8), middle + Vector2(0, 4), middle + Vector2(-8, 8)]), ACCENT)
