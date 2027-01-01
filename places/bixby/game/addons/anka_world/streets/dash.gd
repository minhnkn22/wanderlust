extends Node2D
## What the screen of the player's car shows: speed, gear, indicators, the streets around it and the way it drives itself, the time and the music, and in
## reverse what is behind.
##
##   dash.setup(ride)                                            # streets/ride.gd. It goes into ride.car.screen by itself
##   dash.show_now({"hour": clock.hour, "music": radio.line()})  # every frame. Draws only when something has changed
##   ride.show_at(dt, camera, {"page": dash.page()})             # so that the picture lights the cabin

const Surroundings := preload("../surroundings.gd")
const LIT := Color("25c26b")
const ACCENT := Color("2d82f2")

## Metres a second in one unit of speed, and its name.
var unit := 1.0 / 3.6
var unit_name := "km/h"
var gears := ["P", "R", "N", "D"]
## Metres from the car to the top of the map.
var reach := 170.0
## In reverse the picture of a camera at its tail. It has no lines for the way: those belong to one car's own.
var rear := true
var _behind: SubViewport
var _tail: Camera3D
var _looks := 0
## Maximum milliseconds per frame spent building the street map mesh (0 = all at once in setup()).
var step_budget_ms := 4.0 if OS.has_feature("web") else 0.0
var _ride
var _now := {}
var _said := []
var _dark := false
# All lanes, laid once in metres round `_middle`: the edge of the streets, and the streets. Drawn line by line they cost a slow frame every half metre.
var _streets: Array[ArrayMesh] = []
var _middle := Vector2.ZERO
var _lay_net: RefCounted = null
var _lay_lines: Array[PackedVector2Array] = []
var _lay_pass := 2
var _lay_idx := 0
var _lay_widths: Array[float] = []
var _lay_soft := 0.0
var _lay_pts := PackedVector2Array()
var _lay_cols := PackedColorArray()
var _lay_ord := PackedInt32Array()
var _lay_built: Array[ArrayMesh] = []


func setup(ride) -> void:
	_ride = ride
	visible = ride.car.screen != null
	# A car without a screen keeps it, and nothing is drawn.
	(ride.car.screen if visible else ride).add_child(self)
	if not visible: return
	if ride.traffic.net.at.is_empty(): return
	var metre := _scale()
	_lay_net = ride.traffic.net
	_lay_lines = []
	_lay_widths = [6.5 / metre, 4.5 / metre]
	_lay_soft = 1.0 / metre
	# Pass -1 extracts & simplifies 2D polylines from the 3D lane network within the frame budget.
	_lay_pass = -1
	_lay_idx = 0
	_lay_built = []
	_lay_pts = PackedVector2Array()
	_lay_cols = PackedColorArray()
	_lay_ord = PackedInt32Array()
	_streets = []
	if step_budget_ms <= 0.0:
		_step_lay(0)
	else:
		_step_lay(int(step_budget_ms * 1000.0))


func _process(_dt: float) -> void:
	if _lay_pass < 2:
		_step_lay(int(step_budget_ms * 1000.0))


# Pixels a metre.
func _scale() -> float: return (_ride.car.screen.size.y - 58.0) * 0.68 / reach


# Drop 2D collinear points introduced only by 3D elevation slopes (< 0.05 m chord error, ~0.12 px on screen).
static func _simplify_2d(pts3: PackedVector3Array, eps := 0.05) -> PackedVector2Array:
	var n := pts3.size()
	var line := PackedVector2Array()
	if n == 0: return line
	var first := Vector2(pts3[0].x, pts3[0].z)
	line.append(first)
	if n == 1: return line
	var last_kept := first
	for i in range(1, n - 1):
		var cur := Vector2(pts3[i].x, pts3[i].z)
		if last_kept.distance_squared_to(cur) <= 0.0001: continue
		var nxt := Vector2(pts3[i + 1].x, pts3[i + 1].z)
		var seg := nxt - last_kept
		var seg_len := seg.length()
		if seg_len < 1e-6: continue
		var dist := absf((cur.x - last_kept.x) * seg.y - (cur.y - last_kept.y) * seg.x) / seg_len
		if dist > eps:
			line.append(cur)
			last_kept = cur
	var end_pt := Vector2(pts3[n - 1].x, pts3[n - 1].z)
	if last_kept.distance_squared_to(end_pt) > 0.0001: line.append(end_pt)
	return line


