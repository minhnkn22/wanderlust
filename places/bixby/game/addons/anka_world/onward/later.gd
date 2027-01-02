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
## Nobody has waited for anything for so many seconds before keep_ahead() fetches on.
var calm := 1.0
## Bytes that have come, and files that are on their way or wait.
var arrived := 0
var failed := 0
# The page's own courier (tools/play/web/courier.js), which goes on while the game is busy. Without it Godot fetches.
var _courier: Object = JavaScriptBridge.get_interface("atumCourier") if OS.has_feature("web") else null
static var _count := 0
# Godot keeps the directory entries even when the backing file has gone.
# Track active temp pack files, dropped folders, and the exact files mounted from active packs.
static var _packs := {}
static var _dropped := {}
static var _mounted_files := {}
static var _mounted_entries := {}
static var _dropped_entries := {}
static var _pack_seq := 0
var _wait := {}
var _busy := {}
# What will be asked for further on, what has been seen of it (true: the browser has it), and the one that travels.
var _ahead := PackedStringArray()
var _kept := {}
var _keeping := {}
var _keep_after := 0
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


## A cosmetic extra that can arrive after the ground and may be missing.
## It never takes over a required request or retries a network failure.
func ask_optional(path: String, then: Callable) -> bool:
	if _busy.has(path) or _wait.has(path): return false
	ask(path, then, INF)
	if _wait.has(path): _wait[path].optional = true
	return true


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
	if _dropped.has(folder):
		var mounted: Dictionary = _mounted_files.get(folder, {})
		if proof != "": return mounted.has(proof.trim_prefix("/"))
		return not mounted.is_empty()
	return _present(folder, proof)


static func _present(folder: String, proof: String) -> bool:
	return DirAccess.dir_exists_absolute(folder) and (proof == "" or FileAccess.file_exists(folder.path_join(proof)))


static func _unlink_temp(place: String) -> void:
	if place.is_empty() or not FileAccess.file_exists(place): return
	# Truncate first so Emscripten MEMFS nulls node.contents immediately before unlink.
	var f := FileAccess.open(place, FileAccess.WRITE)
	if f: f.close()
	DirAccess.remove_absolute(place)


# Read only the Godot PCK directory table (v2/v3/v4) to inspect the parcel's own file paths without trusting stale VFS entries.
static func _pck_entries(place: String) -> PackedStringArray:
	var out := PackedStringArray()
	var f := FileAccess.open(place, FileAccess.READ)
	if f == null or f.get_length() < 32: return out
	var magic := f.get_buffer(4)
	if magic.size() != 4 or magic[0] != 0x47 or magic[1] != 0x44 or magic[2] != 0x50 or magic[3] != 0x43:
		f.close()
		return out
	var ver := f.get_32()
	f.get_32(); f.get_32(); f.get_32() # godot version
	var flags := f.get_32()
	if (flags & 1) != 0: # encrypted directory not supported
		f.close()
		return out
	var _file_base := f.get_64()
	if ver >= 3:
		var dir_off := f.get_64()
		if dir_off <= 0 or dir_off >= f.get_length():
			f.close()
			return out
		f.seek(dir_off)
	else:
		f.seek(32 + 64)
	if f.get_position() + 4 > f.get_length():
		f.close()
		return out
	var count := f.get_32()
	for i in count:
		if f.get_position() + 4 > f.get_length():
			f.close()
			return PackedStringArray()
		var plen := f.get_32()
		if plen <= 0 or plen > 4096 or f.get_position() + plen + 36 > f.get_length():
			f.close()
			return PackedStringArray()
		var raw := f.get_buffer(plen)
		var end := raw.size()
		while end > 0 and raw[end - 1] == 0: end -= 1
		var pname := raw.slice(0, end).get_string_from_utf8()
		if not pname.begins_with("res://"): pname = "res://" + pname.trim_prefix("/")
		out.append(pname)
		f.seek(f.get_position() + 36) # offset(8) + size(8) + md5(16) + flags(4)
	f.close()
	return out


static func _pck_folder_rels(entries: PackedStringArray, folder: String) -> PackedStringArray:
	var prefix := folder.trim_suffix("/") + "/"
	var rels := PackedStringArray()
	for entry in entries:
		if entry.begins_with(prefix):
			rels.append(entry.substr(prefix.length()))
	return rels


