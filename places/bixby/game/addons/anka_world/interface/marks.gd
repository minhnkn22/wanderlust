extends Control
## Small marks over the things nearby that can be used.
##
## Each mark is {at: Vector3, label: String, key: String, near: float}.
## A far mark is a dot. It opens into a key and a name at `near` = 1.

## How small the letters of a mark may get where its name is wider than the room: 11 points of 14.
const SMALLEST_FIT := 0.79

var marks: Array = []
var font: Font
var text_size := 14
var ink := Color("fffaf2")
var plate := Color(0.03, 0.06, 0.075, 0.72)
## When true, marks outside the frame or behind the camera stay at the edge with an arrow.
var edges := false
## Rectangles already taken on the screen, in pixels. Set before show_marks().
var taken: Array = []
## Pixels of one point: `Screen.point()`, times the player's size of letters. Marks are drawn in points.
var unit := 1.0
## Where marks may stand, in pixels, such as what a notch leaves. Empty is the whole view less 8 pixels.
var inside := Rect2()


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)


## Where a mark falls on the screen, or null behind the camera or off it.
static func place(camera: Camera3D, at: Vector3, frame: Vector2) -> Variant:
	if camera.is_position_behind(at): return null
	var p := camera.unproject_position(at)
	return p if Rect2(Vector2.ZERO, frame).grow(-24.0).has_point(p) else null


static func _edge_mark(camera: Camera3D, mark: Dictionary, frame: Vector2, full: Vector2, previous: Array, index: int) -> Dictionary:
	var local: Vector3 = camera.global_transform.affine_inverse() * mark.at
	# Straight ahead, but the player looks at the ground or the sky.
	if local.z < -0.1:
		var p := camera.unproject_position(mark.at) * frame / full
		if p.x >= 24.0 and p.x <= frame.x - 24.0:
			return mark.merged({"p": Vector2(p.x, clampf(p.y, 24.0, frame.y - 24.0))})
	var right := local.x >= 0.0
	# Behind the camera, a small turn can change the sign on every
	# frame. Keep the last bearing through a two-degree dead band.
	if local.z > 0.0 and absf(local.x) < local.z * tan(deg_to_rad(2.0)) and index < previous.size():
		var last: Dictionary = previous[index]
		if last.at.distance_to(mark.at) < 10.0 and last.key in ["←", "→"]: right = last.key == "→"
	var edge := Vector2(frame.x if right else 0.0, frame.y * 0.5)
	return mark.merged({"p": edge, "key": "→" if right else "←"}, true)


func show_marks(camera: Camera3D, next: Array) -> void:
	var frame := get_viewport_rect().size
	var seen := []
	# unproject_position answers in the pixels of the camera's own viewport,
	# which can be larger than the canvas on a Retina screen.
	var full := camera.get_viewport().get_visible_rect().size if camera.is_inside_tree() else frame
	for mark in next:
		var p = place(camera, mark.at, full)
		if p != null: seen.append(mark.merged({"p": p * frame / full}))
		elif edges: seen.append(_edge_mark(camera, mark, frame, full, marks, seen.size()))
	if seen.is_empty() and marks.is_empty(): return
	marks = seen
	if edges or not taken.is_empty():
		var room := inside if inside.has_area() else get_viewport_rect().grow(-8.0)
		for i in marks.size():
			# A name wider than the room gets smaller letters, and then loses its end.
			var wide := plate_of(marks[i]).size.x
			if wide > room.size.x:
				marks[i].fit = maxf(SMALLEST_FIT, room.size.x / wide * 0.98)
				var whole: String = marks[i].label
				for n in range(whole.length() - 1, 0, -1):
					if plate_of(marks[i]).size.x <= room.size.x: break
					marks[i].label = whole.left(n).strip_edges() + "…"
			var plate_at := plate_of(marks[i])
			var others := taken + marks.slice(0, i).map(plate_of)
			var moved := beside(plate_at, others, room)
			marks[i].p += moved - plate_at.position
	queue_redraw()


func _face() -> Font:
	return font if font else ThemeDB.fallback_font


## Letters in pixels. `fit` is below 1 for a mark that would be wider than its room.
func letters(fit := 1.0) -> int: return maxi(1, roundi(text_size * unit * fit))