func _step_lay(budget_usec: int) -> void:
	var began := Time.get_ticks_usec()
	if _lay_pass == -1:
		var net_at: Array[PackedVector3Array] = _lay_net.at
		while _lay_idx < net_at.size():
			var line := _simplify_2d(net_at[_lay_idx])
			if line.size() > 1: _lay_lines.append(line)
			_lay_idx += 1
			if budget_usec > 0 and Time.get_ticks_usec() - began >= budget_usec: return
		_lay_net = null
		if _lay_lines.is_empty():
			_lay_pass = 2
			return
		_middle = _lay_lines[0][0]
		_lay_idx = 0
		_lay_pass = 0
		if budget_usec > 0 and Time.get_ticks_usec() - began >= budget_usec: return
	while _lay_pass < 2:
		var half := _lay_widths[_lay_pass]
		var soft := _lay_soft
		var across := [-half - soft * 0.5, -half + soft * 0.5, half - soft * 0.5, half + soft * 0.5]
		while _lay_idx < _lay_lines.size():
			_lay_one(_lay_lines[_lay_idx], across)
			_lay_idx += 1
			if budget_usec > 0 and Time.get_ticks_usec() - began >= budget_usec: return
		var given := []
		given.resize(Mesh.ARRAY_MAX)
		given[Mesh.ARRAY_VERTEX] = _lay_pts
		given[Mesh.ARRAY_COLOR] = _lay_cols
		given[Mesh.ARRAY_INDEX] = _lay_ord
		var mesh := ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, given)
		_lay_built.append(mesh)
		_lay_pts = PackedVector2Array()
		_lay_cols = PackedColorArray()
		_lay_ord = PackedInt32Array()
		_lay_idx = 0
		_lay_pass += 1
	_streets = _lay_built
	_lay_lines = []
	_lay_built = []
	_said = []
	if _ride and visible and is_inside_tree():
		queue_redraw()
		_ride.car.screen.render_target_update_mode = SubViewport.UPDATE_ONCE


# Ribbons with round ends into the active batch arrays. The last `soft` metres fade, which keeps the edges smooth.
func _lay_one(line: PackedVector2Array, across: Array) -> void:
	var n := line.size()
	for k in n:
		var way := (line[mini(k + 1, n - 1)] - line[maxi(k - 1, 0)]).normalized()
		var side := way.orthogonal()
		if k > 0 and k < n - 1: side /= maxf(side.dot((line[k + 1] - line[k]).normalized().orthogonal()), 0.5)
		if k:
			var from := _lay_pts.size() - 4
			for i in 3: _lay_ord.append_array([from + i, from + i + 1, from + i + 4, from + i + 1, from + i + 5, from + i + 4])
		for i in 4:
			_lay_pts.append(line[k] - _middle + side * across[i])
			_lay_cols.append(Color(1, 1, 1, 0.0 if i in [0, 3] else 1.0))
	for end: Vector2 in [line[0], line[-1]]:
		var hub := _lay_pts.size()
		_lay_pts.append(end - _middle)
		_lay_cols.append(Color.WHITE)
		for i in 12:
			for ring in 2:
				_lay_pts.append(end - _middle + Vector2.from_angle(TAU * i / 12.0) * across[2 + ring])
				_lay_cols.append(Color(1, 1, 1, 1.0 - ring))
			var a := hub + 1 + i * 2
			var b := hub + 1 + (i + 1) % 12 * 2
			_lay_ord.append_array([hub, a, b, a, a + 1, b, b, a + 1, b + 1])


