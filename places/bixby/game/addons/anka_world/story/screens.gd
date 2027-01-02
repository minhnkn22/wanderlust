extends RefCounted
## UI screens, localization, keys, settings, journal, touch buttons, HUD and subtitles
## for a data-driven story game. Holds no game-specific names, places, languages or tasks.

const Loc := preload("../interface/loc.gd")
const Look := preload("../interface/look.gd")
const Keys := preload("../interface/keys.gd")
const Settings := preload("../interface/settings.gd")
const SettingsScreen := preload("../interface/settings_screen.gd")
const Menu := preload("../interface/menu.gd")
const Choice := preload("../interface/choice.gd")
const StoryCard := preload("../interface/story_card.gd")
const Paper := preload("../interface/paper.gd")
const Journal := preload("../interface/journal.gd")
const Touch := preload("../interface/touch.gd")
const Presenting := preload("../interface/presenting.gd")
const Spots := preload("../interface/spots.gd")
const Marks := preload("../interface/marks.gd")
const LessonCard := preload("../interface/lesson_card.gd")
const Legend := preload("../interface/legend.gd")
const Screen := preload("../interface/screen.gd")
const Words := preload("../interface/words.gd")

const DEFAULT_WORDS := {
	"hud.closed": "Opens at {hour}",
	"hud.saved": "Saved",
	"hud.loaded": "Loaded",
	"hud.save_failed": "Could not save",
	"hud.cant_save": "Cannot save during a conversation",
	"hud.hurry": "Next line",
	"hud.skip": "Skip",
	"hud.skip_again": "Press again to skip",
	"hud.hide_tips": "Hide",
	"key.group.move": "Movement",
	"key.group.story": "Story",
	"key.move": "Walk",
	"key.run": "Run",
	"key.use": "Use / Talk",
	"key.use.short": "Use",
	"key.wait": "Wait to opening hour",
	"key.wait.short": "Wait",
	"key.journal": "Journal",
	"key.journal.short": "Book",
	"key.tips": "Hide tips",
	"key.pause": "Pause",
	"key.hurry": "Next line",
	"key.hurry.short": "Next",
	"key.skip": "Skip scene",
	"key.skip.short": "Skip",
	"set.master": "Overall volume",
}

const STANDARD_VARS := ["n", "of", "what", "cap", "other", "hour"]

var loc: Loc
var keys: Keys
var settings: Settings
var spots := Spots.new()
var marks := Marks.new()
var hint := Legend.new()
var lesson_card := LessonCard.new()
var clock_label := Label.new()
var notice_label := Label.new()
var subtitle_box := VBoxContainer.new()
var touch := Touch.new()
var menu := Menu.new()
var choice := Choice.new()
var card := StoryCard.new()
var paper := Paper.new()
var journal := Journal.new()
var settings_page := SettingsScreen.new()
var presenting: Presenting
var hud_layer := CanvasLayer.new()
var touch_layer := CanvasLayer.new()
var sub_layer := CanvasLayer.new()
var screen_layer := CanvasLayer.new()

var _owner: Node3D
var _notice_left := 0.0
# There was no room for the notice in this picture.
var _notice_waits := false
# Places that were searched for lately, see _beside().
var _found := {}
var _sub_key := ""
var _sync_fn: Callable
var _extra_words := {}


