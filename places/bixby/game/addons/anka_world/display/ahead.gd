extends RefCounted
## Coordinates occasion-based browser shader preparation (tools/play/web/ahead.js).
## Holds no place-specific rules (hours, weather thresholds, speeds, or names):
## the game supplies the current occasion tag for recording, what is needed now,
## what is coming soon, and what is over.
##
##   const Ahead := preload("res://addons/anka_world/display/ahead.gd")
##   var ahead := Ahead.new()
##   ahead.enabled = OS.has_feature("web") and not capture
##   ahead.wait_curtain(needed, opening > 0.0)        # true while curtain should wait
##   ahead.curtain(opening == 0.0)                    # tells the page; calls seen() once
##   var held := ahead.hold(needed, {"hour": h, "rain": r}, opening > 0.0)
##   ahead.predict(tag, soon_names, over_names)       # recording tag + background ask/drop

## Whether browser shader coordination is active.
var enabled := OS.has_feature("web")
## Pending shader count above which an abrupt jump waits behind the curtain rather than holding in open play.
var curtain_over := 120
## Safety limit (ms) for holding a transition while shaders finish compiling.
var hold_limit_ms := 20000
## Startup/default occasion name already queued at boot and never requested via soon().
var base_name := "drive"
## Optional stand-in for window.atumAhead / window.curtain in headless tests.
## Methods: at(tag), soon(names, urgent), over(names), pending(names) -> int, curtain(open, first_open).
var bridge: Object = null
## Optional clock callable returning milliseconds (defaults to Time.get_ticks_msec()).
var clock := Callable()

var _at := ""
var _asked := {}
var _released := {}
var _ready_cache := {}
var _seen := false
var _shown := {}
var _hold_since := 0
var _hold_key := ""
var _curtain_key := ""
var _curtain_since := 0


func _now_ms() -> int:
	return int(clock.call()) if clock.is_valid() else Time.get_ticks_msec()


## Tell the page which occasion is active while recording (no-op when unchanged).
func at(tag: String) -> void:
	if not enabled or tag == _at: return
	_at = tag
	if bridge: bridge.at(tag)
	elif OS.has_feature("web"): JavaScriptBridge.eval("window.atumAhead?.at('%s')" % tag.c_escape())


## How many standby/in-flight programs or pipelines for `needed` (space-separated names) are not ready yet.
func pending(needed: String) -> int:
	if not enabled or needed.is_empty(): return 0
	if _ready_cache.get(needed, false): return 0
	var count := 0
	if bridge: count = int(bridge.pending(needed))
	elif OS.has_feature("web"): count = int(JavaScriptBridge.eval("window.atumAhead ? atumAhead.pending('%s') : 0" % needed.c_escape()))
	if count == 0: _ready_cache[needed] = true
	return count


## Progress `{done, total}` across links and pipeline warms for `needed` (space-separated names).
func progress(needed: String) -> Dictionary:
	if not enabled or needed.is_empty(): return {"done": 0, "total": 0}
	if bridge and bridge.has_method("progress"):
		return bridge.progress(needed)
	if OS.has_feature("web"):
		var raw: Variant = JavaScriptBridge.eval("(() => { const p = window.atumAhead?.progress?.('%s'); return p ? p.done + ':' + p.total : '0:0'; })()" % needed.c_escape())
		var parts := str(raw).split(":")
		if parts.size() == 2:
			return {"done": int(parts[0]), "total": int(parts[1])}
	return {"done": 0, "total": 0}


## Remember the current place so a page reload prepares its shaders and pipelines first.
func prefer(name: String) -> void:
	if not enabled: return
	if bridge and bridge.has_method("prefer"): bridge.prefer(name)
	elif OS.has_feature("web"): JavaScriptBridge.eval("window.atumAhead?.prefer?.('%s')" % name.c_escape())


## Milliseconds spent holding the current curtain key, or 0 when not holding.
func curtain_elapsed_ms() -> int:
	return _now_ms() - _curtain_since if _curtain_key != "" and _curtain_since > 0 else 0


