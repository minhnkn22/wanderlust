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

const Pictures := preload("../pictures.gd")

## The folder, an address or beside the page. A page that publish.mjs has laid out says itself where its own parts are (window.atumParts), and that counts instead of "parts/".
var from := "parts/"
## How many travel together.
var together := 3
## A download that brings nothing for so many seconds is given up and asked for again. A slow one is not.
var patience := 20.0
## Bytes that have come, and files that are on their way or wait.
var arrived := 0
var failed := 0
# The page's own courier (tools/play/web/courier.js), which goes on while the game is busy. Without it Godot fetches.
var _courier: JavaScriptObject = JavaScriptBridge.get_interface("atumCourier") if OS.has_feature("web") else null
static var _count := 0
# Godot keeps the directory entries even when the backing file has gone.
# Each overlay needs its own file. An empty path means it must be fetched again.
static var _packs := {}
var _wait := {}
var _busy := {}
# When anything last came, and whether something has failed since.
var _heard := 0
var _refused := false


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


## Like ask(), but decodes straight into an ImageTexture and frees source bytes immediately (zero MEMFS and zero WASM slice() copy for ATEX).
func ask_texture(path: String, then: Callable, away := 0.0, mipmaps := true) -> void:
	if _busy.has(path): return
	if _wait.has(path):
		_wait[path].away = away
		return
	if here(path):
		then.call(Pictures.load_texture(path, mipmaps))
		return
	_wait[path] = {"then": then, "away": away, "tries": 0, "not_before": 0, "texture": true, "mipmaps": mipmaps, "mode": "atex"}


## Like ask(), but asks the browser courier worker to inflate a deflate stream off the main thread.
## `then` receives (bytes: PackedByteArray, already_inflated: bool).
func ask_inflated(path: String, then: Callable, away := 0.0) -> void:
	if _busy.has(path): return
	if _wait.has(path):
		_wait[path].away = away
		return
	if here(path):
		then.call(FileAccess.get_file_as_bytes(path), false)
		return
	_wait[path] = {"then": then, "away": away, "tries": 0, "not_before": 0, "inflated_cb": true, "mode": "inflate"}


## Whether this folder of the game is there, and in it the file `proof`: of some the page has a part from the start, such as the light copy of a car.
static func whole(folder: String, proof := "") -> bool:
	if _packs.has(folder) and _packs[folder].get(proof, null) == "": return false
	return _present(folder, proof)


static func _present(folder: String, proof: String) -> bool:
	return DirAccess.dir_exists_absolute(folder) and (proof == "" or FileAccess.file_exists(folder.path_join(proof)))


## A whole folder of the game that comes as one parcel (tools/play/parcel.gd), such as people who are far off when somebody starts: `later.bring("res://data/people", set_them_down)`. Once `then`
## is called its files lie where they always were, for whatever reads them. In an app, which has them, that is at once.
## `proof` as in whole().
func bring(folder: String, then: Callable, away := 0.0, proof := "") -> void:
	if whole(folder, proof):
		then.call()
		return
	# Beside the player's trips but not among them: a browser keeps what lies in user:// and would write all of this down.
	var place := OS.get_temp_dir().path_join("%s-%d.pck" % [folder.get_file(), hash([folder, proof])])
	var pck_path := folder + ".pck"
	if _courier != null and not here(pck_path):
		if _busy.has(pck_path): return
		if _wait.has(pck_path):
			_wait[pck_path].away = away
			return
		_wait[pck_path] = {"then": then, "away": away, "tries": 0, "not_before": 0, "pack_folder": folder, "pack_proof": proof, "pack_place": place}
		return
	ask(pck_path, func(bytes: PackedByteArray) -> bool:
		var file := FileAccess.open(place, FileAccess.WRITE)
		if file == null: return false
		var fine := file.store_buffer(bytes) and file.get_error() == OK
		file.close()
		bytes.clear()
		if not fine or not ProjectSettings.load_resource_pack(place, false) or not _present(folder, proof): return false
		_packs.get_or_add(folder, {})[proof] = place
		then.call()
		return true, away)


## Remove the temporary parcel file written by bring() once all assets inside it have been loaded into memory.
static func drop_pack(folder: String) -> void:
	for proof in _packs.get(folder, {}):
		var place: String = _packs[folder][proof]
		if place == "": continue
		_packs[folder][proof] = ""
		# Truncate first so Emscripten MEMFS nulls node.contents immediately before unlink.
		var f := FileAccess.open(place, FileAccess.WRITE)
		if f: f.close()
		DirAccess.remove_absolute(place)


