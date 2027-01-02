extends RefCounted
## What every key, mouse button, gamepad button, trigger and stick does, said once.
## The game asks it what was pressed, released or held, and hints, legends, lesson cards
## and spots draw caps from the same rows for the last used device.
##
##   var keys := Keys.new([
##       {"id": "walk", "keys": [KEY_W, KEY_A, KEY_S, KEY_D], "stick": "left", "says": "Walk", "in": ["foot"], "hint": true},
##       {"id": "enter", "keys": [KEY_F], "pad": [JOY_BUTTON_X], "says": "Get in", "in": ["foot"], "hint": true},
##       {"id": "fire", "keys": [], "mouse": [MOUSE_BUTTON_LEFT], "triggers": [JOY_AXIS_TRIGGER_RIGHT], "says": "Fire", "in": ["foot"]},
##       {"id": "photo", "keys": [KEY_7], "says": "Take a photo", "group": "Picture"}])
##   func _unhandled_input(event):
##       match keys.pressed(event, "foot"):
##           "enter": get_in()
##   walker.step(dt, keys.way("walk", "foot"), ...)
##   legend.show_rows(keys.hint("foot"))
##
## `in` names the states in which it works, all of them if left out. `group` is its heading in the full list, the first state if left out.
## `shift` true for a key/mouse row that needs Shift, false for one that must not have it. `shows` replaces what the keyboard cap says while
## unbound from defaults (`shows_pad` for gamepad). Keys are physical places on the keyboard: a French one shows ZQSD.
## `touch`, `short` and `icon` are for touch.gd, which puts the same rows under the fingers.

signal changed

const STICK_AXES := {
	"left": [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y],
	"right": [JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y],
}
const SHIFTED_CHARS := {
	KEY_EXCLAM: KEY_1, KEY_AT: KEY_2, KEY_NUMBERSIGN: KEY_3, KEY_DOLLAR: KEY_4, KEY_PERCENT: KEY_5,
	KEY_ASCIICIRCUM: KEY_6, KEY_AMPERSAND: KEY_7, KEY_ASTERISK: KEY_8, KEY_PARENLEFT: KEY_9, KEY_PARENRIGHT: KEY_0,
	KEY_UNDERSCORE: KEY_MINUS, KEY_PLUS: KEY_EQUAL, KEY_LESS: KEY_COMMA, KEY_GREATER: KEY_PERIOD,
	KEY_QUESTION: KEY_SLASH, KEY_COLON: KEY_SEMICOLON, KEY_QUOTEDBL: KEY_APOSTROPHE,
	KEY_BRACELEFT: KEY_BRACKETLEFT, KEY_BRACERIGHT: KEY_BRACKETRIGHT, KEY_BAR: KEY_BACKSLASH, KEY_ASCIITILDE: KEY_QUOTELEFT,
}
const MOUSE_NAMES := {
	MOUSE_BUTTON_LEFT: "LMB",
	MOUSE_BUTTON_RIGHT: "RMB",
	MOUSE_BUTTON_MIDDLE: "MMB",
	MOUSE_BUTTON_WHEEL_UP: "Wheel Up",
	MOUSE_BUTTON_WHEEL_DOWN: "Wheel Down",
	MOUSE_BUTTON_WHEEL_LEFT: "Wheel Left",
	MOUSE_BUTTON_WHEEL_RIGHT: "Wheel Right",
	MOUSE_BUTTON_XBUTTON1: "Mouse 4",
	MOUSE_BUTTON_XBUTTON2: "Mouse 5",
}
const PAD_NAMES := {
	"xbox": {
		JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y",
		JOY_BUTTON_BACK: "View", JOY_BUTTON_GUIDE: "Home", JOY_BUTTON_START: "Menu",
		JOY_BUTTON_LEFT_STICK: "LS", JOY_BUTTON_RIGHT_STICK: "RS",
		JOY_BUTTON_LEFT_SHOULDER: "LB", JOY_BUTTON_RIGHT_SHOULDER: "RB",
		JOY_BUTTON_DPAD_UP: "D-Up", JOY_BUTTON_DPAD_DOWN: "D-Down", JOY_BUTTON_DPAD_LEFT: "D-Left", JOY_BUTTON_DPAD_RIGHT: "D-Right",
		JOY_BUTTON_MISC1: "Share",
	},
	"playstation": {
		JOY_BUTTON_A: "Cross", JOY_BUTTON_B: "Circle", JOY_BUTTON_X: "Square", JOY_BUTTON_Y: "Triangle",
		JOY_BUTTON_BACK: "Share", JOY_BUTTON_GUIDE: "Home", JOY_BUTTON_START: "Options",
		JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
		JOY_BUTTON_LEFT_SHOULDER: "L1", JOY_BUTTON_RIGHT_SHOULDER: "R1",
		JOY_BUTTON_DPAD_UP: "D-Up", JOY_BUTTON_DPAD_DOWN: "D-Down", JOY_BUTTON_DPAD_LEFT: "D-Left", JOY_BUTTON_DPAD_RIGHT: "D-Right",
		JOY_BUTTON_MISC1: "Mic", JOY_BUTTON_TOUCHPAD: "Touchpad",
	},
	"nintendo": {
		JOY_BUTTON_A: "B", JOY_BUTTON_B: "A", JOY_BUTTON_X: "Y", JOY_BUTTON_Y: "X",
		JOY_BUTTON_BACK: "-", JOY_BUTTON_GUIDE: "Home", JOY_BUTTON_START: "+",
		JOY_BUTTON_LEFT_STICK: "LS", JOY_BUTTON_RIGHT_STICK: "RS",
		JOY_BUTTON_LEFT_SHOULDER: "L", JOY_BUTTON_RIGHT_SHOULDER: "R",
		JOY_BUTTON_DPAD_UP: "D-Up", JOY_BUTTON_DPAD_DOWN: "D-Down", JOY_BUTTON_DPAD_LEFT: "D-Left", JOY_BUTTON_DPAD_RIGHT: "D-Right",
		JOY_BUTTON_MISC1: "Capture",
	},
	"generic": {
		JOY_BUTTON_A: "B1", JOY_BUTTON_B: "B2", JOY_BUTTON_X: "B3", JOY_BUTTON_Y: "B4",
		JOY_BUTTON_BACK: "Select", JOY_BUTTON_GUIDE: "Guide", JOY_BUTTON_START: "Start",
		JOY_BUTTON_LEFT_STICK: "L3", JOY_BUTTON_RIGHT_STICK: "R3",
		JOY_BUTTON_LEFT_SHOULDER: "L1", JOY_BUTTON_RIGHT_SHOULDER: "R1",
		JOY_BUTTON_DPAD_UP: "D-Up", JOY_BUTTON_DPAD_DOWN: "D-Down", JOY_BUTTON_DPAD_LEFT: "D-Left", JOY_BUTTON_DPAD_RIGHT: "D-Right",
	},
}
const TRIGGER_NAMES := {
	"xbox": {JOY_AXIS_TRIGGER_LEFT: "LT", JOY_AXIS_TRIGGER_RIGHT: "RT"},
	"playstation": {JOY_AXIS_TRIGGER_LEFT: "L2", JOY_AXIS_TRIGGER_RIGHT: "R2"},
	"nintendo": {JOY_AXIS_TRIGGER_LEFT: "ZL", JOY_AXIS_TRIGGER_RIGHT: "ZR"},
	"generic": {JOY_AXIS_TRIGGER_LEFT: "L2", JOY_AXIS_TRIGGER_RIGHT: "R2"},
}
const AXIS_DIR_NAMES := {
	"0-": "LS Left", "0+": "LS Right", "1-": "LS Up", "1+": "LS Down",
	"2-": "RS Left", "2+": "RS Right", "3-": "RS Up", "3+": "RS Down",
}
const FINGER := "finger/"
const FAMILIES := ["xbox", "playstation", "nintendo", "generic"]

