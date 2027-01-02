extends "screen.gd"
## The book that a player opens during a story: what to do now and what came of the rest, people, papers, a map and lessons. It reads what the game knows and decides nothing.
##
##   journal.line = line                                          # journey/line.gd, before its first tick
##   journal.people = func(): return [{"id": "ines", "name": "ines.name", "note": "ines.trade", "picture": photo, "stands": "ines.trusts", "knows": ["ines.1", {"text": "ines.2", "when": ["fact storm"]}]}]
##   journal.papers = func(): return Journal.found(line)          # or [what paper.gd holds, with a "note"]
##   journal.lessons = func(): return Journal.learnt(line)        # or [{"id", "title", "text", "action"}]
##   journal.map = {"ground": what chart.gd shows, "at": func(): return {"at": Vector2(x, z), "yaw": yaw}, "pins": [{"id", "at", "letter", "says", "note", "colour"}], "credit": "..."}
##   journal.moves = func(): return Journal.taken(all_moves, known, {"title": "name", "text": "how", "group": "school"})      # lists of the game's own, whoever keeps them
##   journal.asks = func(when): return story.holds(when)         # the conditions in `when`, for a game without a line
##   journal.open()                                               # or open("papers", "letter")
##   journal.closed.connect(func(): save.journal = journal.snapshot())
##
## People, papers, lessons and pins are an Array or a Callable that is asked on opening. Each has an id and may have `when`, conditions as in line.gd without which it is not there. A section
## that is not handed over or has nothing in it yet has no tab, and a book with nothing at all says so once.
## Moves are what somebody can do with their hands: {"id", "title", "text", "note", "group", "actions": ids of keys.gd or caps in words, one after another, "shut": why not yet}. Rows of any section but the
## missions may have a `group`, a line over the first of each. `new` of a row, true or false, says whether it is new where the game itself keeps what was looked at, and `seen` tells it what was.
## Of a stop it reads `name` and `note`, of a step `text` and `help`, and only what has begun. What is new since it was last seen has a mark, which goes once one has looked and gone on.

const LongList := preload("long_list.gd")
const Chart := preload("chart.gd")
const Paper := preload("paper.gd")
const StoryCard := preload("story_card.gd")
const Leaf := preload("leaf.gd")
const SECTIONS := ["missions", "people", "papers", "map", "moves", "lessons"]
const ICONS := {"missions": "arrive", "people": "person", "papers": "text", "map": "map", "moves": "fist", "lessons": "book"}

## Somebody has looked at this for the first time, or since it has changed. A paper counts once it is read.
signal seen(section: String, id: String)

## Missions, and the conditions in `when`. Without one there is no such section.
var line: set = _with_line
var people = []
var papers = []
var lessons = []
var moves = []
## Whether conditions in `when` hold: func(when: Array) -> bool. Without it the line is asked.
var asks := Callable()
## {} for none. Besides what stands above: `zoom` in points for a metre, `day` false for a dark one.
var map := {}
## For the words of all sections, such as the name of the player.
var vars := {}
## The row of the game's keys.gd that opens this, so that the same key closes it again.
var closes := ""
## What a paper is read with. It tells `put_away(id)`, as anywhere.
var paper := Paper.new()
## Optional func(data: Dictionary) -> Dictionary to resolve dynamic rows before showing a mission card.
var card_prepare := Callable()

var _card := StoryCard.new()
var _section := ""
# One thing fills the sheet, where there is no room for the list beside it.
var _deep := false
var _narrow := false
# Rows too short for a word beside the name.
var _slim := false
# section -> the id of what is shown or was shown last
var _chosen := {}
# section -> what it has, as {"id", "raw", "stamp"} and for missions {"state", "steps"}, and {"head"} between them
var _all := {}
# section -> id -> the stamp of what somebody has looked at
var _seen := {}
# stop -> step -> true, for what really began. line.gd counts every step of an ended stop as done, also a way that nobody went.
var _told := {}
# What is on show keeps its mark until one goes on: "section/id" -> true. On the map that is every pin.
var _still_new := {}
var _list: LongList
# Pixels across within the plate.
var _inner := 0.0
var _pane: Control
var _detail: ScrollContainer
# A page that has just been opened, where one begins to read.
var _begins := false
var _foot: Control
var _tabs := {}
var _by_hand := false
var _went := 0
var _was_at := 0
var _slid := false
# Which list it was before it was built anew, and how high its rows were.
var _heights := []
# What the game knows is asked on opening and after `refresh`, and not for every other page.
var _ask_again := false
var _chart: Chart
var _table: Control
var _caption: Label
var _pin := -1
var _lean := Vector2.ZERO
var _fingers := {}
var _pulled := {}


func _init() -> void:
	super()
	Look.icons.get_or_add("person", "M8 7.5a4 4 0 1 0 8 0 4 4 0 1 0-8 0 M4 21q0-7 8-7t8 7")
	Look.icons.get_or_add("fist", "M6 11V8a2 2 0 0 1 4 0V6.5a2 2 0 0 1 4 0V8a2 2 0 0 1 4 0v6a6 6 0 0 1-6 6h-1a6 6 0 0 1-6-6v-2a2 2 0 0 1 2-2h4v3H9 M10 8v3 M14 8v3")
	Look.icons.get_or_add("target", "M6 12a6 6 0 1 0 12 0 6 6 0 1 0-12 0 M12 2v4 M12 18v4 M2 12h4 M18 12h4")


func _notification(what: int) -> void:
	if what != NOTIFICATION_PREDELETE: return
	for one in [paper, _card, _chart]:
		if not is_instance_valid(one): continue
		if one.is_inside_tree(): one.queue_free()
		else: one.free()


# --- what a game calls

## Opens where one was last, or at a section, or at one thing in it.
func open(section := "", id := "") -> void:
	_away = false
	_deep = false
	_read_all()
	if section: _section = section
	if not _has(_section): _section = _first_section()
	if id and _has(_section) and _index(_section, id) >= 0:
		_chosen[_section] = id
		_deep = true
	elif _has(_section): _choose_first()
	_at = ""
	_ask_again = false
	raise()


## Asks the game again, with the next picture. For a game that goes on behind it.
func refresh() -> void:
	_ask_again = true
	super()


## How many things are new, for a mark on the button that opens this. It asks everything that was handed over, so not in every picture.
func news() -> int:
	if not is_open(): _read_all()
	var out := 0
	for section in _all: out += _news_of(section)
	return out


## As if everything had been looked at. For a save from before the game had a journal.
func see_all() -> void:
	_read_all()
	for section in _all: for one in _all[section]: if one.has("id"): _see(section, one)
	_still_new = {}
	refresh()


## Plain values for the game's own save.
func snapshot() -> Dictionary: return {"seen": _seen.duplicate(true), "told": _told.duplicate(true)}