func gear() -> String:
	return gears["PRND".find(_ride.gear())]


## `now`: `hour`, `music`, `dark` if the rig knows better than the clock, `to` a point to mark and `name` what it is called.
func show_now(now := {}) -> void:
	if not _ride or not visible or not is_inside_tree(): return
	_now = now
	var hour: float = now.get("hour", 12.0)
	_dark = now.get("dark", hour < 6.0 or hour >= 18.5)
	var at: Vector3 = _ride.car.position
	var back: bool = rear and gear() == gears[1]
	if back: _look_back()
	elif _behind: _behind.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var key := [roundi(absf(_ride.driver.speed()) / unit), gear(), _ride.blink(), _ride.car.lights.ticking, _ride.driver.driving_itself(), int(hour * 60), now.get("music", ""), _dark, now.get("name", ""),
		roundi(at.x * 0.5), roundi(at.z * 0.5), roundi(_ride.car.rotation.y * 40.0)]
	if key == _said and not back: return
	_said = key
	queue_redraw()
	_ride.car.screen.render_target_update_mode = SubViewport.UPDATE_ONCE


func _look_back() -> void:
	if not _behind:
		_behind = SubViewport.new()
		_behind.size = Vector2i(_ride.car.screen.size) - Vector2i(270, 58)
		_behind.world_3d = _ride.get_world_3d()
		_ride.car.add_child(_behind)
		_tail = Camera3D.new()
		_tail.fov = 82.0
		_tail.near = 0.1
		_tail.far = 400.0
		_tail.cull_mask = 0xFFFFF & ~(Surroundings.INSIDE | Surroundings.LAYER)
		_behind.add_child(_tail)
	var end: float = _ride.car.ends(_ride.car.sheet).y
	_tail.global_transform = _ride.car.global_transform * Transform3D(Basis.from_euler(Vector3(-0.42, PI, 0)), Vector3(0, 0.95, end + 0.02))
	_behind.render_target_update_mode = SubViewport.UPDATE_ONCE
	_looks += 1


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
	var frame := Rect2(270, 0, room.x - 270, foot)
	# As in a mirror, once there is a picture.
	if _looks > 1 and gear() == gears[1]:
		draw_set_transform(Vector2(frame.end.x, 0), 0.0, Vector2(-1, 1))
		draw_texture_rect(_behind.get_texture(), Rect2(Vector2.ZERO, frame.size), false)
		draw_set_transform(Vector2.ZERO)
	else: _map(frame)
	draw_rect(Rect2(0, 0, 270, room.y), Color("202930") if _dark else Color("f4f7f8"))
	for i in gears.size(): _text(gears[i], 24 + i * 28, 38, 20, ACCENT if gears[i] == gear() else quiet)
	_text("%d" % roundi(absf(_ride.driver.speed()) / unit), 0, 150, 92, ink, 270, HORIZONTAL_ALIGNMENT_CENTER)
	_text(unit_name, 0, 182, 20, quiet, 270, HORIZONTAL_ALIGNMENT_CENTER)
	for side in [-1, 1]:
		if _ride.blink() not in [2, side] or not _ride.car.lights.ticking: continue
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
	if _now.get("name", ""):
		var wide := ThemeDB.fallback_font.get_string_size(_now.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
		draw_rect(Rect2(on.position + Vector2(12, 12), Vector2(wide + 24, 38)), Color("202930") if _dark else Color("f4f7f8"))
		_text(_now.name, on.position.x + 24, 39, 22, Color("eef3f6") if _dark else Color("18242f"))
	draw_circle(middle, 15, Color.WHITE)
	draw_colored_polygon(PackedVector2Array([middle + Vector2(0, -10), middle + Vector2(8, 8), middle + Vector2(0, 4), middle + Vector2(-8, 8)]), ACCENT)