static var _joy_wired := false
static var _instances: Array = []

var rows: Array = []
## Last used input device: "keyboard" (keyboard + mouse), "pad" (gamepad) or "touch" (fingers, only with a touch.gd).
var device := "keyboard"
## Most recently active joypad device id, or -1 if none.
var pad_device := -1
## Detected controller family for the active pad: "xbox", "playstation", "nintendo" or "generic".
var pad_family := "generic"
## Keys or tokens that `rebind()` and `restore()` may not assign.
var reserved: Array = [KEY_ESCAPE]
## Radial dead zone for analogue sticks (0..0.99).
var stick_deadzone := 0.2
## Press threshold for triggers and bound directional axes.
var trigger_on := 0.5
## Release threshold for triggers and bound directional axes (hysteresis).
var trigger_off := 0.3
## Net mouse displacement in pixels needed to flip active device from pad to keyboard.
var mouse_switch_px := 48.0
## Axis magnitude needed to flip active device from keyboard to pad (ignores stick drift).
var pad_switch_threshold := 0.5

## There is a touch.gd. From then on a finger is a device of its own, and the mouse that Godot makes out of the first finger is none.
var fingers := false
## What the fingers do for each id, in words: the name of its button, or how its stick is moved. touch.gd keeps it.
var finger_caps := {}

# id -> how far a finger presses it, from 0 to 1, or a Vector2 for a stick: x to the right, y forward.
var _finger := {}
# Godot holds its left mouse button for a finger.
var _mouse_is_finger := false
var _defaults := {}
var _pads := {}
var _mouse_travel := Vector2.ZERO
var _last_sig: Array = []
var _last_pressed: PackedStringArray = PackedStringArray()
var _last_released: PackedStringArray = PackedStringArray()
var _listen := {}


func _init(all: Array, options := {}) -> void:
	if options.has("reserved"): reserved = options.reserved.duplicate()
	if options.has("deadzone"): stick_deadzone = float(options.deadzone)
	if options.has("stick_deadzone"): stick_deadzone = float(options.stick_deadzone)
	if options.has("trigger_on"): trigger_on = float(options.trigger_on)
	if options.has("trigger_off"): trigger_off = float(options.trigger_off)
	if options.has("mouse_switch_px"): mouse_switch_px = float(options.mouse_switch_px)
	if options.has("pad_switch_threshold"): pad_switch_threshold = float(options.pad_switch_threshold)
	for said in all:
		var row: Dictionary = said.duplicate(true)
		assert(row.has_all(["id", "says"]), "A key needs id and says: %s" % [said])
		var triggers: Array = row.get("triggers", [])
		if row.has("trigger"):
			if row.trigger is Array: triggers = row.trigger.duplicate()
			else: triggers = [int(row.trigger)]
			row.erase("trigger")
		row.merge({
			"keys": [],
			"mouse": [],
			"pad": [],
			"triggers": triggers,
			"axes": [],
			"stick": "",
			"in": [],
			"hint": false,
			"locked": false,
			"group": row.get("in", [""])[0].capitalize() if row.get("in") else "Always",
		})
		row["triggers"] = triggers
		rows.append(row)
		_defaults[row.id] = _snapshot(row)
	if not _joy_wired:
		_joy_wired = true
		Input.joy_connection_changed.connect(_on_joy_connection_changed)
	_instances.append(weakref(self))
	for dev in Input.get_connected_joypads():
		var entry := _register_pad(dev, Input.get_joy_name(dev), Input.get_joy_guid(dev))
		if pad_device < 0:
			pad_device = dev
			pad_family = entry.family
	for line in clashes(): push_error(line)


static func _on_joy_connection_changed(dev: int, connected: bool) -> void:
	for i in range(_instances.size() - 1, -1, -1):
		var inst = _instances[i].get_ref()
		if inst == null: _instances.remove_at(i)
		else: inst.joy_changed(dev, connected)


# --- device & hot-plug

func using_pad() -> bool:
	return device == "pad"


func using_touch() -> bool:
	return device == "touch"


## What a finger does now, for touch.gd and tests. 0 or a zero vector lets go. It is a state: whoever waits for a press needs the event as well.
func finger(id: String, to) -> void:
	if to is Vector2 and to == Vector2.ZERO or not to is Vector2 and to <= 0.0: _finger.erase(id)
	else: _finger[id] = to


## The event that goes with it. It runs through the game like a key, and `pressed` and `released` know it. `lost` if the system, a screen or a turned phone took the finger away.
static func finger_event(id: String, down: bool, lost := false) -> InputEventAction:
	var out := InputEventAction.new()
	out.action = FINGER + id
	out.pressed = down
	if lost: out.set_meta("lost", true)
	return out


## True if this ended without the player's will: put the bow down and do not shoot. Only fingers can be lost.
static func lost(event: InputEvent) -> bool:
	return event.has_meta("lost")


func connected_pads() -> Array:
	var out: Array = _pads.keys()
	out.sort()
	return out


func pad_info(dev: int) -> Dictionary:
	if not _pads.has(dev): return {}
	var p: Dictionary = _pads[dev]
	return {"device": dev, "name": p.name, "guid": p.guid, "family": p.family}


## Detects gamepad cap family ("xbox", "playstation", "nintendo", "generic") from Godot's joypad name and SDL/Web GUID.
static func detect_family(joy_name: String, joy_guid := "") -> String:
	var n := joy_name.to_lower()
	var g := joy_guid.to_lower()
	if ("playstation" in n or "dualshock" in n or "dualsense" in n or "ps3" in n or "ps4" in n or "ps5" in n
			or "sony" in n or "vendor: 054c" in n or "054c-" in n or "054c:" in n):
		return "playstation"
	if ("nintendo" in n or "switch" in n or "joy-con" in n or "joycon" in n or "pro controller" in n
			or "wii u" in n or "gamecube" in n or "vendor: 057e" in n or "057e-" in n or "057e:" in n):
		return "nintendo"
	if ("xbox" in n or "xinput" in n or "x-box" in n or "x360" in n or "microsoft" in n
			or "vendor: 045e" in n or "045e-" in n or "045e:" in n):
		return "xbox"
	if "xinput" in g: return "xbox"
	# SDL2/3 32-char hex GUID carries the USB Vendor ID in little-endian at chars 8..11.
	if g.length() >= 12 and g.is_valid_hex_number(false):
		match g.substr(8, 4):
			"4c05": return "playstation"
			"7e05": return "nintendo"
			"5e04": return "xbox"
	return "generic"


func _register_pad(dev: int, joy_name: String, joy_guid: String) -> Dictionary:
	var live := dev in Input.get_connected_joypads()
	var resolved_name := joy_name if not joy_name.is_empty() else (Input.get_joy_name(dev) if live else "")
	var resolved_guid := joy_guid if not joy_guid.is_empty() else (Input.get_joy_guid(dev) if live else "")
	var entry := {
		"name": resolved_name,
		"guid": resolved_guid,
		"family": detect_family(resolved_name, resolved_guid),
		"buttons": {},
		"axes": {},
		"triggers": {},
		"asked": {},
	}
	_pads[dev] = entry
	return entry


## Called automatically on Input.joy_connection_changed, or directly in tests with synthetic names/GUIDs.
func joy_changed(dev: int, connected: bool, joy_name := "", joy_guid := "") -> void:
	var before_device := device
	var before_family := pad_family
	if connected:
		var entry := _register_pad(dev, joy_name, joy_guid)
		if pad_device < 0 or pad_device == dev:
			pad_device = dev
			pad_family = entry.family
	else:
		_pads.erase(dev)
		if pad_device == dev:
			var remaining := connected_pads()
			if remaining.is_empty():
				pad_device = -1
				pad_family = "generic"
				if device == "pad": device = "keyboard"
			else:
				pad_device = int(remaining[0])
				pad_family = _pads[pad_device].family
	if device != before_device or (device == "pad" and pad_family != before_family):
		changed.emit()


