extends Node
## Files of a place that come after the game has begun. In a browser every file has to travel first, and somebody who has come to drive will not wait for the far end of the road:
##
##     var later := Later.new()
##     add_child(later)
##     later.ask("res://data/r60.glb.bin", func(bytes): build(bytes), 640.0)     # the nearest first
##
## A file that lies in the game is handed over at once, so the same lines serve an app that brings everything with it. One that does not is fetched from `from`, a folder beside the page,
## under its own path. Whoever asks says how far off it is, and may say so again as the eye moves. What fails is tried again, ever more slowly, for as long as the game runs.
## Who takes a file may look at it and answer false, if it is not what it should be: then it is fetched again too.

## The folder, an address or beside the page.
var from := "parts/"
## How many travel together.
var together := 3
## A download that brings nothing for so many seconds is given up and asked for again. A slow one is not.
var patience := 20.0
## Bytes that have come, and files that are on their way or wait.
var arrived := 0
var failed := 0
var _wait := {}
var _busy := {}


static func here(path: String) -> bool:
	return FileAccess.file_exists(path)


func ask(path: String, then: Callable, away := 0.0) -> void:
	if _busy.has(path): return
	if _wait.has(path):
		_wait[path].away = away
		return
	# Asked last: looking for a file that is not there takes a browser a tenth of a millisecond.
	if here(path):
		then.call(FileAccess.get_file_as_bytes(path))
		return
	_wait[path] = {"then": then, "away": away, "tries": 0, "not_before": 0}


func waiting() -> int:
	return _wait.size() + _busy.size()


## Whether something has failed three times running and still has not come, so that a game can say so.
func trouble() -> bool:
	return (_wait.values() + _busy.values()).any(func(row): return row.tries >= 3)


func _process(_dt: float) -> void:
	var now := Time.get_ticks_msec()
	for path in _busy.keys():
		var row: Dictionary = _busy[path]
		var come: int = row.line.get_downloaded_bytes()
		if come != row.come:
			row.come = come
			row.since = now
		elif now - row.since > patience * 1000.0:
			row.line.cancel_request()
			_over(path, row)
			_again(path, row, "nothing for %.0f s" % patience)
	while _busy.size() < together and not _wait.is_empty():
		var next := ""
		for path in _wait:
			if _wait[path].not_before <= Time.get_ticks_msec() and (next == "" or _wait[path].away < _wait[next].away): next = path
		if next == "": return
		_fetch(next)


func _fetch(path: String) -> void:
	var row: Dictionary = _wait[path]
	_wait.erase(path)
	_busy[path] = row
	var line := HTTPRequest.new()
	row.merge({"line": line, "come": -1, "since": Time.get_ticks_msec()}, true)
	# A browser unpacks what comes by itself, and would say so of bytes that are plain by now.
	line.accept_gzip = not OS.has_feature("web")
	# How much is taken in a frame. The usual 64 kB are 2 MB a second at 30 frames, whatever the line can do. This is 15 MB a second for each of those together; much more costs time in every
	# frame, because so much memory is made ready each time whether bytes have come or not.
	line.download_chunk_size = 1 << 19
	add_child(line)
	line.request_completed.connect(func(result: int, code: int, _heads: PackedStringArray, bytes: PackedByteArray):
		_over(path, row)
		if result == HTTPRequest.RESULT_SUCCESS and code == 200:
			# Who takes it may have gone meanwhile.
			if not row.then.is_valid(): return
			var taken: Variant = row.then.call(bytes)
			if taken is bool and not taken: _again(path, row, "not what it should be")
			else: arrived += bytes.size()
		else: _again(path, row, "%d, %d" % [result, code]))
	var error := line.request(address(path))
	if error != OK:
		_over(path, row)
		_again(path, row, error_string(error))


func _over(path: String, row: Dictionary) -> void:
	row.line.queue_free()
	_busy.erase(path)


func _again(path: String, row: Dictionary, why: String) -> void:
	failed += 1
	row.tries += 1
	if row.tries == 1 or row.tries % 10 == 0: push_warning("%s has not come (%s), for the %d. time" % [path, why, row.tries])
	row.not_before = Time.get_ticks_msec() + mini(1000 << mini(row.tries, 4), 15000)
	_wait[path] = row


func address(path: String) -> String:
	var name := "/".join(Array(path.trim_prefix("res://").split("/")).map(func(word): return word.uri_encode()))
	if from.contains("://") or not OS.has_feature("web"): return from.path_join(name)
	return str(JavaScriptBridge.eval("new URL('%s', document.baseURI).href" % from.path_join(name).c_escape()))
