extends RefCounted
## Work that would hold a picture up, done a bit in each frame. A browser without threads has nobody else to do it.
##
##   var bits := Bits.new()
##   street.begin("res://data/street", town.footing, bits)      # puts down what is to be done, and does nothing yet
##   if not bits.more(): ...                                     # every frame: some milliseconds of it. False when all is done
##   bits.all()                                                  # or at once, behind a curtain
##   bits.drop()                                                 # whoever leaves before it is done says so, or all of it stays in memory
##
## `add` takes a callable, `each` one that wants a few of many rows at a time. A bit may put down more bits: they come next, before what was there already.

var _left: Array[Callable] = []
var _new: Array[Callable] = []
var _busy := false


func add(work: Callable) -> void: (_new if _busy else _left).append(work)


## `work` gets the rows, `many` at a time.
func each(rows: Array, many: int, work: Callable) -> void:
	for i in range(0, rows.size(), many): add(func(): work.call(rows.slice(i, i + many)))


func empty() -> bool: return _left.is_empty()


## At least one bit, and more while the frame has some of these milliseconds left. Whether there is still something to do.
func more(ms := 4.0) -> bool:
	var end := Time.get_ticks_usec() + int(ms * 1000.0)
	while _left:
		_one()
		if Time.get_ticks_usec() >= end: break
	return not _left.is_empty()


func all() -> void:
	while _left: _one()


## Forgets what is left. Work holds what it builds, which holds these bits in turn: without this neither ever goes.
func drop() -> void:
	_left.clear()
	_new.clear()


func _one() -> void:
	var work: Callable = _left.pop_front()
	_busy = true
	work.call()
	_busy = false
	if _new.is_empty(): return
	_left = _new + _left
	_new = []