func _set_device(next_device: String, next_pad := -1) -> void:
	var before_device := device
	var before_family := pad_family
	device = next_device
	if next_device == "pad":
		_mouse_travel = Vector2.ZERO
		if next_pad >= 0 and _pads.has(next_pad):
			pad_device = next_pad
			pad_family = _pads[next_pad].family
	if device != before_device or pad_family != before_family:
		changed.emit()


## Updates active device and internal pad/trigger state from any InputEvent.
## Ignores stick drift and tiny mouse jitter so hints do not flicker.
func notice(event: InputEvent) -> void:
	_ingest(event)


# --- tokens & normalization

static func _physical_key(event: InputEventKey) -> int:
	if event.physical_keycode != 0: return event.physical_keycode
	var c := code(event)
	return SHIFTED_CHARS.get(c, c)


## The key of an event by its name on this keyboard, the same in a browser as in an app. There Shift and 4 come as "$", and Shift and / as "?".
static func code(event: InputEventKey) -> int:
	if event.unicode == 63 or event.keycode == KEY_QUESTION: return KEY_SLASH
	var letter: bool = event.keycode >= KEY_A and event.keycode <= KEY_Z
	var plain: bool = event.physical_keycode > KEY_SPACE and event.physical_keycode < KEY_A or event.physical_keycode > KEY_Z and event.physical_keycode < 256
	return event.physical_keycode if not event.keycode or plain and not letter else event.keycode


## Plain string token for an InputEvent, or "" if the event is not bindable (e.g. mouse motion or drift).
static func token_of(event: InputEvent, axis_threshold := 0.5) -> String:
	if event is InputEventKey:
		var phys := _physical_key(event)
		if phys == 0: return ""
		if (event.meta_pressed and phys != KEY_META) or (event.ctrl_pressed and phys != KEY_CTRL) or (event.alt_pressed and phys != KEY_ALT):
			return ""
		return "key:%d" % phys
	if event is InputEventMouseButton:
		return "mouse:%d" % event.button_index if event.button_index > 0 else ""
	if event is InputEventJoypadButton:
		return "pad:%d" % event.button_index if event.button_index >= 0 else ""
	if event is InputEventJoypadMotion:
		if event.axis == JOY_AXIS_TRIGGER_LEFT or event.axis == JOY_AXIS_TRIGGER_RIGHT:
			return "axis:%d+" % event.axis if event.axis_value >= axis_threshold else ""
		if absf(event.axis_value) < axis_threshold: return ""
		return "axis:%d%s" % [event.axis, "+" if event.axis_value > 0.0 else "-"]
	return ""


static func token_device(token: String) -> String:
	if token.begins_with("key:") or token.begins_with("mouse:"): return "key"
	if token.begins_with("pad:") or token.begins_with("axis:") or token.begins_with("stick:"): return "pad"
	return ""


static func _valid_token(token: String) -> bool:
	if token.begins_with("key:") or token.begins_with("mouse:") or token.begins_with("pad:"):
		var raw := token.get_slice(":", 1)
		return raw.is_valid_int() and raw.to_int() >= (1 if not token.begins_with("pad:") else 0)
	if token.begins_with("axis:"):
		var raw := token.get_slice(":", 1)
		if raw.length() < 2 or raw[-1] not in ["+", "-"]: return false
		var ax := raw.left(-1)
		return ax.is_valid_int() and ax.to_int() >= 0 and ax.to_int() <= JOY_AXIS_MAX
	if token.begins_with("stick:"):
		var raw := token.get_slice(":", 1)
		return raw in ["left", "right"]
	return false


static func _to_token(what) -> String:
	if what is String: return what if _valid_token(what) else ""
	if what is int: return "key:%d" % what if what >= 32 else ""
	if what is InputEvent: return token_of(what, 0.5)
	return ""


static func _stick_axes(stick) -> Array:
	if stick is String and STICK_AXES.has(stick): return STICK_AXES[stick]
	if stick is Array and stick.size() == 2: return [int(stick[0]), int(stick[1])]
	return []


static func _row_kbm_tokens(row: Dictionary) -> Array:
	var out := []
	for k in row.get("keys", []): out.append("key:%d" % int(k))
	for m in row.get("mouse", []): out.append("mouse:%d" % int(m))
	return out


static func _row_pad_tokens(row: Dictionary) -> Array:
	var out := []
	for b in row.get("pad", []): out.append("pad:%d" % int(b))
	for t in row.get("triggers", []): out.append("axis:%d+" % int(t))
	for a in row.get("axes", []):
		if a is Array and a.size() >= 2:
			out.append("axis:%d%s" % [int(a[0]), "+" if int(a[1]) >= 0 else "-"])
	return out


static func _row_pad_clash_tokens(row: Dictionary) -> Array:
	var out := _row_pad_tokens(row)
	var axes := _stick_axes(row.get("stick", ""))
	if axes.size() == 2:
		for ax in axes:
			for sign in ["-", "+"]:
				var tok := "axis:%d%s" % [ax, sign]
				if not out.has(tok): out.append(tok)
	return out


static func _snapshot(row: Dictionary) -> Dictionary:
	return {
		"keys": row["keys"].duplicate(),
		"mouse": row["mouse"].duplicate(),
		"pad": row["pad"].duplicate(),
		"triggers": row["triggers"].duplicate(),
		"axes": row["axes"].duplicate(true),
		"stick": row["stick"].duplicate() if row["stick"] is Array else row["stick"],
	}


static func _apply_side_tokens(row: Dictionary, side: String, tokens: Array, stick_val = "") -> void:
	if side == "key":
		var keys_out := []
		var mouse_out := []
		for tok in tokens:
			if tok.begins_with("key:"): keys_out.append(tok.get_slice(":", 1).to_int())
			elif tok.begins_with("mouse:"): mouse_out.append(tok.get_slice(":", 1).to_int())
		row["keys"] = keys_out
		row["mouse"] = mouse_out
	else:
		var pad_out := []
		var trig_out := []
		var axes_out := []
		var new_stick = stick_val
		for tok in tokens:
			if tok.begins_with("pad:"):
				pad_out.append(tok.get_slice(":", 1).to_int())
			elif tok.begins_with("axis:"):
				var raw: String = tok.get_slice(":", 1)
				var ax := raw.left(-1).to_int()
				var dir := 1 if raw.ends_with("+") else -1
				if (ax == JOY_AXIS_TRIGGER_LEFT or ax == JOY_AXIS_TRIGGER_RIGHT) and dir > 0:
					trig_out.append(ax)
				else:
					axes_out.append([ax, dir])
			elif tok.begins_with("stick:"):
				new_stick = tok.get_slice(":", 1)
		row["pad"] = pad_out
		row["triggers"] = trig_out
		row["axes"] = axes_out
		row["stick"] = new_stick.duplicate() if new_stick is Array else new_stick


func _kbm_is_default(row: Dictionary) -> bool:
	var d: Dictionary = _defaults.get(row.id, {})
	return row.get("keys", []) == d.get("keys", []) and row.get("mouse", []) == d.get("mouse", [])


func _pad_is_default(row: Dictionary) -> bool:
	var d: Dictionary = _defaults.get(row.id, {})
	return (row.get("pad", []) == d.get("pad", [])
		and row.get("triggers", []) == d.get("triggers", [])
		and row.get("axes", []) == d.get("axes", [])
		and row.get("stick", "") == d.get("stick", ""))


# --- event ingestion (idempotent per event)