## After `line.restore`. What the game no longer knows is kept and does no harm, and anything else that makes no sense is left out.
func restore(data: Dictionary) -> void:
	_seen = {}
	_told = {}
	var seen = data.get("seen")
	if seen is Dictionary:
		for section in seen:
			if not seen[section] is Dictionary: continue
			_seen[str(section)] = {}
			for id in seen[section]: if seen[section][id] is float or seen[section][id] is int: _seen[str(section)][str(id)] = int(seen[section][id])
	var told = data.get("told")
	if told is Dictionary:
		for stop in told:
			if not told[stop] is Dictionary: continue
			_told[str(stop)] = {}
			for step in told[stop]: _told[str(stop)][str(step)] = true
	_chosen = {}
	_still_new = {}
	refresh()


## The papers that a line.gd has shown: its beats of the kind `paper`, in the order in which they were put away, each with what paper.gd needs as its `data`.
static func found(from) -> Array:
	var out := _beats(from, "paper")
	return out.map(func(beat): return {"id": str(beat.get("id", ""))}.merged(beat.get("data", {}), true))


## The lessons that a line.gd knows to be learnt.
static func learnt(from) -> Array: return from.lessons.filter(func(one): return from.knows_lesson(one.id))


## Rows out of two lists of a game's own: `all` of them, each with an "id", and `have`, which of them the player has, as a Dictionary or an Array of ids. They come in the order in which they were got,
## with every field that they had. `named` gives fields the names that are wanted here: {"title": "name"}, or {"pages": func(row): return pages_of(row)}.
## `others`: also those that one does not have, after the rest, with this as their `shut`.
static func taken(all: Array, have, named := {}, others = null) -> Array:
	var by := {}
	for row in all: by[str(row.id)] = row
	var ids: Array = have.keys().filter(func(id): return have[id]) if have is Dictionary else have
	var out := []
	var dress := func(row: Dictionary) -> Dictionary:
		var made := row.duplicate()
		for to in named: made[to] = named[to].call(row) if named[to] is Callable else row.get(named[to])
		return made
	for id in ids: if by.has(str(id)): out.append(dress.call(by[str(id)]))
	if others != null: for row in all: if not ids.any(func(id): return str(id) == str(row.id)): out.append(dress.call(row).merged({"shut": others}))
	return out


# --- what there is

static func _beats(from, kind: String, of := "") -> Array:
	var out := []
	for stop in from.stops:
		if of and stop.id != of: continue
		for beat in stop.get("beats", []): if beat is Dictionary and beat.get("kind") == kind and from.has_finished(_token(beat)): out.append(beat)
	var order: Array = from._finished_tokens.keys()
	out.sort_custom(func(a, b): return order.find(_token(a)) < order.find(_token(b)))
	return out


static func _token(beat: Dictionary) -> String: return str(beat.get("token", "%s:%s" % [beat.get("kind", ""), beat.get("id", "")]))


func _with_line(to) -> void:
	for pair in [["step_entered", _tell], ["step_done", _tell], ["step_lost", _tell], ["stop_done", _ended]]:
		if line and line.is_connected(pair[0], pair[1]): line.disconnect(pair[0], pair[1])
		if to: to.connect(pair[0], pair[1])
	line = to
	refresh()


func _tell(stop: Dictionary, step: Dictionary) -> void:
	var its: Dictionary = _told.get_or_add(stop.id, {})
	its[str(step.id)] = true
	# While a stop goes on its steps end one by one, so those that ended before anybody listened were real too.
	if not line.is_stop_done(stop.id): for one in stop.steps: if line.done_steps.has("%s/%s" % [stop.id, one.id]): its[str(one.id)] = true


# Only a stop with a way that nobody went has to be remembered.
func _ended(stop: Dictionary) -> void:
	var its: Dictionary = _told.get_or_add(stop.id, {})
	if stop.steps.all(func(one): return its.has(str(one.get("id", "")))): _told.erase(stop.id)


func _holds(what) -> bool:
	var when = what.get("when", []) if what is Dictionary else []
	if not when: return true
	var asked: Array = when if when is Array else [when]
	return asks.call(asked) if asks.is_valid() else line != null and line.holds(asked)


static func _asked(what) -> Variant: return what.call() if what is Callable else what


func _read_all() -> void:
	_all = {}
	if line: _all.missions = _missions()
	for pair in [["people", people], ["papers", papers], ["moves", moves], ["lessons", lessons], ["map", map.get("pins", [])]]:
		var rows := []
		var given = _asked(pair[1])
		for raw in given if given is Array else []:
			if not raw is Dictionary or not raw.has("id") or not _holds(raw): continue
			rows.append({"id": str(raw.id), "raw": raw, "stamp": _stamp(raw)})
		_all[pair[0]] = rows if pair[0] == "map" else _grouped(rows)


# A line over the first of each group, and those of one group together, in the order in which the groups come.
static func _grouped(rows: Array) -> Array:
	if not rows.any(func(one): return one.raw.get("group")): return rows
	var groups := {}
	for one in rows: groups.get_or_add(one.raw.get("group", ""), []).append(one)
	var out := []
	for group in groups:
		if group: out.append({"head": group})
		out.append_array(groups[group])
	return out


# What can change about something, as one number. Pictures and how somebody stands to the player are no news.
func _stamp(raw: Dictionary) -> int:
	var parts := [raw.get("text"), raw.get("note")]
	if raw.has("shut"): parts.append(raw.shut)
	for fact in raw.get("knows", []): if _holds(fact): parts.append(fact.get("text", fact) if fact is Dictionary else fact)
	return str(parts.map(func(part): return "" if part is Callable else part)).hash()


## The stops that have begun, as {"id", "raw", "state", "steps": [[step, "open", "done" or "lost"]]}: now, open, left, and then done and lost with the last one first.
func _missions() -> Array:
	var groups := {"now": [], "open": [], "left": [], "done": []}
	var current: String = line.current_stop().get("id", "")
	for stop in line.stops:
		var over: bool = line.is_stop_done(stop.id)
		if not over and not line.is_stop_started(stop.id): continue
		var steps := _steps(stop, over)
		var state := "open"
		if over: state = "lost" if steps and steps.back()[1] == "lost" else "done"
		elif line.left_open(stop.id): state = "left"
		elif stop.id == current: state = "now"
		groups["done" if over else state].append({"id": stop.id, "raw": stop, "state": state, "steps": steps, "stamp": str([over, steps.map(func(row): return [row[0].id, row[1]])]).hash()})
	var order := {}
	for id in line.done_stops: order[id] = order.size()
	groups.done.sort_custom(func(a, b): return order.get(a.id, 0) > order.get(b.id, 0))
	var out := []
	for group in groups:
		if not groups[group]: continue
		out.append({"head": "ui.journal." + group})
		out.append_array(groups[group])
	return out


func _steps(stop: Dictionary, over: bool) -> Array:
	var out := []
	var told = _told.get(stop.id)
	for step in stop.steps:
		if not step is Dictionary or not step.has("id"): continue
		var key := "%s/%s" % [stop.id, step.id]
		# Nobody has heard how this one went. Then a way that is not open is taken for one that never was.
		var real: bool = told.has(str(step.id)) if told != null else step.get("playable", true) and line.holds(step.get("requires", []))
		if line.lost_steps.has(key): out.append([step, "lost"])
		elif line.done_steps.has(key):
			if real or not over: out.append([step, "done"])
		elif not over and (key == line._entered_key or told != null and real) and step in line.active_steps(stop.id): out.append([step, "open"])
	return out


