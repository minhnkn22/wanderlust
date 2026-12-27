extends Control
## What comes next on the way: an arrow or a flag, how far, where, and a quieter line below.
##   cue.show_cue("arrive", "0.8 mi", "Malibu Pier", "Pacific Coast Hwy")      # "" for no icon hides it
const Look := preload("look.gd")

var most := 420.0
var text := ""
var _parts := []


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE


func show_cue(icon: String, far := "", title := "", below := "") -> void:
	var next := [icon, far, title, below]
	visible = icon != ""
	if next == _parts: return
	_parts = next
	text = "%s %s\n%s" % [far, title, below]
	var line := Look.wide(far, Look.inter(720), 16) + (7.0 if far else 0.0) + Look.wide(title, Look.inter(720), 16)
	size = Vector2(minf(most, 66.0 + maxf(line, Look.wide(below, Look.inter(500), 12)) + 17.0), 61)
	queue_redraw()


func _draw() -> void:
	if not _parts or not _parts[0]: return
	draw_style_box(Look.box(Look.plate, 18, Look.edge), Rect2(Vector2.ZERO, size))
	draw_style_box(Look.box(Look.fresh, 12), Rect2(15, 11.5, 38, 38))
	draw_texture_rect(Look.icon(_parts[0], 25, 2.4), Rect2(21.5, 18, 25, 25), false, Color("0b3d39"))
	var room := size.x - 66.0 - 14.0
	Look.words(self, Vector2(66, 0), 21.5, _parts[1], Look.inter(720), 16, Look.fresh)
	var x := Look.wide(_parts[1], Look.inter(720), 16) + (7.0 if _parts[1] else 0.0)
	Look.words(self, Vector2(66 + x, 0), 21.5, _parts[2], Look.inter(720), 16, Look.ink, room - x)
	Look.words(self, Vector2(66, 0), 42, _parts[3], Look.inter(500), 12, Look.quiet, room)