func build(owner_node: Node3D, cfg: Dictionary) -> void:
	_owner = owner_node
	_sync_fn = cfg.get("sync_layers", Callable())
	var manifest: Dictionary = cfg.get("manifest", {})
	var data_root := str(cfg.get("data_root", "res://data"))
	var key_rows := default_keys()
	var shared_states: Dictionary = cfg.get("shared_key_states", {})
	if not shared_states.is_empty():
		for row in key_rows:
			var rid := str(row.id)
			if not shared_states.has(rid): continue
			var in_list: Array = row.get("in", [])
			if in_list.is_empty(): continue
			for st in shared_states[rid]:
				if not in_list.has(st): in_list.append(st)
			var touch_cfg: Variant = row.get("touch")
			if touch_cfg is Dictionary:
				for st in shared_states[rid]:
					if not touch_cfg.has(st) and touch_cfg.has("play"):
						touch_cfg[st] = touch_cfg["play"]
	var extra_k: Array = cfg.get("extra_keys", [])
	for row in extra_k: key_rows.append(row)
	keys = Keys.new(key_rows)
	var extra_words: Dictionary = cfg.get("extra_words", {})
	for wk in extra_words:
		if not _extra_words.has(wk): _extra_words[wk] = extra_words[wk]
	var key_ids := {}
	for row in key_rows: key_ids[str(row.id)] = true
	loc = _make_loc(manifest, data_root, key_ids, _extra_words)

	var keep = cfg.get("keep")
	var lang_names := _language_names(manifest, loc.languages)
	var std_opts := {
		"window": _owner.get_window(),
		"loc": loc,
		"names": lang_names,
		"buses": cfg.get("buses", {"Master": "set.master"}),
		"touch": touch,
	}
	var set_rows := Settings.standard(std_opts)
	var extra_s: Array = cfg.get("extra_settings", [])
	for row in extra_s: set_rows.append(row)
	settings = Settings.new(set_rows, keys)
	var settings_keep = cfg.get("settings_keep", keep)
	if settings_keep: settings.restore(settings_keep.read("settings"))

	hud_layer.layer = 1
	touch_layer.layer = 2
	sub_layer.layer = 3
	screen_layer.layer = 4
	for layer in [hud_layer, touch_layer, sub_layer, screen_layer]: _owner.add_child(layer)

	marks.edges = true
	marks.font = Look.PLAIN
	hint.font = Look.PLAIN
	for lbl in [clock_label, notice_label]:
		lbl.add_theme_font_override("font", Look.PLAIN)
		lbl.add_theme_color_override("font_color", Look.ink)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_letters(1.0)
	for node in [marks, hint, lesson_card, clock_label, notice_label]: hud_layer.add_child(node)

	touch.loc = loc
	touch.keys = keys
	touch_layer.add_child(touch)

	subtitle_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	subtitle_box.alignment = BoxContainer.ALIGNMENT_END
	sub_layer.add_child(subtitle_box)

	settings_page.settings = settings
	journal.closes = "journal"
	for scr in [choice, card, paper, journal, menu, settings_page]:
		screen_layer.add_child(scr)
		scr.loc = loc
		scr.keys = keys
		scr.visibility_changed.connect(_on_visibility_changed)

	var line = cfg.get("line")
	journal.line = line
	journal.people = cfg.get("journal_people", [])
	journal.papers = cfg.get("journal_papers", func() -> Array: return Journal.found(line))
	journal.lessons = cfg.get("journal_lessons", func() -> Array: return Journal.learnt(line))
	journal.moves = cfg.get("journal_moves", [])
	journal.card_prepare = cfg.get("card_prepare", Callable())
	var map_cfg: Dictionary = cfg.get("map", {})
	if not map_cfg.is_empty(): journal.map = map_cfg

	presenting = Presenting.new(cfg.get("queue", line), cfg.get("present_ways", {}), cfg.get("present_more", {}))
	_build_menu(manifest, keep, cfg)