func _event_sig(event: InputEvent) -> Array:
	if event is InputEventKey:
		return [event.get_instance_id(), 1, event.physical_keycode, event.keycode, event.unicode, event.pressed, event.echo, event.shift_pressed, event.ctrl_pressed, event.alt_pressed, event.meta_pressed]
	if event is InputEventMouseButton:
		return [event.get_instance_id(), 2, event.button_index, event.pressed, event.shift_pressed]
	if event is InputEventMouseMotion:
		return [event.get_instance_id(), 3, event.relative]
	if event is InputEventJoypadButton:
		return [event.get_instance_id(), 4, event.device, event.button_index, event.pressed]
	if event is InputEventJoypadMotion:
		return [event.get_instance_id(), 5, event.device, event.axis, event.axis_value]
	if event is InputEventAction:
		return [event.get_instance_id(), 6, event.action, event.pressed]
	if event is InputEventScreenTouch:
		return [event.get_instance_id(), 7, event.index, event.pressed]
	return [event.get_instance_id(), 0]


func _ingest(event: InputEvent) -> void:
	if event == null: return
	var sig := _event_sig(event)
	if sig == _last_sig: return
	_last_sig = sig
	_last_pressed = PackedStringArray()
	_last_released = PackedStringArray()

	if event is InputEventAction:
		var said := String(event.action)
		if said.begins_with(FINGER): (_last_pressed if event.pressed else _last_released).append(said)
		return

	if fingers:
		if event is InputEventScreenTouch:
			if event.pressed and not event.canceled: _set_device("touch")
			return
		if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
			if event is InputEventMouseButton: _mouse_is_finger = event.pressed
			return

	if event is InputEventKey:
		if event.pressed and not event.echo:
			_set_device("keyboard")
		var phys := _physical_key(event)
		if phys != 0:
			var tok := "key:%d" % phys
			if event.pressed and not event.echo:
				if not ((event.meta_pressed and phys != KEY_META) or (event.ctrl_pressed and phys != KEY_CTRL) or (event.alt_pressed and phys != KEY_ALT)):
					_last_pressed.append(tok)
					if (event.unicode == 63 or event.keycode == KEY_QUESTION) and phys != KEY_SLASH:
						_last_pressed.append("key:%d" % KEY_SLASH)
			elif not event.pressed:
				_last_released.append(tok)
				if (event.unicode == 63 or event.keycode == KEY_QUESTION) and phys != KEY_SLASH:
					_last_released.append("key:%d" % KEY_SLASH)
		return

	if event is InputEventMouseButton:
		_mouse_is_finger = false
		if event.pressed and not event.is_echo():
			_set_device("keyboard")
			_last_pressed.append("mouse:%d" % event.button_index)
		elif not event.pressed:
			_last_released.append("mouse:%d" % event.button_index)
		return

	if event is InputEventMouseMotion:
		if device != "keyboard":
			_mouse_travel += event.relative
			if event.relative.length() >= mouse_switch_px or _mouse_travel.length() >= mouse_switch_px:
				_mouse_travel = Vector2.ZERO
				_set_device("keyboard")
		return

	if event is InputEventJoypadButton:
		var dev := event.device
		if not _pads.has(dev): _register_pad(dev, "", "")
		_pads[dev].buttons[event.button_index] = event.pressed
		var tok := "pad:%d" % event.button_index
		if event.pressed:
			_set_device("pad", dev)
			_last_pressed.append(tok)
		else:
			_last_released.append(tok)
		return

	if event is InputEventJoypadMotion:
		var dev := event.device
		if not _pads.has(dev): _register_pad(dev, "", "")
		var pad_state: Dictionary = _pads[dev]
		pad_state.axes[event.axis] = event.axis_value
		if absf(event.axis_value) >= pad_switch_threshold:
			_set_device("pad", dev)
		# Hysteresis update for triggers (positive only) and signed stick axes (+ and -).
		var dirs := [1] if (event.axis == JOY_AXIS_TRIGGER_LEFT or event.axis == JOY_AXIS_TRIGGER_RIGHT) else [1, -1]
		for dir in dirs:
			var tok := "axis:%d%s" % [event.axis, "+" if dir > 0 else "-"]
			var val: float = event.axis_value * float(dir)
			var was: bool = pad_state.triggers.get(tok, false)
			if not was and val >= trigger_on:
				pad_state.triggers[tok] = true
				_last_pressed.append(tok)
			elif was and val <= trigger_off:
				pad_state.triggers[tok] = false
				_last_released.append(tok)


# --- clashes & lookup

## Two things on one key, mouse button, pad button, trigger or stick at one time.
func clashes() -> PackedStringArray:
	var out := PackedStringArray()
	for i in rows.size():
		for k in i:
			var a: Dictionary = rows[k]
			var b: Dictionary = rows[i]
			if a.id == b.id: out.append("Two rows are called %s" % a.id)
			var together: bool = a["in"].is_empty() or b["in"].is_empty() or a["in"].any(func(s): return b["in"].has(s))
			if not together: continue
			var apart: bool = a.has("shift") and b.has("shift") and a.shift != b.shift
			if not apart:
				for key in a["keys"]:
					if b["keys"].has(key):
						out.append("%s and %s are both on %s" % [a.id, b.id, OS.get_keycode_string(key)])
				for btn in a["mouse"]:
					if b["mouse"].has(btn):
						out.append("%s and %s are both on %s" % [a.id, b.id, token_label("mouse:%d" % btn)])
			var a_pad := _row_pad_clash_tokens(a)
			var b_pad := _row_pad_clash_tokens(b)
			for tok in a_pad:
				if b_pad.has(tok):
					out.append("%s and %s are both on %s" % [a.id, b.id, token_label(tok, pad_family)])
	return out


func _find_row(id: String) -> Dictionary:
	for row in rows:
		if row.id == id: return row
	return {}


func _row(id: String) -> Dictionary:
	var found := _find_row(id)
	if found.is_empty(): push_error("No key called " + id)
	return found


func _works(row: Dictionary, state: String) -> bool:
	return row["in"].is_empty() or row["in"].has(state)


func _row_matches_token(row: Dictionary, tok: String, event: InputEvent) -> bool:
	if tok.begins_with(FINGER): return tok == FINGER + row.id
	if tok.begins_with("key:"):
		if not (event is InputEventKey): return false
		var key_code := tok.get_slice(":", 1).to_int()
		return row["keys"].has(key_code) and row.get("shift", event.shift_pressed) == event.shift_pressed
	if tok.begins_with("mouse:"):
		if not (event is InputEventMouseButton): return false
		var btn := tok.get_slice(":", 1).to_int()
		return row["mouse"].has(btn) and row.get("shift", event.shift_pressed) == event.shift_pressed
	if tok.begins_with("pad:"):
		var btn := tok.get_slice(":", 1).to_int()
		return row["pad"].has(btn)
	if tok.begins_with("axis:"):
		return _row_pad_tokens(row).has(tok)
	return false


## The id of what a key, mouse, gamepad button or trigger press asks for, or "". Held inputs do not repeat.
func pressed(event: InputEvent, state: String) -> String:
	_ingest(event)
	if _last_pressed.is_empty(): return ""
	for tok in _last_pressed:
		for row in rows:
			if _works(row, state) and _row_matches_token(row, tok, event):
				return row.id
	return ""


## The id of what was just released (when no other binding or pad still holds it), or "".
## The end of a finger is told in every state: a change of state is often what ended it, and whoever heard the press has to hear it.
func released(event: InputEvent, state: String) -> String:
	_ingest(event)
	if _last_released.is_empty(): return ""
	for tok in _last_released:
		for row in rows:
			if (_works(row, state) or tok.begins_with(FINGER)) and _row_matches_token(row, tok, event):
				if not _row_held_any(row): return row.id
	return ""


func _mouse_held(btn: int) -> bool:
	return not _mouse_is_finger and not (device == "touch") and Input.is_mouse_button_pressed(btn as MouseButton)


