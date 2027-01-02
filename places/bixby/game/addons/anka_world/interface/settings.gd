extends RefCounted
## What the player set, as rows of data. It checks each value, applies it at once, and gives all of it back as plain data to be saved. settings_screen.gd draws it.
##
##   var settings := Settings.new(Settings.standard({"window": get_window(), "loc": loc, "names": {"en": "English", "vi": "Tiếng Việt"}, "buses": {"Master": "set.all", "Voices": "set.voices"}}) + [
##       {"id": "rain", "page": "picture", "kind": "pick", "of": [0, 1, 2], "names": ["few", "some", "many"], "value": 1, "says": "set.rain", "apply": func(v): weather.most = v}], keys)
##   settings.restore(keep.read("settings"))             # also with {}: it applies the defaults
##   settings.changed.connect(func(_id, _value): keep.write("settings", settings.snapshot()))
##   camera.shake = settings.of("shake") * kick
##
## A row has an `id`, the `page` it stands on, a `kind`, its first `value`, and `says` and `help`, which come from `ui.set.<id>` in words.gd if left out. Kinds:
##   switch    false or true
##   pick      one `of` a list, with `names`
##   slide     `from`, `to` and `step`. `shown` is a func(value) -> String, a share of a hundred without it
##   do        no value: a button that calls `does`, with the settings if it takes an argument
##   data      a value of any plain kind that no control shows, such as where the touch buttons stand. `fits` is a func(value) that gives it as it can be used, or null
## `apply` is called with each new value. `reads` says what is true now, for what can also change elsewhere. `risky` is for what could leave the player before a black screen: it is undone unless
## the player says that all is well. `on` is a func() -> bool, for rows that make no sense on this machine. `sample` shows a subtitle as it is set.

## Save now. `value` is null if it was the keys.
signal changed(id: String, value)

const Look := preload("look.gd")
const Screen := preload("screen.gd")
const Choice := preload("choice.gd")
const PAGES := ["picture", "sound", "words", "motion", "controls"]

var rows: Array = []
var keys
var _values := {}
# Saved by a version that has more rows, or by another machine. It is handed on.
var _foreign := {}
var _trial := {}
var _bound := {}


func _init(all: Array, with_keys = null) -> void:
	keys = with_keys
	for given in all:
		var one: Dictionary = given.duplicate()
		rows.append(one)
		if one.get("kind") == "switch": one.merge({"of": [false, true], "names": ["ui.off", "ui.on"], "value": false})
		if one.has("value"): _values[one.id] = one.value
	if keys: keys.changed.connect(_keys_changed)