static func _write_courier_pack(courier, id: int, place: String) -> bool:
	var total_sz := int(courier.size(id))
	if total_sz <= 0:
		_unlink_temp(place)
		return false
	var file := FileAccess.open(place, FileAccess.WRITE)
	if file == null: return false
	# Pre-size once so Emscripten MEMFS allocates one Uint8Array instead of doubling 1->2->4->8->16 MiB.
	file.seek(total_sz - 1)
	file.store_8(0)
	file.seek(0)
	var fine := file.get_error() == OK
	var off := 0
	var chunk := 1 << 20
	while fine and off < total_sz:
		var part_raw = courier.slice(id, off, off + chunk)
		var part: PackedByteArray
		if part_raw is PackedByteArray:
			part = part_raw
		elif part_raw != null:
			part = JavaScriptBridge.js_buffer_to_packed_byte_array(part_raw)
			courier.release(part_raw)
		else:
			part = PackedByteArray()
		var expect_len := mini(chunk, total_sz - off)
		fine = part.size() == expect_len and file.store_buffer(part) and file.get_error() == OK
		part.clear()
		off += expect_len
	var written := file.get_length()
	file.close()
	if not fine or written != total_sz:
		_unlink_temp(place)
		return false
	return true


static func _mount_pack_file(folder: String, waiters: Array, place: String) -> bool:
	var entries := _pck_entries(place)
	var rels := _pck_folder_rels(entries, folder)
	if rels.is_empty():
		_unlink_temp(place)
		return false
	for w in waiters:
		var pr: String = w.proof
		if not pr.is_empty() and not rels.has(pr.trim_prefix("/")):
			_unlink_temp(place)
			return false
	var needs_replace := _dropped.has(folder)
	if not needs_replace:
		for entry in entries:
			if _dropped_entries.has(entry):
				needs_replace = true
				break
	if not ProjectSettings.load_resource_pack(place, needs_replace):
		_unlink_temp(place)
		return false
	for w in waiters:
		if not _present(folder, str(w.proof)):
			_unlink_temp(place)
			return false
	var held = _packs.get(folder)
	if not held is Array:
		held = held.values() if held is Dictionary else []
		_packs[folder] = held
	held.append(place)
	var mounted: Dictionary = _mounted_files.get_or_add(folder, {})
	for rel in rels: mounted[rel] = true
	var full_set: Dictionary = _mounted_entries.get_or_add(folder, {})
	for entry in entries:
		full_set[entry] = true
		_dropped_entries.erase(entry)
	return true


## A whole folder of the game that comes as one parcel (tools/play/parcel.gd), such as people who are far off when somebody starts: `later.bring("res://data/people", set_them_down)`. Once `then`
## is called its files lie where they always were, for whatever reads them. In an app, which has them, that is at once.
## `proof` as in whole().
func bring(folder: String, then: Callable, away := 0.0, proof := "") -> void:
	if whole(folder, proof):
		then.call()
		return
	var pck_path := folder + ".pck"
	var waiter := {"then": then, "proof": proof}
	if _busy.has(pck_path) and _busy[pck_path].has("pack_folder"):
		_busy[pck_path].waiters.append(waiter)
		_busy[pck_path].away = minf(_busy[pck_path].away, away)
		return
	if _wait.has(pck_path) and _wait[pck_path].has("pack_folder"):
		_wait[pck_path].waiters.append(waiter)
		_wait[pck_path].away = minf(_wait[pck_path].away, away)
		return
	if here(pck_path):
		var bytes := FileAccess.get_file_as_bytes(pck_path)
		_pack_seq += 1
		var place := OS.get_temp_dir().path_join("%s-%d-%d.pck" % [folder.get_file(), hash(folder), _pack_seq])
		var file := FileAccess.open(place, FileAccess.WRITE)
		var fine := file != null and file.store_buffer(bytes) and file.get_error() == OK
		if file: file.close()
		bytes.clear()
		if fine and _mount_pack_file(folder, [waiter], place):
			if then.is_valid(): then.call()
		else:
			_unlink_temp(place)
		return
	_wait[pck_path] = {"pack_folder": folder, "waiters": [waiter], "away": away, "tries": 0, "not_before": 0}