static func _shifted(row: Dictionary) -> bool:
	return not row.has("shift") or row.shift == Input.is_physical_key_pressed(KEY_SHIFT)


func _pad_button_held(dev: int, btn: int) -> bool:
	if dev in Input.get_connected_joypads():
		return Input.is_joy_button_pressed(dev, btn as JoyButton)
	return _pads.has(dev) and _pads[dev].buttons.get(btn, false)


func _pad_axis_value(dev: int, axis: int) -> float:
	if dev in Input.get_connected_joypads():
		return Input.get_joy_axis(dev, axis as JoyAxis)
	return float(_pads[dev].axes.get(axis, 0.0)) if _pads.has(dev) else 0.0


func _pad_trigger_held(dev: int, axis: int, dir: int) -> bool:
	if not _pads.has(dev): return false
	var pad_state: Dictionary = _pads[dev]
	var tok := "axis:%d%s" % [axis, "+" if dir > 0 else "-"]
	if dev in Input.get_connected_joypads():
		# A memory of its own: if asking changed what events compare with, the next `pressed` would miss the press.
		var was: bool = pad_state.asked.get(tok, false)
		pad_state.asked[tok] = Input.get_joy_axis(dev, axis as JoyAxis) * float(dir) > (trigger_off if was else trigger_on - 0.0001)
		return pad_state.asked[tok]
	return pad_state.triggers.get(tok, false)


func _stick_vector_for_pad(dev: int, axes: Array, dz: float) -> Vector2:
	var raw := Vector2(_pad_axis_value(dev, axes[0]), -_pad_axis_value(dev, axes[1]))
	var mag := raw.length()
	var dead := clampf(dz, 0.0, 0.99)
	if mag <= dead: return Vector2.ZERO
	var scaled := minf((mag - dead) / (1.0 - dead), 1.0)
	return (raw / mag) * scaled


func _row_held_any(row: Dictionary) -> bool:
	if _finger.has(row.id): return true
	if _shifted(row):
		if row["keys"].any(Input.is_physical_key_pressed): return true
		if row["mouse"].any(_mouse_held): return true
	for dev in _pads:
		for btn in row["pad"]:
			if _pad_button_held(dev, int(btn)): return true
		for t in row["triggers"]:
			if _pad_trigger_held(dev, int(t), 1): return true
		for a in row["axes"]:
			if a is Array and a.size() >= 2 and _pad_trigger_held(dev, int(a[0]), int(a[1])): return true
		var s_axes := _stick_axes(row.get("stick", ""))
		if s_axes.size() == 2:
			var dz := float(row.get("deadzone", stick_deadzone))
			if _stick_vector_for_pad(dev, s_axes, dz) != Vector2.ZERO: return true
	return false


func held(id: String, state: String) -> bool:
	var row := _row(id)
	return not row.is_empty() and _works(row, state) and _row_held_any(row)


## Analogue strength in [0, 1] for keys, mouse, pad buttons, triggers, axes or sticks.
func strength(id: String, state: String) -> float:
	var row := _row(id)
	if row.is_empty() or not _works(row, state): return 0.0
	if _shifted(row):
		if row["keys"].any(Input.is_physical_key_pressed): return 1.0
		if row["mouse"].any(_mouse_held): return 1.0
	var by_finger = _finger.get(id, 0.0)
	var best: float = by_finger.length() if by_finger is Vector2 else float(by_finger)
	for dev in _pads:
		for btn in row["pad"]:
			if _pad_button_held(dev, int(btn)): return 1.0
		for t in row["triggers"]:
			best = maxf(best, clampf(_pad_axis_value(dev, int(t)), 0.0, 1.0))
		for a in row["axes"]:
			if a is Array and a.size() >= 2:
				best = maxf(best, clampf(_pad_axis_value(dev, int(a[0])) * float(a[1]), 0.0, 1.0))
		var s_axes := _stick_axes(row.get("stick", ""))
		if s_axes.size() == 2:
			var dz := float(row.get("deadzone", stick_deadzone))
			best = maxf(best, _stick_vector_for_pad(dev, s_axes, dz).length())
	return best


## For four keys (forward, left, back, right), four pad buttons, or an analogue stick:
## x to the right and y forward, from -1 to 1. Analogue sticks apply radial dead zone and clamp diagonal length to 1.
func way(id: String, state: String) -> Vector2:
	var row := _row(id)
	if row.is_empty() or not _works(row, state): return Vector2.ZERO
	var kb := Vector2.ZERO
	if row["keys"].size() == 4 and _shifted(row):
		var on: Array = row["keys"].map(func(k): return int(Input.is_physical_key_pressed(k)))
		kb = Vector2(on[3] - on[1], on[0] - on[2])
	var pad_vec: Vector2 = _finger[id] if _finger.get(id) is Vector2 else Vector2.ZERO
	var s_axes := _stick_axes(row.get("stick", ""))
	var dz := float(row.get("deadzone", stick_deadzone))
	for dev in _pads:
		if s_axes.size() == 2:
			var v := _stick_vector_for_pad(dev, s_axes, dz)
			if v.length_squared() > pad_vec.length_squared(): pad_vec = v
		if row["pad"].size() == 4:
			var b: Array = row["pad"]
			var d := Vector2(int(_pad_button_held(dev, b[3])) - int(_pad_button_held(dev, b[1])),
				int(_pad_button_held(dev, b[0])) - int(_pad_button_held(dev, b[2])))
			if d.length() > 1.0: d = d.normalized()
			if d.length_squared() > pad_vec.length_squared(): pad_vec = d
	if kb != Vector2.ZERO and pad_vec == Vector2.ZERO: return kb
	if pad_vec != Vector2.ZERO and kb == Vector2.ZERO: return pad_vec
	return pad_vec if pad_vec.length_squared() > kb.length_squared() else kb


# --- caps, hints & guide

static func _name(key: int) -> String:
	if key == KEY_ALT and OS.get_name() == "macOS": return "Option"
	var label := 0
	# A browser does not tell what is printed on a key, and complains about each question.
	if not OS.has_feature("web") and DisplayServer.get_name() not in ["headless", "web"]:
		label = DisplayServer.keyboard_get_label_from_physical(key)
	return OS.get_keycode_string(label if label else key).replace("Escape", "Esc").replace("Slash", "/").replace("Comma", ",").replace("Period", ".")


## Formats a canonical token string into its cap text for the given pad family.
static func token_label(token: String, family := "generic") -> String:
	var fam := family if family in FAMILIES else "generic"
	var kind := token.get_slice(":", 0)
	var raw := token.get_slice(":", 1)
	match kind:
		"key": return _name(raw.to_int())
		"mouse": return MOUSE_NAMES.get(raw.to_int(), "Mouse " + raw)
		"pad": return PAD_NAMES[fam].get(raw.to_int(), "Pad " + raw)
		"axis":
			var ax := raw.left(-1).to_int()
			if (ax == JOY_AXIS_TRIGGER_LEFT or ax == JOY_AXIS_TRIGGER_RIGHT) and raw.ends_with("+"):
				return TRIGGER_NAMES[fam].get(ax, "Axis " + raw)
			return AXIS_DIR_NAMES.get(raw, "Axis " + raw)
		"stick":
			if raw == "left": return "L Stick"
			if raw == "right": return "R Stick"
			return "Stick"
	return ""


## Formats an InputEvent or token string for display using the active (or given) pad family.
func label_of(what, family := "") -> String:
	var tok := _to_token(what)
	if tok.is_empty(): return ""
	return token_label(tok, family if not family.is_empty() else pad_family)