func _has(section: String) -> bool:
	return not _all.get(section, []).is_empty() or section == "map" and not map.is_empty()


func _first_section() -> String:
	for section in SECTIONS: if _has(section): return section
	return ""


func _index(section: String, id: String) -> int:
	var rows: Array = _all.get(section, [])
	for i in rows.size(): if rows[i].get("id") == id: return i
	return -1


func _entry() -> Dictionary:
	var i := _index(_section, _chosen.get(_section, ""))
	return _all[_section][i] if i >= 0 else {}


func _is_new(one: Dictionary, section: String) -> bool:
	if not one.has("id"): return false
	# What the game keeps itself is right, until somebody has looked at it here.
	if one.raw.has("new") and not _seen.get(section, {}).has(one.id): return one.raw.new
	return _seen.get(section, {}).get(one.id) != one.stamp


func _shows_new(one: Dictionary, section: String) -> bool: return one.has("id") and (_still_new.has(section + "/" + one.id) or _is_new(one, section))


func _news_of(section: String) -> int: return _all.get(section, []).filter(_is_new.bind(section)).size()


# As many as have a mark in the list.
func _marked(section: String) -> int: return _all.get(section, []).filter(_shows_new.bind(section)).size()


func _see(section: String, one: Dictionary) -> void:
	var fresh := _is_new(one, section)
	if fresh: _still_new[section + "/" + one.id] = true
	_seen.get_or_add(section, {})[one.id] = one.stamp
	if fresh: seen.emit(section, one.id)


# What to do now. Elsewhere what is new, and otherwise what one looked at last.
func _choose_first() -> void:
	var rows: Array = _all.get(_section, []).filter(func(one): return one.has("id"))
	if _section == "map" or rows.is_empty(): return
	if _section == "missions" and rows[0].state == "now":
		_chosen[_section] = rows[0].id
		return
	for one in rows:
		if not _is_new(one, _section): continue
		_chosen[_section] = one.id
		return
	if _index(_section, _chosen.get(_section, "")) < 0: _chosen[_section] = rows[0].id


# --- moving about in it

func show_section(to: String, id := "") -> void:
	if not _has(to): return
	_section = to
	_deep = id != ""
	_still_new = {}
	if id: _chosen[to] = id
	else: _choose_first()
	_at = ""
	_renew()


func _turn(by: int) -> void:
	var there := SECTIONS.filter(_has)
	if there.size() > 1: show_section(there[posmod(there.find(_section) + by, there.size())])


# Shows it beside the list, without building the list again.
func _choose(id: String) -> void:
	if _chosen.get(_section) == id: return
	var before := _index(_section, _chosen.get(_section, ""))
	_chosen[_section] = id
	if _section != "map": _still_new = {}
	if _section == "map":
		_pin = _index("map", id)
		_centre()
	elif not _narrow: _fill_pane()
	for i in [before, _index(_section, id)]: if _list and _list.row(i): _dress(_list.row(i), _all[_section][i])
	_count()


func _press(one: Dictionary) -> void:
	var again: bool = _chosen.get(_section) == one.id and not _narrow
	_choose(one.id)
	if _section == "papers": _read(one)
	elif _section == "map": pass
	elif _narrow:
		_deep = true
		_at = ""
		_renew()
	elif again and not _by_hand: _into_pane()


func _read(one: Dictionary) -> void:
	_see("papers", one)
	lay_over(paper, func() -> void: paper.hold({"vars": vars, "at_once": true}.merged(one.raw, true)))


func _into_pane() -> void:
	if _detail and _detail.focus_mode != FOCUS_NONE: _detail.grab_focus()
	elif _foot and _foot.get_child_count(): _foot.get_child(0).grab_focus()


func _into_list() -> void:
	var i := _index(_section, _chosen.get(_section, ""))
	if _list and i >= 0: _list.reach(i).grab_focus()


func _back() -> void:
	if _deep and _narrow:
		_deep = false
		_still_new = {}
		_at = "row." + str(_chosen.get(_section, ""))
		_renew()
	else: shut()


func shut() -> void:
	_still_new = {}
	super()


func _focus_went(to: Control) -> void:
	super(to)
	# Somebody who scrolls by hand is not pulled back to where the light was.
	if not _by_hand: _went = Engine.get_process_frames()
	_only_reader = to == _detail and _detail != null
	if not is_on_top() or not _list: return
	var i := _list.number(to)
	if i < 0: return
	if not _by_hand and not _narrow and _all[_section][i].has("id"): _choose(_all[_section][i].id)
	# The name of a group comes into sight with the first row under it.
	if i > 0 and _all[_section][i - 1].has("head"): _show_head.call_deferred(i - 1)


func _show_head(i: int) -> void:
	if not is_instance_valid(_list) or not _list.row(i) or not _list.row(i + 1): return
	var window: ScrollContainer = _list.get_parent()
	if _list.row(i).size.y + _list.row(i + 1).size.y + _list.gap <= window.size.y and window.scroll_vertical > _list.row(i).position.y: window.scroll_vertical = floori(_list.row(i).position.y)


func _take(event: InputEvent) -> bool:
	if event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag: _by_hand = true
	elif event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion: _by_hand = false
	if closes and event.is_pressed():
		for row in keys.rows:
			if row.id != closes or keys.pressed(event, row["in"][0] if row["in"] else "") != closes: continue
			shut()
			return true
	if _section == "map" and _table and _take_map(event): return true
	var by := 0
	if event is InputEventJoypadButton and event.pressed: by = int(event.button_index == JOY_BUTTON_RIGHT_SHOULDER) - int(event.button_index == JOY_BUTTON_LEFT_SHOULDER)
	elif event is InputEventKey and event.pressed:
		by = int(event.keycode == KEY_PAGEDOWN) - int(event.keycode == KEY_PAGEUP)
		if _list and event.keycode in [KEY_HOME, KEY_END] and _all[_section]:
			var rows: Array = _all[_section]
			var to := 0 if event.keycode == KEY_HOME else rows.size() - 1
			if rows[to].has("head"): to += 1
			_list.reach(to).grab_focus()
			return true
	if by:
		_turn(by)
		return true
	return _step_over(event)


# Between the list and what is beside it, which are too unlike in size for an arrow to find its way by itself.
func _step_over(event: InputEvent) -> bool:
	var on := get_viewport().gui_get_focus_owner()
	if on == null or not is_ancestor_of(on): return false
	if _list and not _narrow and _list.number(on) >= 0 and event.is_action_pressed("ui_right"):
		_into_pane()
		return true
	var first_of_foot: bool = _foot != null and _foot.get_child_count() > 0 and on == _foot.get_child(0)
	if (on == _detail or first_of_foot) and not _narrow and event.is_action_pressed("ui_left"):
		_into_list()
		return true
	if on != _detail or _detail == null: return false
	var bar := _detail.get_v_scroll_bar()
	if event.is_action_pressed("ui_down", true) and _detail.scroll_vertical >= bar.max_value - bar.page - 1.0:
		if _foot.get_child_count(): _foot.get_child(0).grab_focus()
		return true
	if event.is_action_pressed("ui_up", true) and _detail.scroll_vertical <= 0:
		var up: Control = part("back") if _narrow else _tabs.get(_section)
		if up: up.grab_focus()
		return true
	return false