## Remove the temporary parcel file written by bring() once all assets inside it have been loaded into memory.
static func drop_pack(folder: String) -> void:
	if not _packs.has(folder) and not _mounted_files.has(folder): return
	_dropped[folder] = true
	_mounted_files.erase(folder)
	for entry in _mounted_entries.get(folder, {}).keys():
		_dropped_entries[entry] = true
	_mounted_entries.erase(folder)
	var held = _packs.get(folder, [])
	var places: Array = held.values() if held is Dictionary else held
	for place: String in places:
		_unlink_temp(place)
	_packs.erase(folder)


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


## Files that will be asked for further on, the nearest first: a new list takes the place of the one before. While nobody waits for anything they travel one at a time into the browser's own store,
## and not into the game's memory. Asking for one later brings it from there, also if the line has gone meanwhile. The server has to say that they never change, as serve.mjs does of what
## publish.mjs has laid out. Without the page's courier nothing happens.
func keep_ahead(paths: PackedStringArray) -> void:
	_ahead = paths


## How many of these files the browser was seen to take whole.
func kept(paths: PackedStringArray) -> int:
	var n := 0
	for path in paths: if _kept.get(path, false): n += 1
	return n


func _keep_on(now: int) -> void:
	if _courier == null: return
	if _keeping:
		var code := int(_courier.code(_keeping.id))
		var come := int(_courier.come(_keeping.id))
		if code < 0 and come != _keeping.come:
			_keeping.come = come
			_keeping.since = now
		if code < 0 and now - _keeping.since <= patience * 1000.0: return
		_courier.drop(_keeping.id)
		# Without a line it is tried again. What the server does not have is left to whoever needs it: ask() says so.
		if code > 0: _kept[_keeping.path] = code == 200
		else: _keep_after = now + 10000
		_keeping = {}
	# A road that is read file by file asks for the next one a moment after the last: that is no pause.
	if not _busy.is_empty(): _keep_after = maxi(_keep_after, now + roundi(calm * 1000.0))
	if now < _keep_after: return
	for path in _ahead:
		if _kept.has(path) or _wait.has(path) or here(path): continue
		_count += 1
		_keeping = {"path": path, "id": _count, "come": 0, "since": now}
		_courier.ask(_count, address(path), "keep")
		return
	_ahead = PackedStringArray()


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
				if row.has("pack_folder"):
					var total_sz := 0
					var ok := false
					var folder: String = row.pack_folder
					var waiters: Array = row.waiters
					if code == 200:
						total_sz = int(_courier.size(row.id))
						_pack_seq += 1
						var place := OS.get_temp_dir().path_join("%s-%d-%d.pck" % [folder.get_file(), hash(folder), _pack_seq])
						var fine := _write_courier_pack(_courier, row.id, place)
						_over(path, row) # immediately detaches/frees JS ArrayBuffer via transfer(0)
						if fine: ok = _mount_pack_file(folder, waiters, place)
					else:
						_over(path, row)
					if ok:
						_hear()
						arrived += total_sz
						for w in waiters:
							if w.then.is_valid(): w.then.call()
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
	_keep_on(now)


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
	if row.has("pack_folder"):
		var folder: String = row.pack_folder
		var waiters: Array = row.waiters
		if result == HTTPRequest.RESULT_SUCCESS and code == 200:
			var total_sz := bytes.size()
			_pack_seq += 1
			var place := OS.get_temp_dir().path_join("%s-%d-%d.pck" % [folder.get_file(), hash(folder), _pack_seq])
			var file := FileAccess.open(place, FileAccess.WRITE)
			var fine := file != null and file.store_buffer(bytes) and file.get_error() == OK
			if file: file.close()
			bytes.clear()
			if fine and _mount_pack_file(folder, waiters, place):
				_hear()
				arrived += total_sz
				for w in waiters:
					if w.then.is_valid(): w.then.call()
			else:
				_unlink_temp(place)
				_again(path, row, "not what it should be")
		else:
			bytes.clear()
			_again(path, row, "%d, %d" % [result, code])
		return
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
		if _keeping: _courier.drop(_keeping.id)


func _over(path: String, row: Dictionary) -> void:
	if row.line: row.line.queue_free()
	if row.id: _courier.drop(row.id)
	_busy.erase(path)


func _hear() -> void:
	_heard = Time.get_ticks_msec()
	_refused = false


func _again(path: String, row: Dictionary, why: String) -> void:
	if row.get("optional", false): return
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