## True when every program in `needed` is ready.
func ready(needed: String) -> bool:
	return pending(needed) == 0


## Request background (urgent=false) or prioritized (urgent=true) compilation of occasion name(s).
func ask(names: String, urgent := false) -> void:
	if not enabled or names.is_empty(): return
	var level := 2 if urgent else 1
	var fresh := PackedStringArray()
	for name in names.split(" ", false):
		if name == base_name and not urgent and not _released.has(name): continue
		if int(_asked.get(name, 0)) >= level: continue
		_released.erase(name)
		_asked[name] = level
		fresh.append(name)
	if fresh.is_empty(): return
	var joined := " ".join(fresh)
	if bridge: bridge.soon(joined, urgent)
	elif OS.has_feature("web"): JavaScriptBridge.eval("window.atumAhead?.soon('%s', %s)" % [joined.c_escape(), "true" if urgent else "false"])


## End occasion name(s) and free unclaimed programs belonging only to ended occasions.
func drop(names: String) -> void:
	if not enabled or names.is_empty(): return
	var ended := PackedStringArray()
	for name in names.split(" ", false):
		var can_drop: bool = _asked.has(name) or (name == base_name and not _released.has(name))
		if not can_drop: continue
		_asked.erase(name)
		if name == base_name: _released[name] = true
		ended.append(name)
	if ended.is_empty(): return
	# Only the page knows which other occasions shared the programs it just let go.
	_ready_cache.clear()
	var joined := " ".join(ended)
	if bridge: bridge.over(joined)
	elif OS.has_feature("web"): JavaScriptBridge.eval("window.atumAhead?.over('%s')" % joined.c_escape())


## Update the recording tag, ask for upcoming occasions, and drop ended ones from the game's rules.
func predict(tag: String, soon_names: Array, over_names: Array) -> void:
	if not enabled: return
	at(tag)
	for name in soon_names: ask(String(name), false)
	for name in over_names: drop(String(name))


## True when the curtain should stay closed (or close) while `needed` compiles urgently.
func wait_curtain(needed: String, already_shut: bool) -> bool:
	if not enabled or needed != _curtain_key: _curtain_key = ""
	if not enabled: return false
	var count := pending(needed)
	if count > 0 and (already_shut or count > curtain_over):
		ask(needed, true)
		var now := _now_ms()
		if _curtain_key != needed:
			_curtain_key = needed
			_curtain_since = now
		return now - _curtain_since < hold_limit_ms
	_curtain_key = ""
	return false


## Notify the page when the curtain opens or shuts; invokes atumAhead.seen() once on the first open.
func curtain(open: bool) -> void:
	if not enabled: return
	var first_open := open and not _seen
	if first_open: _seen = true
	if bridge: bridge.curtain(open, first_open)
	elif OS.has_feature("web"):
		JavaScriptBridge.eval("window.curtain = '%s'%s" % (["open", "; window.atumAhead?.seen()" if first_open else ""] if open else ["shut", ""]))


## Hold environment values (e.g. sky hour/rain) briefly while `needed` finishes compiling.
## Never delays while behind the curtain or after `hold_limit_ms`. Returns {"held": bool, "shown": Dictionary}.
func hold(needed: String, values: Dictionary, already_shut: bool) -> Dictionary:
	if not enabled or _shown.is_empty() or already_shut:
		_shown = values.duplicate()
		_hold_since = 0
		_hold_key = ""
		return {"held": false, "shown": _shown}
	if not ready(needed):
		ask(needed, true)
		var now := _now_ms()
		if _hold_key != needed:
			_hold_since = now
			_hold_key = needed
		if now - _hold_since < hold_limit_ms:
			return {"held": true, "shown": _shown}
	_shown = values.duplicate()
	_hold_since = 0
	_hold_key = ""
	return {"held": false, "shown": _shown}