func _process(dt: float) -> void:
	super(dt)
	if not is_on_top(): return
	# Long words can be walked through, short ones need no stop on the way.
	if is_instance_valid(_detail):
		var long: bool = _detail.get_child(0).get_combined_minimum_size().y > _detail.size.y + 1.0
		var mode := FOCUS_ALL if long else FOCUS_NONE
		if _detail.focus_mode != mode and not _detail.has_focus(): _detail.focus_mode = mode
		if long and _begins: _detail.grab_focus()
		_begins = false
		# The stick for reading moves what there is to read, and otherwise the list.
		_reader = _detail if long or not is_instance_valid(_list) else _list.get_parent()
	if not is_instance_valid(_list): return
	# Whoever scrolls takes the light along.
	var window: ScrollContainer = _list.get_parent()
	if window.scroll_vertical != _was_at: _slid = true
	_was_at = window.scroll_vertical
	if not _slid and Engine.get_process_frames() - _went > 4: return
	var on := get_viewport().gui_get_focus_owner()
	var i := _list.number(on) if on and _list.is_ancestor_of(on) else -1
	if Engine.get_process_frames() - _went <= 4:
		# The rows on the way to it turn out higher than they were taken for, and push it away.
		if i >= 0 and not _list.in_sight(on): window.ensure_control_visible(on)
		return
	_slid = false
	if i < 0 or _list.in_sight(on): return
	var to := _list.nearest(i)
	if to == null: return
	var was := _by_hand
	# The light only follows. What is shown beside the list stays.
	_by_hand = true
	to.grab_focus()
	_by_hand = was


# --- what is seen

func _clear() -> void:
	# The ground of a town is made once.
	if _chart and _chart.get_parent(): _chart.get_parent().remove_child(_chart)
	_list = null
	_pane = null
	_detail = null
	_foot = null
	_table = null
	_caption = null
	_tabs = {}
	super()


# Built anew in the middle of scrolling, it goes on at what is seen and not at where the light was.
func _renew() -> void:
	var on := get_viewport().gui_get_focus_owner()
	var i := _list.number(on) if is_instance_valid(_list) and on and _list.is_ancestor_of(on) else -1
	if i >= 0 and _slid and Engine.get_process_frames() - _went > 4 and not _list.in_sight(on) and _at == str(on.get_meta("id", "")):
		var to := _list.nearest(i)
		if to: _at = to.get_meta("id")
	_heights = [_list.get_parent().get_meta("id"), _list.heights()] if is_instance_valid(_list) else []
	super()


func _build() -> void:
	shade()
	if _away:
		# Reading something may change what is known.
		_ask_again = true
		return
	if _ask_again: _read_all()
	_ask_again = false
	if not _has(_section):
		_section = _first_section()
		_deep = false
		if _section: _choose_first()
	var room := safe(edge()).size
	# A phone that stands has no width to give away.
	var upright := room.x / unit() < 560.0
	var around := frame(8.0 if low() or upright else 36.0)
	room = safe(8.0 if low() or upright else 36.0).size
	var plate := Look.panel("Sheet")
	plate.mouse_filter = MOUSE_FILTER_STOP
	plate.custom_minimum_size = Vector2(minf(room.x, u(1120) * lerpf(1.0, Look.text_scale, 0.5)), room.y if low() or upright else minf(room.y, u(700) * lerpf(1.0, Look.text_scale, 0.4)))
	plate.size_flags_horizontal = SIZE_SHRINK_CENTER
	plate.size_flags_vertical = SIZE_SHRINK_CENTER
	if low() or upright:
		var tight: StyleBoxFlat = theme.get_stylebox("panel", "Sheet").duplicate()
		for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]: tight.set_content_margin(side, u(14 if side in [SIDE_LEFT, SIDE_RIGHT] else 10))
		plate.add_theme_stylebox_override("panel", tight)
	around.add_child(plate)
	var inner := plate.custom_minimum_size.x - theme.get_stylebox("panel", "Sheet").get_minimum_size().x if not (low() or upright) else plate.custom_minimum_size.x - u(28)
	_inner = inner
	_narrow = inner / (unit() * Look.text_scale) < 600.0
	_slim = inner * (1.0 if _narrow else 0.38) / (unit() * Look.text_scale) < 340.0
	var all := Look.stack(u(8 if low() or tight() else 14))
	plate.add_child(all)
	if not _section:
		all.add_child(head(say("ui.journal"), shut))
		var none := Look.label(say("ui.journal.empty"), "Quiet")
		none.size_flags_vertical = SIZE_EXPAND_FILL
		none.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		all.add_child(none)
		appear(plate)
		return
	if _deep and _narrow and _section != "map": all.add_child(head(say("ui.journal." + _section), _back))
	else: _build_head(all, inner)
	var both := Look.stack(u(20 if low() else 28), true)
	both.size_flags_vertical = SIZE_EXPAND_FILL
	all.add_child(both)
	if _section == "map": _build_map(both)
	elif _narrow:
		if _deep: _build_pane(both)
		else: _build_list(both)
	else:
		_build_list(both)
		var rule := ColorRect.new()
		rule.color = Color(Look.ink, 0.14)
		rule.custom_minimum_size.x = maxf(1.0, u(1))
		rule.mouse_filter = MOUSE_FILTER_IGNORE
		both.add_child(rule)
		_build_pane(both)
	if not low() and not upright: all.add_child(hints([["ui_accept", "ui.choose"], ["ui_cancel", "ui.back"]] + ([["ui_page_down", "ui.journal.turn"]] if _tabs.size() > 1 else [])))
	_went = Engine.get_process_frames()
	_slid = false
	appear(plate)


# The way out, and the sections: all with their names if there is room, or only the one that is open, or none, and then the heading says it.
func _build_head(all: Control, inner: float) -> void:
	var top := Look.stack(u(10), true)
	all.add_child(top)
	var out := press_icon("back", "back", "ui.back", shut)
	out.size_flags_vertical = SIZE_SHRINK_CENTER
	top.add_child(out)
	var there := SECTIONS.filter(_has)
	var room := inner - (u(58) if low() else 0.0)
	var row: Control = null
	var named := ""
	# A map says itself what it is, and in a very narrow window it needs the height of the heading, so there the signs stand beside the way out.
	var beside := tight() and _section == "map"
	if beside:
		room -= u(58)
		out.size_flags_vertical = SIZE_SHRINK_BEGIN
	# In several rows where not even the icons fit beside each other.
	for names in ["all", "one", "none", "rows"]:
		if row: row.free()
		row = Look.stack(u(6), true) if names != "rows" else HFlowContainer.new()
		if beside: row.size_flags_horizontal = SIZE_EXPAND_FILL
		if names == "rows": for gap in ["h_separation", "v_separation"]: row.add_theme_constant_override(gap, roundi(u(4)))
		# Words know how wide they are only once they have the letters of this screen.
		(top if low() or beside else all).add_child(row)
		for section in there:
			var made := _tab(section, names == "all" or names == "one" and section == _section)
			row.add_child(made)
			made.custom_minimum_size = made.get_child(0).get_combined_minimum_size().max(Vector2.ONE * maxf(u(48), least()))
		named = names
		if row.get_combined_minimum_size().x <= room: break
	for i in there.size(): _tabs[there[i]] = row.get_child(i)
	if low() or beside: return
	var name_ := Look.label(say("ui.journal" if named == "all" else "ui.journal." + _section), "Heading")
	name_.size_flags_vertical = SIZE_SHRINK_CENTER
	top.add_child(name_)