static func default_keys() -> Array:
	return [
		{"id": "move", "keys": [KEY_W, KEY_A, KEY_S, KEY_D], "stick": "left",
			"pad": [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT],
			"says": "key.move", "group": "key.group.move", "in": ["play"], "touch": "move"},
		{"id": "look", "stick": "right", "says": "key.move", "group": "key.group.move", "in": ["play"], "touch": "look"},
		{"id": "run", "keys": [KEY_SHIFT], "pad": [JOY_BUTTON_LEFT_SHOULDER],
			"says": "key.run", "group": "key.group.move", "in": ["play"], "touch": "edge"},
		{"id": "use", "keys": [KEY_E], "pad": [JOY_BUTTON_A],
			"says": "key.use", "short": "key.use.short", "icon": "check", "group": "key.group.story",
			"in": ["play"], "hint": true, "touch": {"play": "main"}},
		{"id": "wait", "keys": [KEY_T], "pad": [JOY_BUTTON_Y],
			"says": "key.wait", "short": "key.wait.short", "icon": "rest", "group": "key.group.story",
			"in": ["play"], "touch": {"play": "near"}},
		{"id": "journal", "keys": [KEY_J], "pad": [JOY_BUTTON_X],
			"says": "key.journal", "short": "key.journal.short", "icon": "book", "group": "key.group.story",
			"in": ["play"], "touch": {"play": "top"}},
		{"id": "tips", "keys": [KEY_H], "pad": [JOY_BUTTON_BACK],
			"says": "key.tips", "group": "key.group.story", "in": ["play"]},
		{"id": "hurry", "keys": [KEY_SPACE], "pad": [JOY_BUTTON_A],
			"says": "key.hurry", "short": "key.hurry.short", "icon": "next", "group": "key.group.story",
			"in": ["scene"], "hint": true, "touch": {"scene": "main"}},
		{"id": "skip", "keys": [KEY_BACKSPACE], "pad": [JOY_BUTTON_B],
			"says": "key.skip", "short": "key.skip.short", "icon": "close", "group": "key.group.story",
			"in": ["scene"], "hint": true, "touch": {"scene": "top"}},
		{"id": "pause", "keys": [KEY_ESCAPE], "pad": [JOY_BUTTON_START], "locked": true,
			"says": "key.pause", "short": "", "icon": "pause", "group": "key.group.story",
			"hint": true, "touch": "top"},
	]


func say(what: Variant, vars := {}, caps := Callable()) -> String:
	if what is Callable: what = what.call()
	if what == null: return ""
	if what is Dictionary: return loc.pick(what, vars, caps) if loc else str(what.values()[0] if what else "")
	var key := str(what)
	var out := loc.t(key, vars, caps) if loc else key
	if out == key:
		if Words.WORDS.has(key): return Words.say(loc, key, vars, caps)
		if _extra_words.has(key):
			var raw_w: Variant = _extra_words[key]
			if raw_w is Dictionary:
				return loc.pick(raw_w, vars, caps) if loc else str(raw_w.get("en", raw_w.values()[0] if raw_w else "")).format(vars)
			return str(raw_w).format(vars)
		if DEFAULT_WORDS.has(key): return DEFAULT_WORDS[key].format(vars)
	return out


func notice(msg: String, seconds := 3.0) -> void:
	notice_label.text = msg
	_notice_left = seconds


func clear_subtitle(reset_key := true) -> void:
	if reset_key: _sub_key = ""
	for ch in subtitle_box.get_children(): ch.queue_free()


func clear_screens() -> void:
	if presenting: presenting.cancel()
	card.drop()
	if journal.paper: journal.paper.shut()
	if journal._card: journal._card.drop()
	journal.shut()
	paper.shut()
	choice.shut()
	settings_page.shut()
	if is_instance_valid(menu.asking): menu.asking.shut()
	menu.shut()
	var open_pile: Array = Screen._pile.duplicate()
	open_pile.reverse()
	for scr in open_pile:
		if is_instance_valid(scr) and scr.is_open() and _owner != null and _owner.is_ancestor_of(scr): scr.shut()
	clear_subtitle()


func sync_layers(started: bool, in_scene: bool) -> void:
	var blocked := Screen.any_open()
	hud_layer.visible = started and not blocked
	touch_layer.visible = started and not blocked
	sub_layer.visible = in_scene and not blocked
	if not started or blocked: touch.show_state("")