## The rows that every game needs. Each of `with` adds its own: "window" for the picture, "loc" and "names" for the language, and "buses" for the sound, which are names of audio buses and what
## the player reads, and "touch", a touch.gd, for the size and the place of its buttons.
static func standard(with := {}) -> Array:
	var out := []
	var window: Window = with.get("window")
	if window:
		if not (OS.has_feature("web") or OS.has_feature("mobile")):
			out.append({"id": "fullscreen", "page": "picture", "kind": "switch", "value": false, "risky": true, "reads": func() -> bool: return window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN],
				"apply": func(on: bool) -> void: if on != (window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]): window.mode = Window.MODE_FULLSCREEN if on else Window.MODE_WINDOWED})
			out.append({"id": "vsync", "page": "picture", "kind": "switch", "value": true, "help": "ui.set.vsync.help",
				"apply": func(on: bool) -> void: DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if on else DisplayServer.VSYNC_DISABLED)})
		out.append({"id": "sharpness", "page": "picture", "kind": "slide", "from": 0.5, "to": 1.0, "step": 0.05, "value": 1.0, "help": "ui.set.sharpness.help", "apply": func(to: float) -> void: window.scaling_3d_scale = to})
	for bus in with.get("buses", {}):
		out.append({"id": "volume." + bus, "page": "sound", "kind": "slide", "from": 0.0, "to": 1.0, "step": 0.05, "value": 1.0, "says": with.buses[bus], "on": func() -> bool: return AudioServer.get_bus_index(bus) >= 0,
			"apply": func(to: float) -> void:
				var i := AudioServer.get_bus_index(bus)
				if i < 0: return
				AudioServer.set_bus_volume_linear(i, to)
				AudioServer.set_bus_mute(i, to <= 0.0)})
	var loc = with.get("loc")
	if loc and loc.languages.size() > 1:
		var here := OS.get_locale_language()
		out.append({"id": "language", "page": "words", "kind": "pick", "of": loc.languages, "names": loc.languages.map(func(l): return with.get("names", {}).get(l, l)), "value": here if here in loc.languages else loc.languages[0],
			"reads": func() -> String: return loc.language, "apply": loc.set_language})
	out.append({"id": "text_scale", "page": "words", "kind": "pick", "of": [0.8, 0.9, 1.0, 1.15, 1.3, 1.5], "value": 1.0, "apply": func(to: float) -> void:
		if Look.text_scale == to: return
		Look.text_scale = to
		Screen.refresh_all()})
	out.append({"id": "subtitles", "page": "words", "kind": "switch", "value": true})
	out.append({"id": "subtitle_size", "page": "words", "kind": "pick", "of": [0.8, 1.0, 1.25, 1.5], "value": 1.0})
	out.append({"id": "subtitle_ground", "page": "words", "kind": "slide", "from": 0.0, "to": 1.0, "step": 0.1, "value": 0.7, "sample": true})
	out.append({"id": "calm", "page": "motion", "kind": "switch", "value": DisplayServer.accessibility_should_reduce_animation() == 1, "help": "ui.set.calm.help", "apply": func(on: bool) -> void: Look.calm = on})
	out.append({"id": "shake", "page": "motion", "kind": "slide", "from": 0.0, "to": 1.0, "step": 0.1, "value": 1.0})
	out.append({"id": "patience", "page": "motion", "kind": "pick", "of": [1.0, 2.0, 0.0], "names": ["ui.set.patience.normal", "ui.set.patience.double", "ui.set.patience.none"], "value": 1.0, "help": "ui.set.patience.help",
		"apply": func(to: float) -> void: Choice.patience = to})
	out.append({"id": "sensitivity", "page": "controls", "kind": "slide", "from": 0.2, "to": 3.0, "step": 0.1, "value": 1.0})
	out.append({"id": "invert", "page": "controls", "kind": "switch", "value": false})
	var touch = with.get("touch")
	if touch:
		# A game may ask for more than these in `on`, and nobody without a touch screen has to read them.
		var there := func() -> bool: return Screen.touch or touch.keys != null and touch.keys.device == "touch" or DisplayServer.is_touchscreen_available()
		out.append({"id": "touch_size", "page": "controls", "kind": "pick", "of": [0.85, 1.0, 1.15, 1.3], "value": 1.0, "on": there, "apply": func(to: float) -> void: touch.large = to})
		out.append({"id": "touch_clear", "page": "controls", "kind": "slide", "from": 0.0, "to": 1.0, "step": 0.1, "value": 0.5, "help": "ui.set.touch_clear.help", "on": there, "apply": func(to: float) -> void: touch.clear = to})
		out.append({"id": "touch_left", "page": "controls", "kind": "switch", "value": false, "help": "ui.set.touch_left.help", "on": there, "apply": func(on: bool) -> void: touch.left_handed = on})
		out.append({"id": "touch_fixed", "page": "controls", "kind": "switch", "value": false, "help": "ui.set.touch_fixed.help", "on": there, "apply": func(on: bool) -> void: touch.fixed = on})
		out.append({"id": "touch_layout", "page": "controls", "kind": "data", "value": {}, "fits": func(value) -> Variant: return touch.fits_layout(value), "apply": func(to: Dictionary) -> void: touch.layout = to})
		out.append({"id": "touch_arrange", "page": "controls", "kind": "do", "on": there,
			"does": func(settings) -> void: touch.arrange(func(layout: Dictionary) -> void: settings.put("touch_layout", layout))})
	return out