func _tab(section: String, named: bool) -> Button:
	var made := press("tab." + section, "", show_section.bind(section), "Cap")
	var open_ := section == _section
	var ink := Look.legible(Look.ink if open_ else Look.quiet, Look.lift())
	var inside := MarginContainer.new()
	inside.mouse_filter = MOUSE_FILTER_IGNORE
	for side in ["left", "right"]: inside.add_theme_constant_override("margin_" + side, roundi(u(12 if named else 8)))
	made.add_child(inside)
	inside.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var across := Look.stack(u(8), true)
	across.alignment = BoxContainer.ALIGNMENT_CENTER
	inside.add_child(across)
	across.add_child(Look.sign_of(ICONS[section], u(20) * minf(Look.text_scale, 1.2), ink))
	if named:
		var name_ := Look.label(say("ui.journal." + section), "", false)
		name_.add_theme_font_override("font", Look.inter(750 if open_ else 550))
		name_.add_theme_font_size_override("font_size", Look.points(16.5, unit()))
		name_.add_theme_color_override("font_color", ink)
		name_.size_flags_vertical = SIZE_SHRINK_CENTER
		across.add_child(name_)
	# The one that is open stands on a line.
	var box := Look.padded(Look.lift() if open_ else Color.TRANSPARENT, u(Look.corner * 0.6), 0, 0, Look.legible(Look.accent, Look.lift(), 3.0) if open_ else Color.TRANSPARENT)
	if open_:
		box.border_width_bottom = roundi(u(3))
		box.corner_radius_bottom_left = 0
		box.corner_radius_bottom_right = 0
	for state in ["normal", "hover"]: made.add_theme_stylebox_override(state, box)
	var many := _marked(section)
	# Without room for its name there is none for a number either.
	if many: across.add_child(_pill(_number(many) if named else ""))
	made.accessibility_name = say("ui.journal.news", {"what": say("ui.journal." + section), "n": many}) if many else say("ui.journal." + section)
	made.tooltip_text = made.accessibility_name
	return made


static func _number(many: int) -> String: return str(mini(many, 99)) + ("+" if many > 99 else "")


# A dot, if there is nothing to say.
func _pill(words: String) -> PanelContainer:
	var made := PanelContainer.new()
	made.name = "New"
	made.mouse_filter = MOUSE_FILTER_IGNORE
	made.size_flags_vertical = SIZE_SHRINK_CENTER
	var ground := Color(Look.accent, 1.0)
	made.add_theme_stylebox_override("panel", Look.padded(ground, u(10) * Look.text_scale, u(8 if words else 5), u(1 if words else 5)))
	if not words: return made
	var label := Look.label(words, "Kicker", false)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Look.legible(Color(Look.plate, 1.0), ground))
	made.add_child(label)
	return made


# The numbers on the tabs, after something was looked at.
func _count() -> void:
	for section in _tabs:
		var across: Control = _tabs[section].get_child(0).get_child(0)
		var many := _marked(section)
		var pill := across.get_node_or_null("New")
		if pill == null: continue
		if many and pill.get_child_count(): pill.get_child(0).text = _number(many)
		# Its place stays, so that nothing jumps.
		pill.modulate.a = 1.0 if many else 0.0


func _build_list(into: Control) -> void:
	_list = LongList.new()
	_list.gap = roundf(u(3))
	_list.beside = u(10)
	_list.name = "List"
	var window := roll(_list)
	window.set_meta("id", "list of " + _section)
	window.size_flags_vertical = SIZE_EXPAND_FILL
	window.size_flags_stretch_ratio = 0.62
	into.add_child(window)
	_reader = window
	_list.fill(_all[_section].size(), _row, maxf(u(48), least()), _heights[1] if _heights and _heights[0] == window.get_meta("id") else PackedFloat32Array())
	var id: String = _chosen.get(_section, "")
	if not _at and id: _at = "row." + id
	# The one with the focus has to be there before the focus is given.
	_list.reach(maxi(0, _index(_section, _at.trim_prefix("row.")) if _at.begins_with("row.") else _index(_section, id)))
	_was_at = 0


func _row(i: int) -> Control:
	var one: Dictionary = _all[_section][i]
	if one.has("head"):
		var over := Look.label(say(one.head).to_upper(), "Kicker")
		over.add_theme_color_override("font_color", Look.legible(Look.quiet, Look.sheet()))
		over.custom_minimum_size.y = u(26 if i == 0 else 42)
		over.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		return over
	var raw: Dictionary = one.raw
	var under := _say(raw, raw.get("note", ""))
	if _section == "missions": under = say("ui.journal.lost") if one.state == "lost" else ""
	elif _section == "lessons": under = ""
	elif _section == "moves": under = _say(raw, raw.get("shut", ""))
	var made := entry("row." + one.id, _name_of(one), under, false, _press.bind(one), "Row")
	var across: Control = made.get_child(0).get_child(0)
	if _section == "people": _lead(across, _face_of(raw, u(44) * minf(Look.text_scale, 1.25)))
	elif _section == "map": _lead(across, _letter_of(raw))
	elif raw.get("shut"): _lead(across, Look.sign_of("lock", u(18) * Look.text_scale, Look.legible(Look.quiet, Look.sheet(), 3.0)))
	elif _section == "missions" and one.state in ["done", "lost"]: _lead(across, _tick_of(one.state == "lost"))
	elif _section == "missions" and one.state == "now": _lead(across, Look.sign_of("next", u(18) * Look.text_scale, Look.legible(Look.accent, Look.sheet(), 3.0)))
	_dress(made, one)
	return made


static func _lead(across: Control, what: Control) -> void:
	across.add_child(what)
	across.move_child(what, 0)


# The one that is shown beside the list, and what is new.
func _dress(row: Button, one: Dictionary) -> void:
	here(row, not _narrow and _chosen.get(_section) == one.id)
	var across: Control = row.get_child(0).get_child(0)
	var pill := across.get_node_or_null("New")
	var fresh := _shows_new(one, _section)
	if fresh == (pill != null): return
	var new_: String = say("ui.journal.new")
	row.accessibility_description = new_ if fresh else ""
	if fresh: across.add_child(_pill("" if _slim else new_))
	else:
		across.remove_child(pill)
		pill.queue_free()


func _say(raw: Dictionary, what) -> String: return say(what, vars.merged(raw.get("vars", {}), true))


func _name_of(one: Dictionary) -> String:
	var raw: Dictionary = one.raw
	for key in ["says", "name", "title", "text"]: if raw.get(key): return _say(raw, raw[key])
	return one.id


