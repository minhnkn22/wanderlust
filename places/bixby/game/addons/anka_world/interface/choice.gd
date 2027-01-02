extends "screen.gd"
## A question in a talk and its answers, by keys 1 to 9, arrows and Enter, mouse, finger or gamepad. As many answers as a game needs: what does not fit is a list that scrolls.
##
##   choice.chosen.connect(func(id, by): story.answered(id))
##   choice.ask({"over": "Inès", "ask": "ferry.ask", "seconds": 12.0, "otherwise": "wait", "options": [
##       {"id": "pay", "text": "ferry.pay", "note": "ferry.pay.note", "shut": "" if purse >= 4 else "ferry.pay.poor"},
##       {"id": "wait", "text": "ferry.wait"}]})
##   var told := await choice.ask_for({"ask": "bar.order", "options": drinks, "way_out": "bar.leave", "seconds": 12.0, "otherwise": ""})
##   if told.by == "player": serve(told.id)              # "left" went away, "time" was too slow, "shut" means that the game closed it
##
## `shut` is why an answer cannot be given: it stays readable, and nobody can press it. With `seconds` the answer `otherwise` is given when they are over, or none if that is "",
## and `strict` is for a limit that no setting may lengthen.
## There are two ways out. `leave` is the id that Escape gives, one of the options. `way_out` is a row of its own below the answers, which is none of them: words, or {"text", "note"}.
## Without either a question waits for an answer. `middle` puts it into the middle of the screen, as menu.gd does before something is lost.

## What was chosen, and how: "player", "time" or "left". It is closed by then. Nobody answered if `id` is "".
signal chosen(id: String, by: String)
## The same for whoever waits for it: {"id", "i": its number from 0 or -1, "by", "left": seconds that were left}. It comes however a question ends, so with `by` "shut" also when the game closes it
## or asks another one over it.
signal over_with(told: Dictionary)
## Somebody pressed an answer that is shut.
signal refused(id: String)
## With a limit, each time that a whole second is over, for a sound.
signal second_left(n: int)

## How much more time a player gets who asked for it. 0 takes the limit away. settings.gd sets it.
static var patience := 1.0
const WAY_OUT := "way_out"
## From so many seconds on a limit is told as nearly over.
const SOON := 5
var _now := {}
var _left := INF
var _all := INF
var _bar: ProgressBar
var _clock: Label
# Somebody has asked and nobody has been told how it ended.
var _waits := false
# The last whole second that was shown.
var _second := -1


func _init() -> void:
	super()
	guard = 0.3
	settles = 0.35


## False if it cannot be asked as it is, and a warning says why.
func ask(question: Dictionary) -> bool:
	var why := fault(question)
	if why:
		push_warning("Cannot ask this: " + why)
		return false
	if _waits: _tell("", "shut")
	_now = question.duplicate(true)
	_waits = true
	_second = -1
	var more := 1.0 if question.get("strict", false) else patience
	_left = float(question.seconds) * more if question.get("seconds", 0.0) > 0.0 and more > 0.0 else INF
	_all = _left
	var open: Array = question.options.filter(func(o): return not _shut(o))
	first = str(question.get("first", open[0].id if open else WAY_OUT))
	if is_open():
		# The next question begins anew, also for the key that is still down.
		_age = 0.0
		_at = ""
	raise()
	return true


## Asks, and comes back with how it ended, as `over_with` tells it. `by` is "fault" if it cannot be asked as it is. Free the whole screen, and nobody comes back.
func ask_for(question: Dictionary) -> Dictionary:
	if not ask(question): return {"id": "", "i": -1, "by": "fault", "left": INF}
	return await over_with


## A question over another screen, in the middle, that goes when it is answered: `does` gets the id.
static func over(screen: Control, question: Dictionary, does: Callable) -> Control:
	var made := new()
	screen.get_parent().add_child(made)
	screen.get_parent().move_child(made, screen.get_index() + 1)
	made.loc = screen.loc
	made.keys = screen.keys
	made.holds = screen.holds
	made.chosen.connect(func(id: String, _by: String) -> void:
		made.queue_free()
		does.call(id))
	made.ask(question.merged({"middle": true}))
	return made