func row(id: String) -> Dictionary:
	for one in rows: if one.id == id: return one
	return {}


## What is set now. null for an id that is not there.
func of(id: String) -> Variant:
	var one := row(id)
	return one.reads.call() if one.has("reads") else _values.get(id)


## Sets and applies it. False if the row cannot have this value.
func put(id: String, value) -> bool:
	var fits = _fitting(row(id), value)
	if fits == null: return false
	if _same(fits, of(id)) and _same(fits, _values[id]): return true
	_values[id] = fits
	_apply(id)
	changed.emit(id, fits)
	return true


## For a `risky` one: as `put`, but until `settle` is called the old value is what would be saved.
func try_out(id: String, value) -> bool:
	settle(false)
	var was = of(id)
	_trial = {"id": id, "was": was}
	if put(id, value): return true
	_trial = {}
	return false


## The player can see that all is well, or not.
func settle(good: bool) -> void:
	if _trial.is_empty(): return
	var now := _trial
	_trial = {}
	if good: changed.emit(now.id, of(now.id))
	else: put(now.id, now.was)


func trying() -> String: return _trial.get("id", "")


## Back to the first values of one page, or of all.
func reset(page := "") -> void:
	for one in rows: if one.has("value") and (not page or one.page == page): put(one.id, one.value)
	if keys and page in ["", "keys"]: keys.reset_all()


## The pages that have something on them here: those of `standard` in their order, then a game's own, then the keys.
func pages() -> Array:
	var out := PAGES.filter(func(page): return rows.any(func(one): return one.page == page and shown(one)))
	for one in rows: if one.page not in out and shown(one): out.append(one.page)
	if keys and not keys.rows.is_empty(): out.append("keys")
	return out


static func shown(one: Dictionary) -> bool: return one.get("kind") != "data" and (not one.has("on") or one.on.call())


## Plain data, and only what differs from the first values: whoever never touched a thing gets the better one that a later version may have.
func snapshot() -> Dictionary:
	var out := _foreign.duplicate(true)
	for one in rows:
		if not one.has("value"): continue
		var value = _trial.was if _trial.get("id") == one.id else of(one.id)
		if not _same(value, one.value): out[one.id] = value
	return {"values": out, "keys": keys.changes()} if keys else {"values": out}


## Takes what `snapshot` gave, from whatever version, and applies everything. Gives the ids whose value could not be used: those have their first one.
func restore(data: Dictionary) -> Array:
	var bad := []
	_trial = {}
	_foreign = {}
	var given = data.get("values", {})
	if not given is Dictionary: given = {}
	for one in rows: if one.has("value"): _values[one.id] = one.value
	for named in given:
		var id := str(named)
		var one := row(id)
		if not one.has("value"):
			_foreign[id] = given[named]
			continue
		var fits = _fitting(one, given[named])
		if fits == null: bad.append(id)
		else: _values[id] = fits
	for id in _values: _apply(id)
	if keys:
		var bindings = data.get("keys", {})
		_bound = bindings if bindings is Dictionary else {}
		keys.restore(_bound)
		_bound = keys.changes()
	return bad


func _apply(id: String) -> void:
	var one := row(id)
	if one.has("apply"): one.apply.call(_values[id])


# It also says so when another device is taken in hand.
func _keys_changed() -> void:
	var now: Dictionary = keys.changes()
	if now == _bound: return
	_bound = now
	changed.emit("keys", null)


# The value as this row can have it, or null. JSON has no whole numbers and a slide has steps.
static func _fitting(one: Dictionary, value) -> Variant:
	match one.get("kind", ""):
		"switch", "pick":
			for option in one.of: if _same(option, value): return option
		"slide":
			if (value is float or value is int) and is_finite(value): return clampf(snappedf(value, one.get("step", 0.05)), one.from, one.to)
		"data":
			return one.fits.call(value) if one.has("fits") else value
	return null


static func _same(a, b) -> bool:
	if (a is float or a is int) and (b is float or b is int): return is_equal_approx(a, b)
	return typeof(a) == typeof(b) and a == b