func _tick_of(lost: bool) -> Control:
	return Look.sign_of("close" if lost else "check", u(18) * Look.text_scale, Look.legible(Look.danger if lost else Look.quiet, Look.sheet(), 3.0))


## The first letters of the first and the last part of a name.
static func initials(name_: String) -> String:
	var parts := name_.split(" ", false)
	if parts.is_empty(): return ""
	return (parts[0].left(1) + (parts[-1].left(1) if parts.size() > 1 else "")).to_upper()


func _face_of(raw: Dictionary, side: float) -> Control:
	var picture = _asked(raw.get("picture"))
	if picture is Texture2D:
		var image := TextureRect.new()
		image.texture = picture
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		image.custom_minimum_size = Vector2(side, side)
		image.size_flags_vertical = SIZE_SHRINK_CENTER
		image.clip_contents = true
		image.mouse_filter = MOUSE_FILTER_IGNORE
		return image
	var made := PanelContainer.new()
	made.mouse_filter = MOUSE_FILTER_IGNORE
	made.custom_minimum_size = Vector2(side, side)
	made.size_flags_vertical = SIZE_SHRINK_CENTER
	var ground := Look.lift().lerp(Color(Look.accent, 1.0), 0.22)
	made.add_theme_stylebox_override("panel", Look.box(ground, minf(u(Look.corner * 0.5), side * 0.5)))
	var letters := Look.label(initials(_say(raw, raw.get("name", raw.id))), "", false)
	letters.add_theme_font_override("font", Look.inter(700))
	letters.add_theme_font_size_override("font_size", roundi(side * 0.38))
	letters.add_theme_color_override("font_color", Look.legible(Look.ink, ground))
	letters.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letters.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	made.add_child(letters)
	return made


func _letter_of(raw: Dictionary) -> Control:
	var side := u(28) * minf(Look.text_scale, 1.3)
	var made := PanelContainer.new()
	made.mouse_filter = MOUSE_FILTER_IGNORE
	made.custom_minimum_size = Vector2(side, side)
	made.size_flags_vertical = SIZE_SHRINK_CENTER
	var ground: Color = raw.get("colour", Color("31566b"))
	made.add_theme_stylebox_override("panel", Look.box(ground, side * 0.5))
	var letter := Look.label(str(raw.get("letter", "")), "Kicker", false)
	letter.add_theme_color_override("font_color", Look.legible(Color.WHITE, ground))
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	made.add_child(letter)
	return made


# --- one thing

func _build_pane(into: Control) -> void:
	_pane = Look.stack(u(10))
	_pane.size_flags_horizontal = SIZE_EXPAND_FILL
	_pane.size_flags_vertical = SIZE_EXPAND_FILL
	into.add_child(_pane)
	_fill_pane()


func _fill_pane() -> void:
	for child in _pane.get_children():
		_pane.remove_child(child)
		child.queue_free()
	var one := _entry()
	var rows := Look.stack(u(8))
	var clear := MarginContainer.new()
	clear.mouse_filter = MOUSE_FILTER_PASS
	for side in [["right", 12], ["left", 14], ["top", 2], ["bottom", 6]]: clear.add_theme_constant_override("margin_" + side[0], roundi(u(side[1])))
	clear.add_child(rows)
	_detail = roll(clear)
	rows.size_flags_horizontal = SIZE_EXPAND_FILL
	_detail.size_flags_vertical = SIZE_EXPAND_FILL
	_detail.set_meta("id", "detail of %s %s" % [_section, one.get("id", "")])
	# The bar of the family at the left, for an outline around a whole page is loud.
	var bar := Look.padded(Color.TRANSPARENT, 0, 0, 0, Look.legible(Look.accent, Look.sheet(), 3.0))
	bar.draw_center = false
	bar.border_width_left = roundi(u(4))
	_detail.add_theme_stylebox_override("focus", bar)
	_detail.draw_focus_border = true
	_detail.focus_mode = FOCUS_NONE
	_pane.add_child(_detail)
	_foot = HFlowContainer.new()
	_foot.mouse_filter = MOUSE_FILTER_IGNORE
	for gap in ["h_separation", "v_separation"]: _foot.add_theme_constant_override(gap, roundi(u(8)))
	_reader = _detail
	if not one.is_empty():
		_detail.accessibility_name = _name_of(one)
		match _section:
			"missions": _mission(rows, one)
			"people": _person(rows, one)
			"papers": _sheet_of(rows, one)
			"lessons": _lesson(rows, one)
			"moves": _move(rows, one)
		# A paper that the game counts as read only once it was held up is not read by going past it.
		if _section != "papers" or not one.raw.has("new"): _see(_section, one)
		if _has("map") and _index("map", one.id) >= 0: _foot.add_child(press("on_map", "ui.journal.on_map", show_section.bind("map", one.id), "", "map"))
	# In line with the words above it.
	var edge := MarginContainer.new()
	edge.mouse_filter = MOUSE_FILTER_IGNORE
	edge.add_theme_constant_override("margin_left", roundi(u(14)))
	edge.add_child(_foot)
	edge.visible = _foot.get_child_count() > 0
	_pane.add_child(edge)
	if _narrow and not _at:
		_at = str(_foot.get_child(0).get_meta("id")) if _foot.get_child_count() else "back"
		_begins = true


func _gap(into: Control, points: float) -> void:
	var made := Control.new()
	made.mouse_filter = MOUSE_FILTER_IGNORE
	made.custom_minimum_size.y = u(points)
	into.add_child(made)


func _kicker(into: Control, says: String, colour := Look.accent) -> void:
	var made := Look.label(says.to_upper(), "Kicker")
	made.add_theme_color_override("font_color", Look.legible(colour, Look.sheet()))
	into.add_child(made)


func _large(into: Control, says: String, less := 0.0) -> void:
	var made := Look.label(says, "Title")
	made.add_theme_font_size_override("font_size", Look.points(24 if low() or _narrow else 32, unit()))
	# Less the margins of the pane, the bar of its window and what may stand before the title.
	whole_words(made, _inner * (1.0 if _narrow else 0.55) - u(40) - less)
	into.add_child(made)