func sync_hud(dt: float, ctx: Dictionary) -> void:
	if not _notice_waits: _notice_left = maxf(0.0, _notice_left - dt)
	var started: bool = bool(ctx.get("started", false))
	var in_scene: bool = bool(ctx.get("in_scene", false))
	sync_layers(started, in_scene)
	var room: Vector2 = _owner.get_viewport().get_visible_rect().size
	var unit := Screen.point(touch, room)
	# The panels follow the size of letters that the player chose. Subtitles have their own.
	var letters := unit * Look.text_scale
	var safe := safe_area(room)
	var gap := 8.0 * unit
	_letters(letters)
	marks.unit = letters
	hint.unit = letters
	lesson_card.unit = letters
	lesson_card.width = safe.size.x / letters
	# First what stands under the fingers, for everything else keeps clear of it.
	var spot_row := {}
	if in_scene:
		touch.prompts = []
		touch.show_state("scene")
	else:
		spot_row = spots.hint(ctx.player_pos, bool(ctx.get("seated", false)), keys.cap, "use")
		var t_state := str(ctx.get("touch_state", "play"))
		var away: Array = []
		for a in ctx.get("away", []):
			if not away.has(str(a)): away.append(str(a))
		if ctx.has("can_wait") and not bool(ctx.get("can_wait", false)) and not away.has("wait"):
			away.append("wait")
		if spot_row.is_empty() and (t_state != "play" or bool(ctx.get("hide_empty_use", false))) and not away.has("use"):
			away.append("use")
		var avail_fn: Variant = ctx.get("action_available", Callable())
		var has_avail: bool = avail_fn is Callable and avail_fn.is_valid()
		for row in keys.rows:
			var rid := str(row.id)
			var states: Array = row.get("in", [])
			if not states.is_empty() and not states.has(t_state): continue
			var ok_act := true
			var when_fn: Variant = row.get("when")
			if when_fn is Callable and when_fn.is_valid():
				ok_act = bool(when_fn.call())
			if ok_act and has_avail:
				ok_act = bool(avail_fn.call(rid))
			if not ok_act and not away.has(rid):
				away.append(rid)
		var calls: Array = []
		for c in ctx.get("calls", []):
			if not calls.has(str(c)): calls.append(str(c))
		if not spot_row.is_empty():
			var spot_act := str(spot_row.get("action", "use"))
			if spot_act == "": spot_act = "use"
			if not calls.has(spot_act): calls.append(spot_act)
		var shows: Dictionary = ctx.get("shows", {})
		var now_cfg := {"calls": calls, "away": away}
		if not shows.is_empty(): now_cfg["shows"] = shows
		touch.prompts = []
		touch.show_state(t_state, now_cfg)
	var places: Array = touch.places()
	# The hour at the top left, or where the buttons of a left hand leave room.
	clock_label.visible = not in_scene
	clock_label.text = str(ctx.get("clock_text", ""))
	clock_label.reset_size()
	clock_label.position = _beside(Rect2(safe.position, clock_label.size), places, safe, gap)
	var taken: Array = places.duplicate()
	if clock_label.visible: taken.append(_rect_of(clock_label))
	# The strip of a new mission goes below all of that.
	card.keep_clear = taken
	var strip := card.strip()
	if strip.has_area(): taken.append(strip)
	notice_label.visible = _notice_left > 0.0 and not in_scene
	_notice_waits = false
	if in_scene:
		marks.show_marks(ctx.camera, [])
		lesson_card.visible = false
		touch.taken = [strip] if strip.has_area() else []
		var skip_word := say("hud.skip_again" if bool(ctx.get("asks_skip", false)) else "hud.skip")
		if keys.device == "touch":
			hint.show_rows([])
		else:
			hint.show_rows([[[keys.cap("hurry"), say("hud.hurry")], [keys.cap("skip"), skip_word]]])
			_fit_width(hint, letters, safe.size.x)
			hint.position = _beside(Rect2(Vector2((room.x - hint.size.x) * 0.5, safe.end.y - hint.size.y), hint.size), taken, safe, gap)
		# Whole on the picture, and not half on the bar below it.
		var more := [_rect_of(hint)] if hint.visible else []
		var bar: Rect2 = ctx.get("lower_bar", Rect2())
		if bar.has_area(): more.append(bar)
		_sync_subtitle(str(ctx.get("speaker", "")), str(ctx.get("words", "")), room, more)
		_place_notice(taken, safe, room, gap)
		return
	clear_subtitle()
	var rows := []
	if not spot_row.is_empty():
		rows.append([[spot_row.cap, say(spot_row.label, spot_row.get("vars", {}), keys.cap), 1.0]])
	if keys.device != "touch":
		var extra_hints: Array = ctx.get("hint_items", [])
		if not extra_hints.is_empty():
			rows.append(extra_hints)
		rows.append([[keys.cap("journal"), say("ui.journal"), 0.65], [keys.cap("pause"), say("key.pause"), 0.65]])
	hint.show_rows(rows)
	var lrow: Dictionary = ctx.get("lesson", {})
	# A tip may say it in other words to somebody who plays with their fingers, for a sentence about a key reads oddly with the name of a stick in it.
	var ltext := say(lrow.get("fingers", lrow.get("text", "")) if keys.device == "touch" else lrow.get("text", ""), {}, keys.cap) if not lrow.is_empty() else ""
	lesson_card.present(lrow, ltext, _tip_cap, keys.cap("use"), say("hud.hide_tips"))
	# One thing at a time at the upper edge: the strip of a new mission goes first, and the tip waits.
	if strip.has_area(): lesson_card.visible = false
	if lesson_card.visible:
		# Under the buttons at the top, at the right of a wide screen and in the middle of a narrow one.
		var wide := safe.size.x / unit >= 600.0
		var from := Vector2(safe.end.x - lesson_card.size.x if wide else safe.position.x + (safe.size.x - lesson_card.size.x) * 0.5, safe.position.y)
		lesson_card.position = _beside(Rect2(from, lesson_card.size), taken, safe, gap)
		taken.append(_rect_of(lesson_card))
	_fit_width(hint, letters, safe.size.x)
	if hint.visible:
		hint.position = _beside(Rect2(Vector2((room.x - hint.size.x) * 0.5, safe.end.y - hint.size.y), hint.size), taken, safe, gap)
		taken.append(_rect_of(hint))
	var pressed: Array = []
	if lesson_card.visible: pressed.append(_rect_of(lesson_card))
	if strip.has_area(): pressed.append(strip)
	touch.taken = pressed
	_place_notice(taken, safe, room, gap)
	# In a very small window there is room for a tip or a notice. The notice is soon gone, so the tip makes way for it.
	if _notice_waits and lesson_card.visible:
		lesson_card.visible = false
		taken.erase(_rect_of(lesson_card))
		touch.taken = []
		notice_label.visible = true
		_place_notice(taken, safe, room, gap)
	if notice_label.visible: taken.append(_rect_of(notice_label))
	marks.taken = taken
	marks.inside = safe
	marks.show_marks(ctx.camera, ctx.get("goal_marks", []))