func _cap_kbm(row: Dictionary) -> String:
	if row.has("shows") and _kbm_is_default(row): return str(row.shows)
	var names := []
	for k in row["keys"]: names.append(_name(int(k)))
	for m in row["mouse"]: names.append(token_label("mouse:%d" % int(m)))
	if names.is_empty(): return ""
	return ("Shift " if row.get("shift", false) else "") + ("" if names.size() == 4 and names.all(func(n): return n.length() == 1) else " ").join(names)


func _cap_pad(row: Dictionary, fam: String) -> String:
	if row.has("shows_pad") and _pad_is_default(row): return str(row.shows_pad)
	var s = row.get("stick", "")
	if s is String and s in ["left", "right"]: return token_label("stick:" + s, fam)
	if s is Array and s.size() == 2:
		if s == STICK_AXES.left: return "L Stick"
		if s == STICK_AXES.right: return "R Stick"
		return "Stick"
	if row["pad"].size() == 4 and row["pad"] == [JOY_BUTTON_DPAD_UP, JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_DPAD_DOWN, JOY_BUTTON_DPAD_RIGHT]:
		return "D-Pad"
	var toks := _row_pad_tokens(row)
	if toks.is_empty(): return ""
	var names := toks.map(func(t): return token_label(t, fam))
	return " ".join(names)


## What the cap says for `id` on the active device (or on `for_device`: "key", "pad", "touch", a family name, or "key:N"/"pad:N").
## Returns "" quietly if `id` is unknown so `keys.cap` can be passed directly to Loc, LessonCard and Spots.
func cap(id: String, for_device := "") -> String:
	var row := _find_row(id)
	if row.is_empty(): return ""
	if for_device.contains(":"):
		var parts := for_device.split(":")
		var side := parts[0]
		var idx := parts[1].to_int() if parts.size() > 1 and parts[1].is_valid_int() else -1
		var toks := _row_kbm_tokens(row) if side == "key" else _row_pad_tokens(row)
		return token_label(toks[idx], pad_family) if idx >= 0 and idx < toks.size() else ""
	if for_device in ["key", "keyboard"]: return _cap_kbm(row)
	if for_device == "pad": return _cap_pad(row, pad_family)
	if for_device in FAMILIES: return _cap_pad(row, for_device)
	if for_device == "touch": return finger_caps.get(id, "")
	if device == "touch" and finger_caps.has(id): return finger_caps[id]
	if device == "pad":
		var p := _cap_pad(row, pad_family)
		return p if not p.is_empty() else _cap_kbm(row)
	return _cap_kbm(row)


## The few that matter now, for legend.gd. `also` puts a row in front, such as what can be used here: ["E", "Order"].
## Under a finger a button that already bears these words is left out: it says so itself.
func hint(state: String, also := []) -> Array:
	var few := rows.filter(func(r): return r.hint and _works(r, state) and not (device == "touch" and finger_caps.has(r.id) and r.get("short", r.says) in ["", r.says] and _on_button(r, state))).map(func(r): return [cap(r.id), r.says])
	return ([[also]] if also else []) + ([few] if few else [])


static func _on_button(row: Dictionary, state: String) -> bool:
	var to = row.get("touch", "")
	if to is Dictionary: to = to.get(state, "")
	return (to if to is Array else [to]).any(func(seat): return seat in ["main", "near", "far", "side", "top"])


## All of them under their headings, side by side, for a legend with `columns`. `words` may replace what a row says, by id, such as "Lamps · On".
func guide(words := {}, for_device := "") -> Array:
	var groups_map := {}
	for row in rows:
		if not groups_map.has(row.group): groups_map[row.group] = [["", String(row.group).to_upper(), 1.0]]
		groups_map[row.group].append([cap(row.id, for_device), words.get(row.id, row.says)])
	var out := []
	if groups_map.is_empty(): return out
	var most: int = groups_map.values().map(func(g): return g.size()).max()
	for i in most: out.append(groups_map.values().map(func(g): return g[i] if i < g.size() else ["", ""]))
	return out


func groups() -> Array:
	var out := []
	for row in rows:
		if not out.has(row.group): out.append(row.group)
	return out


# --- rebinding, clashes, reset, persistence & listen

func is_reserved(what) -> bool:
	var tok := _to_token(what)
	if tok.is_empty(): return false
	for item in reserved:
		if _to_token(item) == tok: return true
	return false


func _parse_slot(slot, tok: String) -> Dictionary:
	if slot is int:
		if slot < 0: return {}
		var side := token_device(tok) if not tok.is_empty() else "key"
		return {"side": side, "index": slot}
	if slot is String:
		var s: String = slot
		if s in ["key", "keyboard"]: return {"side": "key", "index": -1}
		if s == "pad": return {"side": "pad", "index": -1}
		if s.contains(":"):
			var parts := s.split(":")
			if parts.size() == 2 and parts[0] in ["key", "pad"] and parts[1].is_valid_int() and parts[1].to_int() >= 0:
				return {"side": parts[0], "index": parts[1].to_int()}
	return {}


static func _rows_overlap(a: Dictionary, b: Dictionary, side: String) -> bool:
	var together: bool = a["in"].is_empty() or b["in"].is_empty() or a["in"].any(func(s): return b["in"].has(s))
	if not together: return false
	if side == "key":
		var apart: bool = a.has("shift") and b.has("shift") and a.shift != b.shift
		if apart: return false
	return true


func _clash_list(row: Dictionary, side: String, index: int, tok: String) -> Array:
	var out := []
	# Check internal clash inside the same row (e.g. binding Forward to Left's key on a 4-way row).
	if index >= 0:
		var own := _row_kbm_tokens(row) if side == "key" else _row_pad_tokens(row)
		for i in own.size():
			if i != index and own[i] == tok:
				out.append({"id": row.id, "says": row.says, "slot": "%s:%d" % [side, i], "token": tok, "cap": token_label(tok, pad_family), "self": true, "index": i})
	for other in rows:
		if other.id == row.id: continue
		if not _rows_overlap(row, other, side): continue
		var o_toks := _row_kbm_tokens(other) if side == "key" else _row_pad_clash_tokens(other)
		if o_toks.has(tok):
			out.append({"id": other.id, "says": other.says, "slot": side, "token": tok, "cap": token_label(tok, pad_family), "self": false})
	return out


## Read-only clash report for binding `event` to `(id, slot)` under the existing `in` and `shift` rules.
func conflicts(id: String, slot, event: InputEvent) -> Array:
	var row := _find_row(id)
	if row.is_empty() or event == null: return []
	var tok := token_of(event, trigger_on)
	if tok.is_empty(): return []
	var parsed := _parse_slot(slot, tok)
	if parsed.is_empty() or parsed.side != token_device(tok): return []
	return _clash_list(row, parsed.side, parsed.index, tok)


func _side_has_clash_with(row: Dictionary, side: String, tok: String, ignore_ids: Array) -> bool:
	for other in rows:
		if other.id == row.id or ignore_ids.has(other.id): continue
		if not _rows_overlap(row, other, side): continue
		var o_toks := _row_kbm_tokens(other) if side == "key" else _row_pad_clash_tokens(other)
		if o_toks.has(tok): return true
	return false


## way() reads exactly four physical keys or four pad buttons, in order.
func _four(id: String, side: String) -> bool:
	return _defaults[id]["keys" if side == "key" else "pad"].size() == 4


func _can_replace(id: String, side: String, token: String) -> bool:
	return not _four(id, side) or token.begins_with(side + ":")


