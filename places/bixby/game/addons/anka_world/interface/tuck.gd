extends Control
## Lets the player put each panel away to a tab on the edge of the screen, and fetch it back.
##
##   glass.add_child(tuck)                                # above the panels
##   tuck.add("map", chart, "Map", SIDE_LEFT)
##   tuck.changed.connect(save)                           # tuck.away() -> ["map"], for a save; tuck.put(["map"]) from one
##   func _process(dt):
##       chart.position = ...                             # where it belongs, as always
##       tuck.lay(Vector2(1280, 720), dt)                 # after that: slides what is away off its edge
##
## A panel keeps its own visibility and modulate: what is away lies beside the screen and is as visible as before. What is hidden for other reasons has neither a button nor a tab, unless `keeps` names it.
signal changed(id: String, is_away: bool)

const Look := preload("look.gd")
const THICK := 26.0
const GAP := 8.0
const SLIDE := 0.28

## Said when the mouse rests on a button, and for screen readers.
var hides := "Put away"
var shows := "Show"
## These keep their tab while their panel has nothing to say.
var keeps := []

var _rows := {}


# A button on a panel, or the tab that is left of it.
class Knob extends Control:
	signal pressed
	var id := ""
	var tab := false
	var side := SIDE_LEFT
	var label := ""
	var over := false

	func _init() -> void:
		mouse_filter = MOUSE_FILTER_STOP
		mouse_default_cursor_shape = CURSOR_POINTING_HAND
		mouse_entered.connect(_hover.bind(true))
		mouse_exited.connect(_hover.bind(false))

	func _hover(on: bool) -> void:
		over = on
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			accept_event()
			pressed.emit()

	func _draw() -> void:
		var upright := tab and (side == SIDE_LEFT or side == SIDE_RIGHT)
		var box := Look.box(Look.plate if over else Look.glass, 9 if tab else 8, Look.edge)
		if tab:
			# Square where it meets the edge.
			for corner in {SIDE_LEFT: [CORNER_TOP_LEFT, CORNER_BOTTOM_LEFT], SIDE_RIGHT: [CORNER_TOP_RIGHT, CORNER_BOTTOM_RIGHT], SIDE_TOP: [CORNER_TOP_LEFT, CORNER_TOP_RIGHT], SIDE_BOTTOM: [CORNER_BOTTOM_LEFT, CORNER_BOTTOM_RIGHT]}[side]: box.set_corner_radius(corner, 0)
			draw_style_box(box, Rect2(Vector2.ZERO, size))
			if upright: draw_set_transform(Vector2(0, size.y) if side == SIDE_LEFT else Vector2(size.x, 0), -PI / 2 if side == SIDE_LEFT else PI / 2)
			Look.words(self, Vector2(11, 0), THICK / 2.0, label, Look.inter(640), 12, Look.ink)
			return
		draw_style_box(box, Rect2(Vector2.ZERO, size))
		draw_texture_rect(Look.icon({SIDE_LEFT: "back", SIDE_RIGHT: "next", SIDE_TOP: "up", SIDE_BOTTOM: "down"}[side], 12, 2.6), Rect2(size * 0.5 - Vector2(6, 6), Vector2(12, 12)), false, Look.ink)


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	if not Look.icons.has("up"): Look.icons.up = "M5 15l7-7 7 7"
	if not Look.icons.has("down"): Look.icons.down = "M5 9l7 7 7-7"


## `corner` says where its button sits, as a share of the panel's size: Vector2(1, 0) is the right upper one.
func add(id: String, panel: Control, label: String, side: Side, corner := Vector2(1, 0)) -> void:
	var row := {"panel": panel, "side": side, "away": false, "gone": 0.0, "corner": corner}
	for tab in [false, true]:
		var knob := Knob.new()
		knob.id = id
		knob.tab = tab
		knob.side = side
		knob.label = label
		knob.visible = false
		knob.size = Vector2(20, 20)
		if tab:
			var long := Look.wide(label, Look.inter(640), 12) + 22.0
			knob.size = Vector2(THICK, long) if side == SIDE_LEFT or side == SIDE_RIGHT else Vector2(long, THICK)
		knob.pressed.connect(func(): put_away(id, not tab))
		add_child(knob)
		row["tab" if tab else "button"] = knob
	_rows[id] = row