## What a notch, a rounded corner and the bar of the system leave of the window, less a margin of 12 points: where the panels stand.
func safe_area(room: Vector2) -> Rect2:
	var cut := Screen.cut_off(touch, room)
	var margin := 12.0 * Screen.point(touch, room)
	return Rect2(Vector2.ZERO, room).grow_individual(-maxf(cut.x, margin), -maxf(cut.y, margin), -maxf(cut.z, margin), -maxf(cut.w, margin))


## Everything that the story shows over the game now, as [name, Rect2 in pixels, whether it can be pressed], for a check that nothing lies outside or over another.
func laid_out() -> Array:
	var out := []
	for pair in [["clock", clock_label], ["notice", notice_label], ["keys", hint], ["tip", lesson_card]]:
		if pair[1].is_visible_in_tree(): out.append([pair[0], _rect_of(pair[1]), pair[0] == "tip"])
	if card.strip().has_area(): out.append(["strip", card.strip(), true])
	if touch.is_visible_in_tree():
		for b in touch.buttons: if touch.places().has(b.rect): out.append(["touch " + b.id, b.rect, true])
	for panel in subtitle_box.get_children(): if panel is Control and panel.is_visible_in_tree(): out.append(["subtitle", panel.get_global_rect(), false])
	return out


# A finger taps the tip itself to hide it, so it is told no key for that.
func _tip_cap(id: String) -> String: return "" if id == "tips" and keys.device == "touch" else keys.cap(id)


static func _rect_of(node: Control) -> Rect2: return Rect2(node.position, node.size)