## What is wrong with a question, or "". For a check that reads a whole story.
static func fault(question: Dictionary) -> String:
	var options: Array = question.get("options", [])
	var leaves: bool = _has_way_out(question)
	if options.size() < (1 if leaves else 2): return "%d answers, and it takes 2, or 1 beside a way out" % options.size()
	var open := []
	var ids := {}
	for option in options:
		if not option.has("id") or not option.has("text"): return "an answer without an id or a text"
		if str(option.id) in ["", WAY_OUT]: return "an answer with the id “%s”, which stands for none" % option.id
		ids[option.id] = true
		if not _shut(option): open.append(option.id)
	if ids.size() < options.size(): return "two answers have the same id"
	if open.is_empty() and not leaves: return "every answer is shut"
	if leaves and question.has("leave"): return "`leave` and `way_out` are two ways out for one Escape"
	if question.get("seconds", 0.0) > 0.0 and not question.get("otherwise") in open + [""]: return "a time limit needs `otherwise`, an answer that is open, or \"\" for none"
	for key in ["leave", "first"]: if question.has(key) and not question[key] in open: return "`%s` is no open answer" % key
	return ""


## As if the player had chosen it. False if it is shut or not there.
func answer(id: String, by := "player") -> bool:
	if not is_open(): return false
	for option in _now.options:
		if option.id != id: continue
		if _shut(option):
			refused.emit(id)
			return false
		_end(id, by)
		return true
	return false


## As if the player had gone away. False if this question has no way out.
func go_away() -> bool:
	if not is_open(): return false
	if _now.has("leave"): return answer(_now.leave, "left")
	if not _has_way_out(_now): return false
	_end("", "left")
	return true


## Closed by the game. Whoever waits for the answer is told so.
func shut() -> void:
	super()
	if _waits: _tell("", "shut")


func _end(id: String, by: String) -> void:
	var waited := _waits
	_waits = false
	shut()
	# First whoever waits, for somebody who hears `chosen` may ask the next question at once.
	if waited: _tell(id, by)
	chosen.emit(id, by)


func _tell(id: String, by: String) -> void:
	_waits = false
	var i := -1
	for k in _now.options.size(): if id and _now.options[k].id == id: i = k
	over_with.emit({"id": id, "i": i, "by": by, "left": maxf(_left, 0.0)})


static func _has_way_out(question: Dictionary) -> bool: return question.get("way_out") != null and not (question.way_out is String and question.way_out == "")


## Seconds that are left, INF without a limit.
func left() -> float: return _left


static func _shut(option: Dictionary) -> bool: return option.get("shut") != null and option.shut is not bool and str(option.shut) != "" or option.get("shut") is bool and option.shut


func _back() -> void: if not early(): go_away()


func _tick(dt: float) -> void:
	if not is_finite(_left): return
	# A window that nobody looks at does not count.
	if not _now.get("strict", false) and not looked_at(): return
	_left -= dt
	if _left > 0.0: _show_time()
	elif str(_now.otherwise) == "": _end("", "time")
	else: answer(_now.otherwise, "time")


func _show_time() -> void:
	if not _bar: return
	_bar.value = _left
	var n := ceili(_left)
	if n == _second: return
	var began := _second < 0
	_second = n
	_clock.text = say("ui.choice.time", {"n": n})
	# Little time is told by the weight and the colour of the number and the bar, and read out. Every second would talk over the answers.
	if n <= SOON:
		var colour := Look.legible(Look.danger, Look.sheet())
		_clock.add_theme_color_override("font_color", colour)
		_clock.add_theme_font_override("font", Look.inter(750))
		_bar.add_theme_stylebox_override("fill", Look.padded(colour, u(3), 0, 0))
	if began or n in [10, SOON] or not _clock.accessibility_name: _clock.accessibility_name = say("ui.choice.left", {"n": n})
	if not began: second_left.emit(n)


func _take(event: InputEvent) -> bool:
	if not event is InputEventKey or not event.pressed or event.echo: return false
	var n := Keys.code(event) - KEY_1
	if n < 0 or n >= _now.options.size(): n = Keys.code(event) - KEY_KP_1
	if n < 0 or n >= mini(9, _now.options.size()): return false
	if not early(): answer(_now.options[n].id)
	return true