## Rebinds `(id, slot)` to `event` (or unbinds when `event == null`).
## `slot`: "key", "pad", "key:N", "pad:N", or int index N. `on_clash`: "refuse" (default), "swap", or "take".
## "take" refuses to take one of four walking keys from another row: offer "swap" there.
func rebind(id: String, slot, event: InputEvent, on_clash := "refuse") -> Dictionary:
	var row := _find_row(id)
	if row.is_empty(): return {"ok": false, "why": "unknown", "clashes": [], "swapped": []}
	if row.get("locked", false): return {"ok": false, "why": "locked", "clashes": [], "swapped": []}

	if event == null:
		var parsed_empty := _parse_slot(slot, "")
		if parsed_empty.is_empty() or _four(id, parsed_empty.side): return {"ok": false, "why": "wrong_slot", "clashes": [], "swapped": []}
		var cur_toks := _row_kbm_tokens(row) if parsed_empty.side == "key" else _row_pad_tokens(row)
		if parsed_empty.index < 0:
			if cur_toks.is_empty() and (parsed_empty.side == "key" or _stick_axes(row.get("stick", "")).is_empty()):
				return {"ok": true, "clashes": [], "swapped": []}
			_apply_side_tokens(row, parsed_empty.side, [], "")
		else:
			if parsed_empty.index >= cur_toks.size(): return {"ok": false, "why": "wrong_slot", "clashes": [], "swapped": []}
			cur_toks.remove_at(parsed_empty.index)
			_apply_side_tokens(row, parsed_empty.side, cur_toks, row.get("stick", "") if parsed_empty.side == "pad" else "")
		changed.emit()
		return {"ok": true, "clashes": [], "swapped": []}

	var tok := token_of(event, trigger_on)
	if tok.is_empty(): return {"ok": false, "why": "invalid", "clashes": [], "swapped": []}
	var parsed := _parse_slot(slot, tok)
	if parsed.is_empty() or parsed.side != token_device(tok):
		return {"ok": false, "why": "wrong_slot", "clashes": [], "swapped": []}
	if is_reserved(tok):
		return {"ok": false, "why": "reserved", "clashes": [], "swapped": []}

	var side: String = parsed.side
	var idx: int = parsed.index
	if _four(id, side) and (idx < 0 or idx >= 4 or not _can_replace(id, side, tok)):
		return {"ok": false, "why": "wrong_slot", "clashes": [], "swapped": []}
	var cur := _row_kbm_tokens(row) if side == "key" else _row_pad_tokens(row)
	var prev_tok := ""
	if idx >= 0:
		if idx < cur.size(): prev_tok = cur[idx]
		if prev_tok == tok: return {"ok": true, "clashes": [], "swapped": []}
	else:
		if cur.size() == 1 and cur[0] == tok and (side == "key" or _stick_axes(row.get("stick", "")).is_empty()):
			return {"ok": true, "clashes": [], "swapped": []}
		if not cur.is_empty(): prev_tok = cur[0]

	var clash_list := _clash_list(row, side, idx, tok)
	var swapped := []
	if not clash_list.is_empty():
		if on_clash == "refuse":
			return {"ok": false, "why": "clash", "clashes": clash_list, "swapped": []}
		for c in clash_list:
			if not c.self and _find_row(c.id).get("locked", false):
				return {"ok": false, "why": "locked", "clashes": clash_list, "swapped": []}
		if on_clash == "swap":
			if prev_tok.is_empty() or is_reserved(prev_tok):
				return {"ok": false, "why": "clash", "clashes": clash_list, "swapped": []}
			# Verify every clashing row can legally take `prev_tok` without creating a new clash.
			var other_rows := []
			for c in clash_list:
				if c.self: continue
				var o := _find_row(c.id)
				# Cannot swap a single axis into a stick-only binding cleanly.
				if not _can_replace(o.id, side, prev_tok) or (side == "pad" and not _row_pad_tokens(o).has(tok)):
					return {"ok": false, "why": "clash", "clashes": clash_list, "swapped": []}
				other_rows.append(o)
			# Ensure two clashing rows don't overlap each other if both receive prev_tok.
			for i in other_rows.size():
				for j in i:
					if _rows_overlap(other_rows[i], other_rows[j], side):
						return {"ok": false, "why": "clash", "clashes": clash_list, "swapped": []}
			for o in other_rows:
				if _side_has_clash_with(o, side, prev_tok, [row.id]):
					return {"ok": false, "why": "clash", "clashes": clash_list, "swapped": []}
			# Commit swaps atomically.
			for c in clash_list:
				if c.self:
					cur[c.index] = prev_tok
					swapped.append(row.id)
				else:
					var o := _find_row(c.id)
					var o_toks := _row_kbm_tokens(o) if side == "key" else _row_pad_tokens(o)
					for i in o_toks.size():
						if o_toks[i] == tok: o_toks[i] = prev_tok
					_apply_side_tokens(o, side, o_toks, o.get("stick", "") if side == "pad" else "")
					swapped.append(o.id)
		elif on_clash == "take":
			for c in clash_list:
				if not c.self and _four(c.id, side):
					return {"ok": false, "why": "clash", "clashes": clash_list, "swapped": []}
			for c in clash_list:
				if c.self:
					cur[c.index] = prev_tok if not prev_tok.is_empty() else ""
				else:
					var o := _find_row(c.id)
					var o_toks := _row_kbm_tokens(o) if side == "key" else _row_pad_tokens(o)
					o_toks = o_toks.filter(func(t): return t != tok)
					var keep_stick = o.get("stick", "") if side == "pad" else ""
					if side == "pad" and not _stick_axes(keep_stick).is_empty() and _row_pad_clash_tokens({"stick": keep_stick}).has(tok):
						keep_stick = ""
					_apply_side_tokens(o, side, o_toks, keep_stick)
		else:
			return {"ok": false, "why": "clash", "clashes": clash_list, "swapped": []}

	if idx >= 0:
		while cur.size() <= idx: cur.append("")
		cur[idx] = tok
		cur = cur.filter(func(t): return t != "")
		_apply_side_tokens(row, side, cur, row.get("stick", "") if side == "pad" else "")
	else:
		_apply_side_tokens(row, side, [tok], "")
	changed.emit()
	return {"ok": true, "why": "", "clashes": clash_list, "swapped": swapped}


func _copy_defaults_side(row: Dictionary, side: String) -> void:
	var d: Dictionary = _defaults[row.id]
	if side == "key":
		row["keys"] = d["keys"].duplicate()
		row["mouse"] = d["mouse"].duplicate()
	else:
		row["pad"] = d["pad"].duplicate()
		row["triggers"] = d["triggers"].duplicate()
		row["axes"] = d["axes"].duplicate(true)
		row["stick"] = d["stick"].duplicate() if d["stick"] is Array else d["stick"]


## Resets one row back to its defaults (for "key", "pad", or both when `slot == ""`).
## Resolves clashes with other rows by swapping when safe, otherwise clearing the displaced token.
func reset(id: String, slot := "") -> Dictionary:
	var row := _find_row(id)
	if row.is_empty() or not _defaults.has(id): return {"ok": false, "moved": []}
	var d: Dictionary = _defaults[id]
	var sides := [slot] if slot in ["key", "pad"] else ["key", "pad"]
	var moved := []
	var did_change := false
	for side in sides:
		var was_default := _kbm_is_default(row) if side == "key" else _pad_is_default(row)
		if was_default: continue
		var prev_toks := _row_kbm_tokens(row) if side == "key" else _row_pad_tokens(row)
		var want_toks := _row_kbm_tokens(d) if side == "key" else _row_pad_clash_tokens(d)
		for tok in want_toks:
			for other in rows:
				if other.id == id or not _rows_overlap(row, other, side): continue
				var o_toks := _row_kbm_tokens(other) if side == "key" else _row_pad_clash_tokens(other)
				if not o_toks.has(tok): continue
				if other.get("locked", false): continue
				var real_toks := _row_kbm_tokens(other) if side == "key" else _row_pad_tokens(other)
				var swapped_one := false
				if prev_toks.size() == 1 and real_toks.has(tok) and _can_replace(other.id, side, prev_toks[0]) and not is_reserved(prev_toks[0]) and not _side_has_clash_with(other, side, prev_toks[0], [id]):
					for i in real_toks.size():
						if real_toks[i] == tok: real_toks[i] = prev_toks[0]
					_apply_side_tokens(other, side, real_toks, other.get("stick", "") if side == "pad" else "")
					swapped_one = true
				if not swapped_one and _four(other.id, side):
					_copy_defaults_side(other, side)
				elif not swapped_one:
					real_toks = real_toks.filter(func(t): return t != tok)
					var keep_stick = other.get("stick", "") if side == "pad" else ""
					if side == "pad" and not _stick_axes(keep_stick).is_empty() and _row_pad_clash_tokens({"stick": keep_stick}).has(tok):
						keep_stick = ""
					_apply_side_tokens(other, side, real_toks, keep_stick)
				moved.append(other.id)
		_copy_defaults_side(row, side)
		did_change = true
	if did_change: changed.emit()
	return {"ok": true, "moved": moved}


