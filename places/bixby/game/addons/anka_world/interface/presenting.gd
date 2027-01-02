extends RefCounted
## Shows what a queue has waiting, one after the other, and tells it when each has been seen. The queue is that of journey/line.gd, or whatever a game keeps for itself.
##
##   var presenting := Presenting.new(line, {"card": card.present, "paper": paper.present, "scene": func(entry, done): play(entry.id, done)})
##   presenting.go_on(true)    # after a save has been read: what was waiting in it is shown again
## Keep it in a variable. It holds the queue, and nobody holds it.
##
## The queue needs two things: what waits first, as {"kind", "token", ...} or {}, and a way to hear that it has been seen. An object has `presentation()` and `finish(token)` for them, and anything else is
## handed over as {"next": Callable, "finish": Callable}. It may tell that something has come, by its signal `presentation_queued` or by the signals in `told`. Without any it is asked once a picture.
##
##   Presenting.new(story, {
##       "card": {"show": func(entry): card.show_card(card_of(entry)), "while": card.busy},          # also the second card that came behind it
##       "stinger": {"show": func(entry): orbit.begin(entry.id), "while": orbit.turning},
##       "scene": {"show": func(entry): return film.play(entry.id), "while": film.playing, "after": give_back_camera}},
##       {"waits": func(): return menu.is_open() or fight.goes_on()})
##
## There are two ways to show a kind. A Callable takes the entry and another Callable, which it calls when the player has gone on. A second call, or one that comes after the queue has changed, does nothing,
## so a reward is paid once. Or {"show", "while", "after"}: `show` takes the entry and begins, and it is over when `while` says false. `show` answers false if there is nothing to show, which is over at once.
## Nothing new begins as long as `waits` is true, one Callable or several.

## Nobody here can show this kind. The game does, and calls `finish` of its queue.
signal unknown(entry: Dictionary)
## This one is shown from now on, and this one has been seen. The queue knows it by then.
signal began(entry: Dictionary)
signal ended(entry: Dictionary)

var _queue
var _next: Callable
var _finish: Callable
var _ways: Dictionary
var _waits: Array = []
var _token := ""
var _run := 0
var _entry := {}
# What goes on as long as its `while` is true.
var _goes: Callable
# Something has to be asked in each picture, for no signal tells it.
var _asks := false


func _init(queue, ways: Dictionary, more := {}) -> void:
	_queue = queue
	_ways = ways
	var waits = more.get("waits", [])
	_waits = waits if waits is Array else [waits]
	var told: Array = more.get("told", [])
	if queue is Dictionary:
		_next = queue.next
		_finish = queue.finish
	else:
		# Not as Callables in the two variables above: those of a RefCounted do not keep it, and what this holds is `_queue`.
		_next = Callable(queue, "presentation")
		_finish = Callable(queue, "finish")
		if queue.has_signal("presentation_queued"): told = told + [queue.presentation_queued]
	# By name: a function without one would hold this, and the queue it, for ever.
	for one: Signal in told: one.connect(_told.unbind(_many(one)) if _many(one) else _told)
	_asks = told.is_empty() or not _waits.is_empty() or ways.values().any(func(way): return way is Dictionary)
	if _asks and Engine.get_main_loop() is SceneTree: Engine.get_main_loop().process_frame.connect(_look)
	_told()


static func _many(one: Signal) -> int:
	for its in one.get_object().get_signal_list(): if its.name == one.get_name(): return its.args.size()
	return 0


func _told() -> void: go_on.call_deferred()


## What is shown now, or {}.
func showing() -> Dictionary: return _entry


## Before shutting screens to replace a save. Their callbacks must not advance the old queue.
func cancel() -> void:
	_run += 1
	_token = ""
	_entry = {}
	_goes = Callable()


# Once a picture, for what nobody tells.
func _look() -> void:
	if _goes.is_valid():
		if _goes.call(): return
		_done(_token, _run)
	# Also while something is shown: a game that shows a kind itself tells only its own queue.
	else: go_on()


## `anew` after a save has been read, even when the same token is waiting again.
func go_on(anew := false) -> void:
	if anew: cancel()
	var entry: Dictionary = _next.call()
	# What is on the screen now stays until it is done.
	if entry.is_empty():
		_rest()
		return
	if entry.token == _token: return
	if _waits.any(func(one: Callable) -> bool: return one.call()): return
	_token = entry.token
	_entry = entry
	_goes = Callable()
	if not _ways.has(entry.kind):
		unknown.emit(entry)
		return
	began.emit(entry)
	var way = _ways[entry.kind]
	if way is Callable:
		way.call(entry, _done.bind(entry.token, _run))
		return
	var run := _run
	var shown = way.show.call(entry)
	# It may have been ended, or the whole queue replaced, by what it did.
	if run != _run or entry.token != _token: return
	if shown is bool and not shown or not way.has("while"): _done(entry.token, run)
	else: _goes = way["while"]


# Nothing waits any more, so nothing is shown.
func _rest() -> void:
	_token = ""
	_entry = {}
	_goes = Callable()


func _done(token: String, run: int) -> void:
	if run != _run or token != _token: return
	var entry := _entry
	var way = _ways.get(entry.get("kind"))
	_rest()
	if way is Dictionary and way.has("after"): way.after.call()
	_finish.call(token)
	ended.emit(entry)
	go_on()


## Forgets how everything is shown, which may hold the game that holds this.
func dispose() -> void:
	cancel()
	_ways = {}
	_waits = []
	if _asks and Engine.get_main_loop() is SceneTree and Engine.get_main_loop().process_frame.is_connected(_look): Engine.get_main_loop().process_frame.disconnect(_look)