func _mission(rows: Control, one: Dictionary) -> void:
	var raw: Dictionary = one.raw
	_kicker(rows, say("ui.journal." + one.state), Look.danger if one.state == "lost" else Look.accent if one.state == "now" else Look.quiet)
	_large(rows, _name_of(one))
	if raw.get("note"): rows.add_child(Look.label(_say(raw, raw.note), "Quiet"))
	for row in one.steps:
		if row[1] != "open": continue
		_gap(rows, 2)
		var plate := Look.panel("LineOn")
		var inside := Look.stack(u(4))
		var what := Look.label(_say(raw, row[0].get("text", "")))
		what.add_theme_font_override("font", Look.inter(600))
		what.add_theme_font_size_override("font_size", Look.points(20, unit()))
		inside.add_child(what)
		if row[0].get("help"):
			var help := Look.label(_say(raw, row[0].help), "Quiet")
			help.add_theme_color_override("font_color", Look.legible(Look.quiet, Look.lit()))
			inside.add_child(help)
		plate.add_child(inside)
		rows.add_child(plate)
	var past: Array = one.steps.filter(func(row): return row[1] != "open" and row[0].get("text"))
	if past:
		_gap(rows, 6)
		if one.state not in ["done", "lost"]: _kicker(rows, say("ui.journal.so_far"), Look.quiet)
		for row in past:
			var across := Look.stack(u(12), true)
			var tick := _tick_of(row[1] == "lost")
			tick.size_flags_vertical = SIZE_SHRINK_BEGIN
			across.add_child(tick)
			var words := Look.stack(0)
			words.size_flags_horizontal = SIZE_EXPAND_FILL
			words.add_child(Look.label(_say(raw, row[0].text), "Quiet"))
			if row[1] == "lost": _kicker(words, say("ui.journal.lost"), Look.danger)
			across.add_child(words)
			rows.add_child(across)
	var cards := _beats(line, "card", one.id).filter(func(beat): return beat.get("data", {}).get("title") and not beat.data.get("short", false))
	if cards: _foot.add_child(press("card", "ui.journal.card", func() -> void:
		var shown := {"vars": vars}.merged(cards.back().data, true)
		if card_prepare.is_valid(): shown = card_prepare.call(shown)
		# Here one comes to read it, and only this one.
		shown = shown.duplicate()
		for key_ in ["passes", "least", "then", "lands"]: shown.erase(key_)
		lay_over(_card, func() -> void: _card.show_card(shown)), "", "book"))


func _person(rows: Control, one: Dictionary) -> void:
	var raw: Dictionary = one.raw
	# The face stands over the name in a very narrow window.
	var across := Look.stack(u(8 if tight() else 16), not tight())
	var side := u(72 if low() or _narrow else 112)
	across.add_child(_face_of(raw, side))
	if tight(): across.get_child(0).size_flags_horizontal = SIZE_SHRINK_BEGIN
	var words := Look.stack(u(2))
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.size_flags_vertical = SIZE_SHRINK_CENTER
	across.add_child(words)
	rows.add_child(across)
	_large(words, _name_of(one), 0.0 if tight() else side + u(16))
	if raw.get("note"): words.add_child(Look.label(_say(raw, raw.note), "Quiet"))
	if raw.get("stands"):
		var stands := Look.label(_say(raw, raw.stands), "Strong")
		stands.add_theme_color_override("font_color", Look.legible(Look.accent, Look.sheet()))
		words.add_child(stands)
	var knows: Array = raw.get("knows", []).filter(_holds)
	if knows.is_empty(): return
	_gap(rows, 6)
	_kicker(rows, say("ui.journal.known"), Look.quiet)
	for fact in knows:
		var of: Dictionary = fact if fact is Dictionary and fact.has("text") else {"text": fact}
		rows.add_child(Look.label(_say(raw.merged(of, true), of.text)))


# A look at its first page. It is read with paper.gd.
func _sheet_of(rows: Control, one: Dictionary) -> void:
	var raw: Dictionary = one.raw
	_large(rows, _name_of(one))
	if raw.get("note"): rows.add_child(Look.label(_say(raw, raw.note), "Quiet"))
	_gap(rows, 4)
	var page: Dictionary = raw.get("pages", [{}])[0]
	if page.get("picture") is Texture2D:
		var image := TextureRect.new()
		image.texture = page.picture
		image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		image.custom_minimum_size.y = u(130 if low() else 260)
		image.mouse_filter = MOUSE_FILTER_IGNORE
		rows.add_child(image)
	else:
		var leaf := Look.panel("Paper")
		var ground: Color = page.get("ground", Look.paper)
		var box: StyleBoxFlat = theme.get_stylebox("panel", "Paper").duplicate()
		box.bg_color = Color(ground, 1.0)
		box.shadow_size = 0
		for side in 4: box.set_content_margin(side, u(18))
		leaf.add_theme_stylebox_override("panel", box)
		var begins := Leaf.words_of(page, func(what) -> String: return _say(raw, what))
		var words := begins.split(" ")
		if words.size() > 34: begins = " ".join(words.slice(0, 32)).rstrip(",.;: \n") + " …"
		var label := Look.label(begins)
		label.add_theme_font_override("font", page.get("face", Look.inter(480)))
		label.add_theme_color_override("font_color", Look.legible(page.get("ink", Look.paper_ink), ground))
		leaf.add_child(label)
		rows.add_child(leaf)
	_foot.add_child(press("read", "ui.journal.read", _read.bind(one), "Primary"))


func _lesson(rows: Control, one: Dictionary) -> void:
	var raw: Dictionary = one.raw
	if raw.get("title"): _large(rows, _say(raw, raw.title))
	var key: String = keys.cap(str(raw.action)) if raw.get("action") else ""
	if key:
		var mark := cap(key)
		mark.size_flags_horizontal = SIZE_SHRINK_BEGIN
		rows.add_child(mark)
	var text_ := Look.label(_say(raw, raw.get("fingers", raw.get("text", "")) if fingers() else raw.get("text", "")))
	text_.add_theme_font_size_override("font_size", Look.points(20, unit()))
	text_.add_theme_constant_override("line_spacing", roundi(u(6)))
	rows.add_child(text_)


# What to do with the hands, as a row of caps.
func _move(rows: Control, one: Dictionary) -> void:
	var raw: Dictionary = one.raw
	if raw.get("group"): _kicker(rows, _say(raw, raw.group), Look.quiet)
	_large(rows, _name_of(one))
	if raw.get("shut"):
		var why := chip(_say(raw, raw.shut), "lock", null, _inner * (1.0 if _narrow else 0.55) - u(40))
		why.size_flags_horizontal = SIZE_SHRINK_BEGIN
		rows.add_child(why)
	var caps := HFlowContainer.new()
	caps.mouse_filter = MOUSE_FILTER_IGNORE
	for gap in ["h_separation", "v_separation"]: caps.add_theme_constant_override(gap, roundi(u(6)))
	for action in raw.get("actions", []):
		var key: String = keys.cap(str(action))
		if caps.get_child_count(): caps.add_child(Look.sign_of("next", u(14) * Look.text_scale, Look.legible(Look.quiet, Look.sheet(), 3.0)))
		caps.add_child(cap(key if key else say(action)))
	if caps.get_child_count(): rows.add_child(caps)
	else: caps.free()
	if raw.get("picture") != null:
		var room := Vector2(minf(_inner * (1.0 if _narrow else 0.55) - u(40), u(320)), u(120 if low() else 180))
		# As wide as it is, so that it begins where the words do.
		if raw.picture is Texture2D: room = raw.picture.get_size() * minf(room.x / raw.picture.get_width(), room.y / raw.picture.get_height())
		var image := Look.picture(raw.picture, room, true)
		image.size_flags_horizontal = SIZE_SHRINK_BEGIN
		rows.add_child(image)
	if raw.get("text"):
		var text_ := Look.label(_say(raw, raw.text))
		text_.add_theme_font_size_override("font_size", Look.points(20, unit()))
		text_.add_theme_constant_override("line_spacing", roundi(u(6)))
		rows.add_child(text_)
	if raw.get("note"): rows.add_child(Look.label(_say(raw, raw.note), "Quiet"))