func reset_all() -> void:
	var did_change := false
	for row in rows:
		if not _kbm_is_default(row) or not _pad_is_default(row):
			_copy_defaults_side(row, "key")
			_copy_defaults_side(row, "pad")
			did_change = true
	if did_change: changed.emit()


func is_changed(id := "") -> bool:
	if not id.is_empty():
		var row := _find_row(id)
		return not row.is_empty() and (not _kbm_is_default(row) or not _pad_is_default(row))
	for row in rows:
		if not _kbm_is_default(row) or not _pad_is_default(row): return true
	return false


## Sparse plain-data diff of modified bindings only, keyed by physical keycode.
## Safe for JSON, ConfigFile and Keep. Survives rows being added or removed later.
func changes() -> Dictionary:
	var out := {}
	for row in rows:
		var diff := {}
		if not _kbm_is_default(row):
			diff["key"] = _row_kbm_tokens(row)
		if not _pad_is_default(row):
			var p_toks := _row_pad_tokens(row)
			var s = row.get("stick", "")
			if s is String and s in ["left", "right"]: p_toks.append("stick:" + s)
			diff["pad"] = p_toks
		if not diff.is_empty(): out[row.id] = diff
	return out


## Restores bindings from plain data written by `changes()`.
## Ignores removed rows, keeps newly added rows, rejects malformed/reserved entries, and guarantees zero clashes.
func restore(data: Dictionary) -> Dictionary:
	var applied := []
	var dropped := []
	var unknown := []
	# Reset to defaults quietly first.
	for row in rows:
		_copy_defaults_side(row, "key")
		_copy_defaults_side(row, "pad")

	var touched := {}
	for id in data:
		if not (id is String): continue
		var row := _find_row(id)
		if row.is_empty():
			unknown.append(id)
			continue
		if row.get("locked", false) or not (data[id] is Dictionary):
			dropped.append(id)
			continue
		var entry: Dictionary = data[id]
		var ok_any := false
		for side in ["key", "pad"]:
			if not entry.has(side): continue
			var raw_list = entry[side]
			if not (raw_list is Array):
				dropped.append(id)
				continue
			var clean := []
			var bad := false
			for item in raw_list:
				if not (item is String) or not _valid_token(item) or token_device(item) != side or is_reserved(item) or clean.has(item):
					bad = true
					break
				clean.append(item)
			if not bad and _four(id, side) and clean.filter(func(t): return t.begins_with(side + ":")).size() != 4:
				bad = true
			if bad:
				dropped.append(id)
				continue
			_apply_side_tokens(row, side, clean, "")
			touched["%s:%s" % [id, side]] = true
			ok_any = true
		if ok_any: applied.append(id)

	# Resolve any clash introduced between saved overrides and newly added rows (or corrupted saves).
	for side in ["key", "pad"]:
		var pending := rows.duplicate()
		while not pending.is_empty():
			var row: Dictionary = pending.pop_front()
			if not touched.has("%s:%s" % [row.id, side]): continue
			var toks := _row_kbm_tokens(row) if side == "key" else _row_pad_clash_tokens(row)
			var collides := false
			for tok in toks:
				if _side_has_clash_with(row, side, tok, []):
					collides = true
					break
			if not collides: continue
			# Revert this saved side to its default if default is clash-free, else unbind the clashing side.
			var d: Dictionary = _defaults[row.id]
			var d_toks := _row_kbm_tokens(d) if side == "key" else _row_pad_clash_tokens(d)
			var d_collides := false
			for tok in d_toks:
				if _side_has_clash_with(row, side, tok, []):
					d_collides = true
					break
			touched.erase("%s:%s" % [row.id, side])
			if not d_collides or _four(row.id, side):
				_copy_defaults_side(row, side)
				# Restoring movement can displace an earlier override. Each
				# restart removes one saved side, so this always terminates.
				if d_collides: pending = rows.duplicate()
			else:
				_apply_side_tokens(row, side, [], "")
			if not dropped.has(row.id): dropped.append(row.id)
			applied.erase(row.id)

	changed.emit()
	return {"applied": applied, "dropped": dropped, "unknown": unknown}


# --- listen helper for settings screens

## Starts capturing the next press to rebind `(id, slot)`. `opts`: `on_clash` ("refuse"/"swap"/"take"), `cancel` (Array).
func listen(id: String, slot := "key", opts := {}) -> bool:
	var row := _find_row(id)
	if row.is_empty() or row.get("locked", false): return false
	var cancel_tokens := PackedStringArray()
	for c in opts.get("cancel", [KEY_ESCAPE]):
		var t := _to_token(c)
		if not t.is_empty(): cancel_tokens.append(t)
	_listen = {
		"id": id,
		"slot": slot,
		"on_clash": str(opts.get("on_clash", "refuse")),
		"cancel": cancel_tokens,
	}
	return true


func listening() -> Dictionary:
	return _listen.duplicate()


func cancel_listen() -> void:
	_listen.clear()


## Feeds an incoming InputEvent while listening. Returns a status dictionary:
## {"state": "idle" | "waiting" | "cancelled" | "wrong_slot" | "reserved" | "bound" | "clash", ...}.
func capture(event: InputEvent) -> Dictionary:
	if _listen.is_empty(): return {"state": "idle"}
	if event == null or event is InputEventMouseMotion: return {"state": "waiting", "listening": true}
	if event is InputEventKey and (not event.pressed or event.echo): return {"state": "waiting", "listening": true}
	if event is InputEventMouseButton and (not event.pressed or event.is_echo()): return {"state": "waiting", "listening": true}
	if event is InputEventJoypadButton and not event.pressed: return {"state": "waiting", "listening": true}

	var tok := token_of(event, trigger_on)
	if tok.is_empty(): return {"state": "waiting", "listening": true}

	var id: String = _listen.id
	var slot = _listen.slot
	var on_clash: String = _listen.on_clash
	var cancels: PackedStringArray = _listen.cancel
	if cancels.has(tok):
		_listen.clear()
		return {"state": "cancelled", "id": id, "slot": slot, "listening": false}

	var parsed := _parse_slot(slot, tok)
	if parsed.is_empty() or parsed.side != token_device(tok):
		return {"state": "wrong_slot", "id": id, "slot": slot, "token": tok, "listening": true}
	if is_reserved(tok):
		return {"state": "reserved", "id": id, "slot": slot, "token": tok, "cap": token_label(tok, pad_family), "listening": true}

	var res := rebind(id, slot, event, on_clash)
	_listen.clear()
	if res.ok:
		return {"state": "bound", "id": id, "slot": slot, "token": tok, "cap": token_label(tok, pad_family), "swapped": res.swapped, "clashes": res.clashes, "listening": false}
	return {"state": "clash", "id": id, "slot": slot, "why": res.why, "event": event, "token": tok, "cap": token_label(tok, pad_family), "clashes": res.clashes, "listening": false}