# The nearest place to `one` that is inside `room` and touches nothing of `others`.
# The answer is kept, for from one picture to the next nothing moves and the search costs more than all the rest.
func _beside(one: Rect2, others: Array, room: Rect2, gap: float) -> Vector2:
	var key := [one, others, room, gap]
	if _found.has(key): return _found[key]
	var grown := others.map(func(r: Rect2) -> Rect2: return r.grow(gap * 0.5))
	if _found.size() > 31: _found.clear()
	var at := Marks.beside(one, grown, room)
	_found[[one, others.duplicate(), room, gap]] = at
	return at


# A legend that is wider than the room gets smaller letters, down to 11 points.
static func _fit_width(legend: Legend, letters: float, room: float) -> void:
	legend.unit = letters
	if legend.size.x <= room: return
	legend.unit = maxf(letters * Screen.SMALLEST / float(legend.text_size), letters * room / legend.size.x)
	# Still too wide, in a small window or with large letters: each key has a row of its own.
	if legend.size.x <= room + 0.5: return
	var rows := []
	for row in legend.rows: for item in row: rows.append([item])
	legend.show_rows(rows)
	legend.unit = letters
	if legend.size.x > room: legend.unit = maxf(letters / Look.text_scale * Screen.SMALLEST / float(legend.text_size), letters * room / legend.size.x)


func _place_notice(taken: Array, safe: Rect2, room: Vector2, gap: float) -> void:
	_notice_waits = false
	if not notice_label.visible: return
	# One line where it fits, several lines in a narrow window. It always wraps, and is as wide as its words or the room.
	notice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var font := notice_label.get_theme_font("font")
	var wide := minf(safe.size.x, ceilf(font.get_string_size(notice_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, notice_label.get_theme_font_size("font_size")).x) + notice_label.get_theme_stylebox("normal").get_minimum_size().x + 2.0)
	notice_label.custom_minimum_size = Vector2(wide, 0.0)
	notice_label.size = Vector2(wide, notice_label.size.y)
	notice_label.size = Vector2(wide, notice_label.get_minimum_size().y)
	notice_label.position = _beside(Rect2(Vector2((room.x - notice_label.size.x) * 0.5, room.y * 0.22), notice_label.size), taken, safe, gap * 2.0)
	# Where nothing is left for it, it waits until there is, and its time with it.
	var at := _rect_of(notice_label)
	_notice_waits = not safe.grow(1.0).encloses(at) or taken.any(func(r: Rect2) -> bool: return r.intersects(at))
	notice_label.visible = not _notice_waits


# Letters of the clock and the notices, in pixels, when they change.
func _letters(letters: float) -> void:
	var size := maxi(1, roundi(16.0 * letters))
	for lbl in [clock_label, notice_label]:
		if lbl.has_theme_font_size_override("font_size") and lbl.get_theme_font_size("font_size") == size: continue
		lbl.add_theme_font_size_override("font_size", size)
		# On the plate of the other panels, for an outline alone is lost on a bright sky.
		lbl.add_theme_stylebox_override("normal", Look.padded(Look.plate, 9.0 * letters, 10.0 * letters, 5.0 * letters))


func eval_card_rows(raw_rows: Array, line, regard) -> Array:
	var out := []
	for row in raw_rows:
		if not row is Array or row.size() < 2: continue
		var val: Variant = row[1]
		if val is Dictionary:
			if val.has("standing"):
				var who := str(val.standing)
				var prefix := str(val.get("prefix", "standing."))
				val = func() -> String:
					return say(prefix + str(regard.person(who).step_id())) if regard else ""
			elif val.has("first"):
				var branches: Array = val.first.duplicate(true)
				var fallback: Variant = val.get("else", "")
				val = func() -> String:
					for item in branches:
						if item is Array and item.size() >= 2 and line != null:
							var conds: Array = item[0] if item[0] is Array else [item[0]]
							if line.holds(conds): return say(item[1])
					return say(fallback)
		out.append([row[0], val])
	return out


func dispose() -> void:
	clear_screens()
	if presenting:
		presenting.dispose()
	presenting = null
	settings = null