# --- the map

func _build_map(into: Control) -> void:
	if not _chart:
		_chart = Chart.new()
		_chart.bare = true
		_chart.north = true
		_chart.mouse_filter = MOUSE_FILTER_IGNORE
		_chart.show_ground(map.get("ground", {}))
		_chart.zoom = map.get("zoom", 0.3)
	_chart.day = map.get("day", Look.sheet().get_luminance() > 0.4)
	_chart.larger = 1.25 * lerpf(1.0, Look.text_scale, 0.6)
	var pins: Array = _all.get("map", [])
	_chart.pins = pins.map(func(one): return {"letter": "", "at": Vector2.ZERO}.merged(one.raw, true))
	for one in pins: _see("map", one)
	if pins and not _narrow: _build_list(into)
	var side := Look.stack(u(6))
	side.size_flags_horizontal = SIZE_EXPAND_FILL
	side.size_flags_vertical = SIZE_EXPAND_FILL
	into.add_child(side)
	_table = Control.new()
	_table.name = "Table"
	_table.clip_contents = true
	_table.size_flags_horizontal = SIZE_EXPAND_FILL
	_table.size_flags_vertical = SIZE_EXPAND_FILL
	_table.custom_minimum_size = Vector2(u(120), u(80))
	_table.gui_input.connect(_over_map)
	_table.add_child(_chart)
	_table.resized.connect(_lay_chart)
	# At the side of a phone that lies, four do not fit below each other.
	var tools: Container = GridContainer.new() if low() or tight() else Look.stack(u(6), true)
	if tight(): tools.columns = 2
	if low():
		tools.columns = 2 if pins and _narrow else 1
		for gap in ["h_separation", "v_separation"]: tools.add_theme_constant_override(gap, roundi(u(6)))
	tools.add_child(press_icon("closer", "more", "ui.paper.closer", _nearer.bind(1.5)))
	tools.add_child(press_icon("further", "less", "ui.paper.further", _nearer.bind(1.0 / 1.5)))
	tools.add_child(press_icon("here", "target", "ui.journal.here", func() -> void:
		_pin = -1
		_centre()))
	if pins and _narrow: tools.add_child(press_icon("place", "next", "ui.journal.next_place", func() -> void:
		_pin = (_pin + 1) % pins.size()
		_centre()))
	var words := Look.stack(0)
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.size_flags_vertical = SIZE_SHRINK_CENTER
	_caption = Look.label("", "Strong")
	words.add_child(_caption)
	if map.get("credit"): words.add_child(Look.label(say(map.credit), "Quiet"))
	if low():
		var across := Look.stack(u(10), true)
		across.size_flags_vertical = SIZE_EXPAND_FILL
		across.add_child(_table)
		across.add_child(tools)
		side.add_child(across)
		side.add_child(words)
	else:
		side.add_child(_table)
		var under := Look.stack(u(8 if _narrow else 14), not _narrow)
		under.add_child(words)
		tools.size_flags_vertical = SIZE_SHRINK_BEGIN
		under.add_child(tools)
		side.add_child(under)
	_pin = _index("map", _chosen.get("map", ""))
	if not _at: _at = "row." + str(_chosen.map) if _list and _pin >= 0 else "here"
	_lay_chart()
	_centre()


func _lay_chart() -> void:
	_chart.scale = Vector2.ONE * unit()
	_chart.size = (_table.size / unit()).max(Vector2.ONE)
	_place()


func _place() -> void:
	var now: Dictionary = _asked(map.get("at", {}))
	_chart.show_place(now.get("at", Vector2.ZERO), now.get("yaw", 0.0), now.get("along", 0.0), "")


# To the pin that was chosen, or back to the player.
func _centre() -> void:
	var now: Dictionary = _asked(map.get("at", {}))
	var pin: Dictionary = _all.map[_pin].raw if _pin >= 0 else {}
	_chart.aside = pin.at - now.get("at", Vector2.ZERO) if pin else Vector2.ZERO
	if _caption:
		_caption.text = _name_of(_all.map[_pin]) if pin else say("ui.journal.here")
		_caption.visible = _narrow


func _pan(by: Vector2) -> void:
	var now: Vector2 = _asked(map.get("at", {})).get("at", Vector2.ZERO)
	var ground := _chart.extent().expand(now)
	_chart.aside = (now + _chart.aside + by / (_chart.zoom * unit())).clamp(ground.position, ground.end) - now


func _nearer(by: float) -> void: _chart.zoom_by(by)


func _over_map(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]: _nearer(1.2 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.2)
		elif event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			var i := _chart.pin_at(event.position / unit())
			if i < 0: return
			if _list: _list.reach(i).grab_focus()
			_pin = i
			_chosen.map = _all.map[i].id
			_centre()
			for k in _all.map.size(): if _list and _list.row(k): _dress(_list.row(k), _all.map[k])
	elif event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_LEFT and _fingers.size() < 2: _pan(-event.relative)


func _take_map(event: InputEvent) -> bool:
	if event is InputEventMagnifyGesture:
		_nearer(event.factor)
		return true
	if event is InputEventScreenTouch:
		if event.pressed: _fingers[event.index] = event.position
		else: _fingers.erase(event.index)
	elif event is InputEventScreenDrag and _fingers.has(event.index):
		if _fingers.size() != 2:
			_fingers[event.index] = event.position
			return false
		var was: float = _fingers.values()[0].distance_to(_fingers.values()[1])
		_fingers[event.index] = event.position
		if was > 1.0: _nearer(_fingers.values()[0].distance_to(_fingers.values()[1]) / was)
		return true
	elif event is InputEventJoypadMotion:
		if event.axis == JOY_AXIS_RIGHT_X: _lean.x = event.axis_value
		if event.axis == JOY_AXIS_RIGHT_Y: _lean.y = event.axis_value
		var was: float = _pulled.get(event.axis, 0.0)
		_pulled[event.axis] = event.axis_value
		for pair in [[JOY_AXIS_TRIGGER_RIGHT, 1.5], [JOY_AXIS_TRIGGER_LEFT, 1.0 / 1.5]]: if event.axis == pair[0] and event.axis_value > 0.5 and was <= 0.5: _nearer(pair[1])
	elif event is InputEventKey and event.pressed and Keys.code(event) in [KEY_PLUS, KEY_EQUAL, KEY_KP_ADD, KEY_MINUS, KEY_KP_SUBTRACT]:
		_nearer(1.0 / 1.5 if Keys.code(event) in [KEY_MINUS, KEY_KP_SUBTRACT] else 1.5)
		return true
	return false


func _tick(dt: float) -> void:
	if _section != "map" or not _table: return
	var by := _lean if _lean.length() > 0.25 else Vector2.ZERO
	for row in [[KEY_A, Vector2.LEFT], [KEY_D, Vector2.RIGHT], [KEY_W, Vector2.UP], [KEY_S, Vector2.DOWN]]: if Input.is_physical_key_pressed(row[0]): by += row[1]
	if by: _pan(by * u(600) * dt)
	# The world goes on behind it.
	if not holds: _place()