## Recursively truncate and remove a disposable staging directory (outside user://) so MEMFS frees its buffers immediately.
static func clear_dir(path: String) -> void:
	if path.is_empty() or not DirAccess.dir_exists_absolute(path): return
	for sub in DirAccess.get_directories_at(path):
		clear_dir(path.path_join(sub))
	for file in DirAccess.get_files_at(path):
		var full := path.path_join(file)
		var f := FileAccess.open(full, FileAccess.WRITE)
		if f: f.close()
		DirAccess.remove_absolute(full)
	DirAccess.remove_absolute(path)


## Cancel a queued or in-flight request for `path` (no-op if not pending).
func cancel(path: String) -> void:
	_wait.erase(path)
	if _busy.has(path):
		var row: Dictionary = _busy[path]
		if row.line: row.line.cancel_request()
		_over(path, row)


## Nobody comes for this folder any more: it is not fetched on, and what came of it goes. bring() brings it again.
func leave(folder: String) -> void:
	cancel(folder + ".pck")
	drop_pack(folder)


func waiting() -> int:
	return _wait.size() + _busy.size()


## Whether something has failed three times running and still has not come, so that a game can say so.
func trouble() -> bool:
	return (_wait.values() + _busy.values()).any(func(row): return row.tries >= 3)


## Seconds in which nothing at all has come although something failed: there is no line. 0 while anything comes, however slowly. Whoever waits behind a curtain counts from when they
## began to wait, and need not keep somebody in the dark for a whole minute.
func silent() -> float:
	return (Time.get_ticks_msec() - _heard) / 1000.0 if _refused and waiting() else 0.0


func _process(_dt: float) -> void:
	var now := Time.get_ticks_msec()
	for path in _busy.keys():
		var row: Dictionary = _busy[path]
		if row.id:
			var code := int(_courier.code(row.id))
			if code >= 0:
				if row.has("pack_place"):
					var total_sz := 0
					var ok := false
					if code == 200:
						var place: String = row.pack_place
						total_sz = int(_courier.size(row.id))
						var fine := total_sz > 0
						if fine:
							var file := FileAccess.open(place, FileAccess.WRITE)
							fine = file != null
							if fine:
								# Pre-size once so Emscripten MEMFS allocates one Uint8Array instead of doubling 1->2->4->8->16 MiB.
								file.seek(total_sz - 1)
								file.store_8(0)
								file.seek(0)
							var off := 0
							var chunk := 1 << 20
							while fine and off < total_sz:
								var part_js = _courier.slice(row.id, off, off + chunk)
								var part := JavaScriptBridge.js_buffer_to_packed_byte_array(part_js) if part_js != null else PackedByteArray()
								if part_js != null: _courier.release(part_js)
								fine = not part.is_empty() and file.store_buffer(part) and file.get_error() == OK
								part.clear()
								off += chunk
							if file: file.close()
						_over(path, row) # immediately detaches/frees JS ArrayBuffer via transfer(0)
						var folder: String = row.pack_folder
						var proof: String = row.pack_proof
						if fine and ProjectSettings.load_resource_pack(place, false) and _present(folder, proof):
							_packs.get_or_add(folder, {})[proof] = place
							ok = true
					else:
						_over(path, row)
					if ok:
						_hear()
						arrived += total_sz
						if row.then.is_valid(): row.then.call()
					else:
						_again(path, row, "%d, %d" % [HTTPRequest.RESULT_SUCCESS if code else HTTPRequest.RESULT_CANT_CONNECT, code])
					continue
				if row.get("texture", false):
					var tex: ImageTexture = null
					var total_sz := 0
					if code == 200:
						var head_js = _courier.head(row.id, Pictures.HEADER_SIZE)
						var head := JavaScriptBridge.js_buffer_to_packed_byte_array(head_js) if head_js != null else PackedByteArray()
						if head_js != null: _courier.release(head_js)
						var body_js = _courier.peek(row.id)
						if Pictures.is_packed(head) and body_js != null:
							var payload := JavaScriptBridge.js_buffer_to_packed_byte_array(body_js)
							total_sz = head.size() + payload.size()
							_over(path, row) # immediately detaches/frees JS ArrayBuffers via transfer(0)
							tex = Pictures.texture_from_atex_parts(head, payload)
							payload.clear()
						else:
							var bytes := JavaScriptBridge.js_buffer_to_packed_byte_array(body_js) if body_js != null else PackedByteArray()
							total_sz = bytes.size()
							_over(path, row)
							tex = Pictures.texture_from_bytes(bytes, bool(row.get("mipmaps", true)))
							bytes.clear()
					else:
						_over(path, row)
					_answer_texture(path, row, HTTPRequest.RESULT_SUCCESS if code else HTTPRequest.RESULT_CANT_CONNECT, code, tex, total_sz)
					continue
				var did_inflate := bool(_courier.inflated(row.id)) if code == 200 else false
				var body_js = _courier.peek(row.id) if code == 200 else null
				var bytes := JavaScriptBridge.js_buffer_to_packed_byte_array(body_js) if body_js != null else PackedByteArray()
				_over(path, row) # immediately detaches/frees JS ArrayBuffer via transfer(0)
				_answer(path, row, HTTPRequest.RESULT_SUCCESS if code else HTTPRequest.RESULT_CANT_CONNECT, code, bytes, did_inflate)
				continue
		var come := int(_courier.come(row.id)) if row.id else int(row.line.get_downloaded_bytes())
		if come > maxi(0, row.come): _hear()
		if come != row.come:
			row.come = come
			row.since = now
		elif now - row.since > patience * 1000.0:
			if row.line: row.line.cancel_request()
			_over(path, row)
			_again(path, row, "nothing for %.0f s" % patience)
	hurry()