func _build() -> void:
	var middle: bool = _now.get("middle", false)
	shade(Look.shade if middle else Color(Look.shade, Look.shade.a * 0.5))
	var vars: Dictionary = _now.get("vars", {})
	var around := frame()
	var plate := Look.panel("Sheet")
	plate.mouse_filter = MOUSE_FILTER_STOP
	var room := safe(edge()).size
	# On a phone that lies on its side the question stands beside the answers, for there is no height to put it above them. In a window that is also narrow each would get a few letters a line.
	var beside := low() and not middle and room.x / unit() >= 560.0
	plate.custom_minimum_size.x = minf(room.x, u(1040.0 if beside else 620.0 if middle else 800.0) * lerpf(1.0, Look.text_scale, 0.6))
	plate.size_flags_horizontal = SIZE_SHRINK_CENTER
	plate.size_flags_vertical = SIZE_SHRINK_CENTER if middle else SIZE_SHRINK_END
	around.add_child(plate)
	var all := Look.stack(u(14))
	plate.add_child(all)
	_bar = null
	if is_finite(_left):
		var top := Look.stack(u(14), true)
		_bar = ProgressBar.new()
		_bar.show_percentage = false
		_bar.max_value = _all
		_bar.step = 0.0
		_bar.size_flags_horizontal = SIZE_EXPAND_FILL
		_bar.size_flags_vertical = SIZE_SHRINK_CENTER
		_bar.custom_minimum_size.y = u(5)
		_bar.add_theme_stylebox_override("background", Look.padded(Color(Look.ink, 0.16), u(3), 0, 0))
		_bar.add_theme_stylebox_override("fill", Look.padded(Look.legible(Look.accent, Look.sheet(), 3.0), u(3), 0, 0))
		_second = -1
		_clock = Look.label("", "Quiet", false)
		_clock.accessibility_live = AccessibilityServer.LIVE_ASSERTIVE
		_clock.custom_minimum_size.x = u(44)
		_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		top.add_child(_bar)
		top.add_child(_clock)
		all.add_child(top)
		_show_time()
	var halves := Look.stack(u(24 if beside else 16), beside)
	all.add_child(halves)
	var asked := Look.stack(u(4))
	if _now.get("over"): asked.add_child(Look.label(say(_now.over, vars).to_upper(), "Kicker"))
	var question := Look.label(say(_now.get("ask", ""), vars), "Heading")
	question.add_theme_font_size_override("font_size", Look.points(21 if low() else 24, unit()))
	question.add_theme_font_override("font", Look.inter(600))
	asked.add_child(question)
	if _now.get("note"): asked.add_child(Look.label(say(_now.note, vars), "Quiet"))
	var list := Look.stack(u(8))
	var number := 0
	for option in _now.options:
		number += 1
		list.add_child(_row(option, number, vars))
	var answers := roll(list)
	answers.set_meta("id", "answers")
	halves.add_child(roll(asked))
	# The way out stands below the list and not in it, so that it is in sight however long the list is.
	var given := Look.stack(u(8))
	given.size_flags_horizontal = SIZE_EXPAND_FILL
	given.add_child(answers)
	if _has_way_out(_now):
		var out := _row_out(vars)
		given.add_child(out)
		answers.set_meta("under", out)
	halves.add_child(given)
	_reader = halves.get_child(0)
	given.size_flags_stretch_ratio = 1.45
	if beside: fit(plate, [_reader, answers], room.y)
	else:
		# The question keeps what it needs up to two fifths of the screen, and the answers get the rest.
		var high := func() -> void: if is_instance_valid(asked): asked.get_parent().custom_minimum_size.y = minf(asked.get_combined_minimum_size().y, room.y * 0.4)
		asked.minimum_size_changed.connect(high)
		asked.resized.connect(high)
		high.call()
		fit(plate, [answers], room.y)
	appear(plate)


func _row(option: Dictionary, number: int, vars: Dictionary) -> Button:
	var its := vars.merged(option.get("vars", {}), true)
	var barred := _shut(option)
	var more := [] if not option.get("note") else [say(option.note, its)]
	if barred: more = [say("ui.not_now" if option.shut is bool else option.shut, its)]
	elif is_finite(_left) and _now.otherwise == option.id: more.append(say("ui.choice.otherwise"))
	return entry(option.id, say(option.text, its), " · ".join(more), barred, answer.bind(option.id), "Option", option.get("picture"), "" if barred or number > 9 or fingers() or keys.using_pad() else str(number))


func _row_out(vars: Dictionary) -> Button:
	var out: Dictionary = _now.way_out if _now.way_out is Dictionary and _now.way_out.has("text") else {"text": _now.way_out}
	var more := [] if not out.get("note") else [say(out.note, vars)]
	if is_finite(_left) and str(_now.otherwise) == "": more.append(say("ui.choice.otherwise"))
	var made := entry(WAY_OUT, say(out.text, vars), " · ".join(more), false, go_away, "Row", null, "" if fingers() else name_of("ui_cancel"))
	return made