func has(id: String) -> bool: return _rows.has(id)


func is_away(id: String) -> bool: return _rows.has(id) and _rows[id].away


func put_away(id: String, on: bool) -> void:
	if not _rows.has(id) or _rows[id].away == on: return
	_rows[id].away = on
	changed.emit(id, on)


## The names of all that are away, in their order.
func away() -> Array: return _rows.keys().filter(func(id): return _rows[id].away)


## The same from a save, at once. Names that it does not know are left out.
func put(names: Array) -> void:
	for id in _rows:
		_rows[id].away = names.has(id)
		_rows[id].gone = 1.0 if _rows[id].away else 0.0


func lay(area: Vector2, dt: float) -> void:
	size = area
	var at_edge := {SIDE_LEFT: [], SIDE_RIGHT: [], SIDE_TOP: [], SIDE_BOTTOM: []}
	for id in _rows:
		var row: Dictionary = _rows[id]
		var panel: Control = row.panel
		row.gone = move_toward(row.gone, 1.0 if row.away else 0.0, dt / SLIDE)
		var gone := smoothstep(0.0, 1.0, row.gone as float)
		var big := panel.size * panel.scale
		var home := Rect2(panel.position, big)
		var out := Vector2.ZERO
		match row.side:
			SIDE_LEFT: out.x = -home.end.x - 4.0
			SIDE_RIGHT: out.x = area.x - home.position.x + 4.0
			SIDE_TOP: out.y = -home.end.y - 4.0
			SIDE_BOTTOM: out.y = area.y - home.position.y + 4.0
		var there := panel.visible and panel.modulate.a > 0.02
		panel.position += out * gone
		var button: Knob = row.button
		button.visible = there and row.gone == 0.0
		# Across the corner and not in it, where the panel has its words. Never over the edge of the screen.
		button.position = (panel.position + big * row.corner - button.size * 0.5 + (row.corner * 2.0 - Vector2.ONE) * 3.0).clamp(Vector2.ZERO, area - button.size)
		# Seen when one looks for it, and hardly otherwise.
		button.modulate.a = panel.modulate.a * (1.0 if button.over else 0.5)
		button.tooltip_text = "%s · %s" % [hides, button.label]
		var tab: Knob = row.tab
		tab.visible = row.gone > 0.0 and (there or keeps.has(id))
		tab.tooltip_text = "%s · %s" % [shows, tab.label]
		if tab.visible: at_edge[row.side].append([home.get_center().y if row.side in [SIDE_LEFT, SIDE_RIGHT] else home.get_center().x, tab, gone])
	for side in at_edge:
		var upright: bool = side in [SIDE_LEFT, SIDE_RIGHT]
		var room := area.y if upright else area.x
		at_edge[side].sort_custom(func(a, b): return a[0] < b[0])
		# One beside the other where their panels would leave them on top of each other, and all of them on the screen.
		var from := GAP
		var spots := []
		for entry in at_edge[side]:
			var long: float = entry[1].size.y if upright else entry[1].size.x
			var at := maxf(from, entry[0] - long * 0.5)
			spots.append(at)
			from = at + long + GAP
		var until := room - GAP
		for i in range(spots.size() - 1, -1, -1):
			var tab: Knob = at_edge[side][i][1]
			var long := tab.size.y if upright else tab.size.x
			spots[i] = minf(spots[i], until - long)
			until = spots[i] - GAP
			var hid: float = THICK * (1.0 - at_edge[side][i][2])
			match side:
				SIDE_LEFT: tab.position = Vector2(-hid, spots[i])
				SIDE_RIGHT: tab.position = Vector2(area.x - THICK + hid, spots[i])
				SIDE_TOP: tab.position = Vector2(spots[i], -hid)
				SIDE_BOTTOM: tab.position = Vector2(spots[i], area.y - THICK + hid)