func _cap_wide(key: String, tall: float, fit := 1.0) -> float:
	var key_wide := _face().get_string_size(key, HORIZONTAL_ALIGNMENT_LEFT, -1, letters(fit)).x
	return maxf(tall, key_wide + 12.0 * unit * fit)


## The plate that _draw() makes for a mark.
func plate_of(mark: Dictionary) -> Rect2:
	if mark.near < 1.0: return Rect2(mark.p - Vector2(7, 7) * unit, Vector2(14, 14) * unit)
	var fit: float = mark.get("fit", 1.0)
	var tall := text_size * 1.7 * unit * fit
	var cap_w := _cap_wide(mark.key, tall, fit)
	return Rect2(mark.p - Vector2(tall, tall) * 0.5, Vector2(cap_w + 21.0 * unit * fit + _face().get_string_size(mark.label, HORIZONTAL_ALIGNMENT_LEFT, -1, letters(fit)).x, tall))


## The place nearest to where `one` is at which it touches none of `others` and is inside of `room`.
static func beside(one: Rect2, others: Array, room: Rect2) -> Vector2:
	const GAP := 6.0
	var most := (room.end - one.size).max(room.position)
	var start := one.position.clamp(room.position, most)
	# Beside an edge of what is in the way, or where it was.
	var across := [start.x]
	var down := [start.y]
	for other: Rect2 in others:
		across.append_array([other.position.x - one.size.x - GAP, other.end.x + GAP])
		down.append_array([other.position.y - one.size.y - GAP, other.end.y + GAP])
	var best := start
	var least := INF
	for x: float in across: for y: float in down:
		var at := Vector2(x, y)
		if at != at.clamp(room.position, most) or at.distance_squared_to(start) >= least: continue
		if others.any(func(other): return Rect2(at, one.size).grow(GAP * 0.5).intersects(other)): continue
		least = at.distance_squared_to(start)
		best = at
	return best


func _draw() -> void:
	var face := _face()
	for mark in marks:
		var fit: float = mark.get("fit", 1.0)
		var s := unit * fit
		var points := letters(fit)
		var near: float = clampf(mark.near, 0.0, 1.0)
		var p: Vector2 = mark.p
		if near < 1.0:
			var fade := smoothstep(0.0, 0.25, near)
			draw_circle(p, 7.0 * s, Color(plate, plate.a * fade), true, -1.0, true)
			draw_circle(p, 3.0 * s, Color(ink, 0.9 * fade), true, -1.0, true)
			continue
		var tall := text_size * 1.7 * s
		var cap_w := _cap_wide(mark.key, tall, fit)
		var name_wide := face.get_string_size(mark.label, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
		var wide := cap_w + 9.0 * s + name_wide + 12.0 * s
		var box := StyleBoxFlat.new()
		box.bg_color = plate
		box.set_corner_radius_all(int(tall * 0.5))
		var at := p - Vector2(tall * 0.5, tall * 0.5)
		draw_style_box(box, Rect2(at, Vector2(wide, tall)))
		var key_wide := face.get_string_size(mark.key, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x
		var drop := (face.get_ascent(points) - face.get_descent(points)) * 0.5
		if cap_w <= tall:
			draw_circle(p, tall * 0.5 - 3.0 * s, Color(ink, 0.92), true, -1.0, true)
			draw_string(face, p + Vector2(-key_wide * 0.5, drop), mark.key, HORIZONTAL_ALIGNMENT_LEFT, -1, points, Color(plate, 1.0))
		else:
			var badge := StyleBoxFlat.new()
			badge.bg_color = Color(ink, 0.92)
			badge.set_corner_radius_all(int((tall - 6.0 * s) * 0.5))
			draw_style_box(badge, Rect2(at + Vector2(3.0, 3.0) * s, Vector2(cap_w - 6.0 * s, tall - 6.0 * s)))
			draw_string(face, Vector2(at.x + (cap_w - key_wide) * 0.5, p.y + drop), mark.key, HORIZONTAL_ALIGNMENT_LEFT, -1, points, Color(plate, 1.0))
		draw_string(face, Vector2(at.x + cap_w + 7.0 * s, p.y + drop), mark.label, HORIZONTAL_ALIGNMENT_LEFT, -1, points, ink)