## Begins with what has been asked for, without waiting for the next frame: before something that takes long.
func hurry() -> void:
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
	row.merge({"line": null, "id": 0, "come": -1, "since": Time.get_ticks_msec()}, true)
	if _courier:
		_count += 1
		row.id = _count
		_courier.ask(row.id, address(path), str(row.get("mode", "")))
		return
	var line := HTTPRequest.new()
	row.line = line
	# A browser unpacks what comes by itself, and would say so of bytes that are plain by now.
	line.accept_gzip = not OS.has_feature("web")
	# How much is taken in a frame. The usual 64 kB are 2 MB a second at 30 frames, whatever the line can do. This is 15 MB a second for each of those together; much more costs time in every
	# frame, because so much memory is made ready each time whether bytes have come or not.
	line.download_chunk_size = 1 << 19
	add_child(line)
	line.request_completed.connect(func(result: int, code: int, _heads: PackedStringArray, bytes: PackedByteArray):
		_over(path, row)
		_answer(path, row, result, code, bytes))
	var error := line.request(address(path))
	if error != OK:
		_over(path, row)
		_again(path, row, error_string(error))


func _answer(path: String, row: Dictionary, result: int, code: int, bytes: PackedByteArray, already_inflated := false) -> void:
	if row.get("texture", false):
		var total_sz := bytes.size()
		var tex: ImageTexture = Pictures.texture_from_bytes(bytes, bool(row.get("mipmaps", true))) if (result == HTTPRequest.RESULT_SUCCESS and code == 200) else null
		bytes.clear()
		_answer_texture(path, row, result, code, tex, total_sz)
		return
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		_hear()
		# Who takes it may have gone meanwhile.
		if not row.then.is_valid(): return
		var taken: Variant = row.then.call(bytes, already_inflated) if row.get("inflated_cb", false) else row.then.call(bytes)
		if taken is bool and not taken: _again(path, row, "not what it should be")
		else: arrived += bytes.size()
	else: _again(path, row, "%d, %d" % [result, code])


func _answer_texture(path: String, row: Dictionary, result: int, code: int, tex: ImageTexture, total_sz: int) -> void:
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		_hear()
		if not row.then.is_valid(): return
		var taken: Variant = row.then.call(tex)
		if taken is bool and not taken: _again(path, row, "not what it should be")
		else: arrived += total_sz
	else: _again(path, row, "%d, %d" % [result, code])


func _notification(what: int) -> void:
	# The page's courier would go on, and hold what nobody comes for.
	if what == NOTIFICATION_PREDELETE and _courier:
		for row in _busy.values(): if row.id: _courier.drop(row.id)


func _over(path: String, row: Dictionary) -> void:
	if row.line: row.line.queue_free()
	if row.id: _courier.drop(row.id)
	_busy.erase(path)


func _hear() -> void:
	_heard = Time.get_ticks_msec()
	_refused = false


func _again(path: String, row: Dictionary, why: String) -> void:
	_refused = true
	failed += 1
	row.tries += 1
	if row.tries == 1 or row.tries % 10 == 0: push_warning("%s has not come (%s), for the %d. time" % [path, why, row.tries])
	row.not_before = Time.get_ticks_msec() + mini(1000 << mini(row.tries, 4), 15000)
	_wait[path] = row


func address(path: String) -> String:
	var name := "/".join(Array(path.trim_prefix("res://").split("/")).map(func(word): return word.uri_encode()))
	if from.contains("://") or not OS.has_feature("web"): return from.path_join(name)
	if from == "parts/":
		return str(JavaScriptBridge.eval("((n)=>{const p=window.atumParts;if(p&&typeof p==='object'){const d=n.slice(0,n.lastIndexOf('/')+1),h=p[n]??p[d];if(h)return new URL(h.endsWith('/')?h+n.slice(d.length):h,document.baseURI).href;}return new URL((typeof p==='string'?p:'parts/')+n,document.baseURI).href})('%s')" % name.c_escape()))
	return str(JavaScriptBridge.eval("new URL('%s' + '%s', document.baseURI).href" % [(from.trim_suffix("/") + "/").c_escape(), name.c_escape()]))