func _sync_subtitle(speaker: String, words: String, room: Vector2, more := []) -> void:
	if not bool(settings.of("subtitles")) or words == "":
		clear_subtitle()
		return
	var who_name := say(speaker) if speaker != "" else ""
	var text := "%s: %s" % [who_name, words] if who_name != "" else words
	# Smaller in a very small window, so that the face stays in sight, and never under 11 points.
	var unit := Screen.point(touch, room)
	unit *= maxf(Screen.compact(room / unit), Screen.SMALLEST / (21.0 * float(settings.of("subtitle_size"))))
	var area := subtitle_area(room, more)
	var key := "%s|%s|%s|%s|%s" % [text, settings.of("subtitle_size"), settings.of("subtitle_ground"), area, unit]
	if key == _sub_key: return
	_sub_key = key
	clear_subtitle(false)
	subtitle_box.position = area.position
	subtitle_box.size = area.size
	var size := float(settings.of("subtitle_size"))
	var panel := Look.subtitle(text, unit, size, float(settings.of("subtitle_ground")))
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	# As wide as the words, and no wider than the room: they break into lines there, inside their box.
	var one_line := Look.inter(600).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(21 * unit * size)).x + panel.get_theme_stylebox("panel").get_minimum_size().x + 2.0
	var wide := minf(area.size.x, ceilf(one_line))
	if one_line > wide:
		# Lines of about the same length, and never one word alone on the last: as narrow as it gets without another line.
		var face := Look.inter(600)
		var letters := roundi(21 * unit * size)
		var around := panel.get_theme_stylebox("panel").get_minimum_size().x + 2.0
		var high := face.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, wide - around, letters).y
		while wide > area.size.x * 0.5 and face.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, wide * 0.97 - around, letters).y <= high: wide *= 0.97
	panel.custom_minimum_size.x = ceilf(wide)
	subtitle_box.add_child(panel)


## Where subtitles stand, in pixels: at the bottom of what the notch leaves, above the buttons of the fingers or between them where that leaves room for a line. `more` is what else stands there.
func subtitle_area(room: Vector2, more := []) -> Rect2:
	var unit := Screen.point(touch, room)
	var safe := safe_area(room)
	var gap := 10.0 * unit
	var wide := minf(840.0 * unit, safe.size.x)
	var fingers: Array = touch.places().filter(func(r: Rect2) -> bool: return r.end.y > room.y * 0.5)
	var left := (room.x - wide) * 0.5
	var right := left + wide
	var lowest := func(from: float, to: float) -> float:
		var out := safe.end.y
		for r: Rect2 in fingers + more: if r.end.y > room.y * 0.5 and r.position.x < to and r.end.x > from: out = minf(out, r.position.y - gap)
		return out
	var bottom: float = lowest.call(left, right)
	if bottom < safe.end.y and not fingers.is_empty():
		var from := safe.position.x
		var to := safe.end.x
		for r: Rect2 in fingers:
			if r.get_center().x < room.x * 0.5: from = maxf(from, r.end.x + gap)
			else: to = minf(to, r.position.x - gap)
		var middle := (from + to) * 0.5
		var across := minf(wide, to - from)
		if across >= minf(wide, 360.0 * unit) and lowest.call(middle - across * 0.5, middle + across * 0.5) > bottom:
			left = middle - across * 0.5
			right = middle + across * 0.5
			bottom = lowest.call(left, right)
	var top := safe.position.y + safe.size.y * 0.3
	return Rect2(left, top, right - left, maxf(0.0, bottom - top))


func _on_visibility_changed() -> void:
	if _sync_fn.is_valid(): _sync_fn.call()


func _build_menu(manifest: Dictionary, keep, cfg: Dictionary) -> void:
	menu.title = manifest.get("title", "game.title")
	menu.line = manifest.get("subtitle", "game.subtitle")
	var slots: Array = cfg.get("slots", ["auto", "1", "2", "3"])
	var fallback_stop := str(manifest.get("title", "game.title"))
	var slot_info := func(d: Dictionary) -> Dictionary:
		return {"says": str(d.get("stop_name", fallback_stop)), "note": str(d.get("clock_text", ""))}
	var can_save_fn: Callable = cfg.get("can_save", func() -> bool: return true)
	var started_fn: Callable = cfg.get("is_started", func() -> bool: return false)
	var credits_parts: Array = manifest.get("credits", [{"head": "hud.credits_head", "text": "hud.credits_body"}])
	var pages := {
		"title": {"rows": [
			{"id": "continue", "on": func() -> bool: return keep != null and keep.has("auto")},
			"new",
			{"id": "load", "on": func() -> bool: return keep != null and not keep.all(slots).is_empty()},
			"settings",
			"credits",
			"quit",
		]},
		"pause": {"rows": [
			"resume",
			{"id": "journal", "says": "ui.journal"},
			{"id": "save", "shut": func() -> Variant: return "" if can_save_fn.call() else "hud.cant_save"},
			"load",
			"settings",
			{"id": "to_title", "loses": started_fn},
			"quit",
		]},
		"journal": {"screen": journal},
		"save": {"slots": slots, "keep": keep, "writes": true, "own": ["auto"], "tells": slot_info},
		"load": {"slots": slots, "keep": keep, "tells": slot_info},
		"settings": {"screen": settings_page},
		"credits": {"parts": credits_parts},
	}
	var extra_pages: Dictionary = cfg.get("extra_menu_pages", {})
	for pid in extra_pages: pages[pid] = extra_pages[pid]
	var customize_fn: Callable = cfg.get("customize_menu", Callable())
	if customize_fn.is_valid(): customize_fn.call(pages)
	menu.pages = pages


static func _pick_default_word(raw: Variant, lang: String) -> String:
	if raw is Dictionary:
		if raw.has(lang): return str(raw[lang])
		if raw.has("en"): return str(raw["en"])
		return str(raw.values()[0]) if not raw.is_empty() else ""
	return str(raw)


static func _make_loc(manifest: Dictionary, data_root: String, key_ids := {}, extra_words := {}) -> Loc:
	var langs: Array = []
	for l in manifest.get("languages", []):
		if l is String and l != "": langs.append(l)
	if langs.is_empty(): langs = ["en"]
	var vars_set := {}
	for v in STANDARD_VARS: vars_set[v] = true
	for v in manifest.get("placeholders", []):
		var pname := str(v)
		if not key_ids.has(pname): vars_set[pname] = true
	var tables_cfg: Variant = {}
	var files: Variant = manifest.get("files", {})
	var texts_spec: Variant = files.get("texts") if files is Dictionary else null
	if texts_spec is Dictionary:
		var loaded := {}
		for lang in langs:
			var rel := str(texts_spec.get(lang, ""))
			if rel == "": continue
			var path := rel if rel.begins_with("res://") or rel.begins_with("/") else data_root.path_join(rel)
			if FileAccess.file_exists(path):
				var got: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
				if got is Dictionary: loaded[lang] = got
		tables_cfg = loaded
	elif texts_spec is String and texts_spec != "":
		tables_cfg = texts_spec if texts_spec.begins_with("res://") or texts_spec.begins_with("/") else data_root.path_join(texts_spec)
	var loc_cfg := {
		"languages": langs,
		"tables": tables_cfg,
		"variables": vars_set.keys(),
		"saving": manifest.get("saving_messages", {"Could not save": "hud.save_failed"}),
	}
	for opt in ["money", "grouping", "caps", "default_name", "name_pattern"]:
		if manifest.has(opt): loc_cfg[opt] = manifest[opt]
	var out := Loc.new(loc_cfg)
	# Merge built-in story and enabled-mechanic defaults underneath each language table
	# so Touch, SettingsScreen and HUD never show raw keys while game tables still win.
	for lang in out.languages:
		var code := str(lang)
		var tbl: Dictionary = out._ui.get(code, {})
		for dk in DEFAULT_WORDS:
			if not tbl.has(dk): tbl[dk] = DEFAULT_WORDS[dk]
		for ek in extra_words:
			if not tbl.has(ek): tbl[ek] = _pick_default_word(extra_words[ek], code)
		out._ui[code] = tbl
	return out


static func _language_names(manifest: Dictionary, langs: Array) -> Dictionary:
	var out := {}
	var given: Variant = manifest.get("language_names", {})
	for l in langs:
		var code := str(l)
		out[code] = str(given.get(code, code)) if given is Dictionary else code
	return out
