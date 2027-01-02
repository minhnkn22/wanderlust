extends Node3D
## One stretch of a long road: its ground, streets, bridges and sea, what grows there, who stands there, all out of one folder made by tools/landscape. It knows its own metres only, and lies
## where road.gd puts it. A place that is a single stretch can use it alone.
##
##   var here := Stretch.new()
##   add_child(here)
##   here.take(Stretch.read("res://data/stretches/bixby", row), look)      # `read` on any thread: it takes some seconds
##   here.fill(eye)
##   here.follow(dt, eye)                                                  # every frame, both in the world
##
## In the folder: town/, ground.webp, and if there are any growth.json with floor.webp, shore.json, falls.json, bridges/*, parked.json, people.json,
## houses/ of tools/houses/scattered.py.

const Town := preload("../streets/town.gd")
const Land := preload("../landscape/land.gd")
const Surface := preload("../landscape/ground.gd")
const Sea := preload("../water/sea.gd")
const Growth := preload("../planting/growth.gd")
const Bridge := preload("../streets/bridge.gd")
const Parked := preload("../streets/lot_cars.gd")
const Visitors := preload("../people/visitors.gd")
const Fall := preload("../water/fall.gd")
const Network := preload("../streets/network.gd")
const Middle := preload("../streets/middle.gd")
const Fronts := preload("../fronts/fronts.gd")
const Footing := preload("../streets/footing.gd")
const Later := preload("later.gd")
## What the town draws of open ground, which is the land's to dress.
const GROUND := ["ground", "grass", "wood", "sand", "path"]
# Metres from its parked cars and people within which they are looked after.
const CLOSE := 700.0
# And within which they are made, one kind a frame.
const NEARER := 1600.0

var id := ""
## Where its zero lies on the road's map, in whole metres east and south.
var at := Vector2i.ZERO
## The ground that is its own to draw, and the sides through which the road goes on: 0 west, 1 north, 2 east, 3 south.
var own := Rect2(-1e9, -1e9, 2e9, 2e9)
var ends := []
var folder := ""
var town: Town
var land: Land
var sea: Sea
var _swell := Rect2()
var growth: Growth
var net: Network
## { level, shore }, for audio/coast_sound.gd, or {}.
var shore := {}
## The waterfalls that its map knows, each a water/fall.gd. Those that it draws are visible.
var falls: Array[Fall] = []
var parked: Parked
var visitors: Visitors
var bridges: Array[Bridge] = []
## The houses, if somebody measured them. Without, the town draws its own plain ones.
var houses: Fronts
var _styles := {}
var materials: Array[ShaderMaterial] = []
var _to_come: Array[Callable] = []
var _look := {}
var _lit := []


## Incremental reader that loads a stretch in ~4 ms slices (from local disk or streamed directly over Later without MEMFS).
class Reader:
	extends RefCounted
	var from := ""
	var row := {}
	var look := {}
	var remote_town := ""
	var consume_staged := false
	var budget_ms := 4.0
	var done := false
	var result := {}
	var timings := {}
	var _later: Later = null
	var _manifest := {}
	var _away := 0.0
	var _phase := 0
	var _out := {}
	var _plan := {}
	var _preloaded_tex := {}
	var _waiting_path := ""
	var _got_bytes := PackedByteArray()
	var _got_inflated := false
	var _got_tex: Texture2D = null
	var _has_got := false
	var _gen := 0
	var _heights_dec: Land.Heights.Decoder = null
	var _bed_half := PackedByteArray()
	var _bed_row := 0
	var _levels_bytes := PackedByteArray()
	var _wall_idx := 0
	var _net_loader: Network.Loader = null
	var _swell_json := ""
	var _extra_idx := 0
	var _house_files := ["houses/styles.json", "houses/index.json", "houses/records.bin", "houses/roofs.bin", "houses/boxes.bin"]
	var _house_idx := 0
	var _houses_bytes := {}
	var _bridge_names: PackedStringArray = PackedStringArray()
	var _bridge_idx := 0
	var _bridge_meta := {}
	var _bridge_pieces := {}
	var _bridge_piece_idx := 0

	static func begin(folder_: String, row_ := {}, look_ := {}, remote_town_ := "", consume_staged_ := false, preloaded_tex_ := {}) -> Reader:
		var r := Reader.new()
		r.from = folder_
		r.row = row_
		r.look = look_
		r.remote_town = remote_town_
		r.consume_staged = consume_staged_
		r._preloaded_tex = preloaded_tex_
		return r

	static func begin_remote(remote_base: String, row_: Dictionary, look_: Dictionary, later_: Later, manifest_files: Array, away_ := 0.0) -> Reader:
		var r := Reader.new()
		r.from = remote_base
		r.row = row_
		r.look = look_
		r.remote_town = remote_base.path_join("town")
		r._later = later_
		r._away = away_
		for f in manifest_files: r._manifest[String(f)] = true
		return r

	func is_remote() -> bool:
		return _later != null

	func cancel() -> void:
		_gen += 1
		if _later and not _waiting_path.is_empty():
			_later.cancel(_waiting_path)
		_waiting_path = ""
		if _heights_dec: _heights_dec.cancel()
		if _net_loader: _net_loader.cancel()
		_heights_dec = null
		_net_loader = null
		_got_bytes = PackedByteArray()
		_got_tex = null
		_bed_half = PackedByteArray()
		_levels_bytes = PackedByteArray()
		_houses_bytes.clear()
		_bridge_pieces.clear()
		for one in _out.get("bridges", []):
			if is_instance_valid(one): one.free()
		_out.clear()
		result.clear()
		done = true

	static func _drop_file(path: String) -> void:
		if path.is_empty() or not FileAccess.file_exists(path): return
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f: f.close()
		DirAccess.remove_absolute(path)

	static func _drop_dir(path: String) -> void:
		if path.is_empty() or not DirAccess.dir_exists_absolute(path): return
		for sub in DirAccess.get_directories_at(path): _drop_dir(path.path_join(sub))
		for file in DirAccess.get_files_at(path): _drop_file(path.path_join(file))
		DirAccess.remove_absolute(path)

	static func _bed_picture(heights: Land.Heights) -> ImageTexture:
		var cols := heights.columns
		var rows := heights.rows
		var band := 256
		if cols * rows <= cols * band:
			var small := Image.create_from_data(cols, rows, false, Image.FORMAT_RF, heights.y.to_byte_array())
			small.convert(Image.FORMAT_RH)
			return ImageTexture.create_from_image(small)
		var half := PackedByteArray()
		var r := 0
		while r < rows:
			var take := mini(band, rows - r)
			var chunk := Image.create_from_data(cols, take, false, Image.FORMAT_RF, heights.y.slice(r * cols, (r + take) * cols).to_byte_array())
			chunk.convert(Image.FORMAT_RH)
			half.append_array(chunk.get_data())
			r += take
		var image := Image.create_from_data(cols, rows, false, Image.FORMAT_RH, half)
		half.clear()
		return ImageTexture.create_from_image(image)

	func _note(part: String, began_usec: int) -> void:
		var ms := (Time.get_ticks_usec() - began_usec) * 0.001
		if not timings.has(part): timings[part] = {"calls": 0, "total_ms": 0.0, "max_ms": 0.0}
		var rec: Dictionary = timings[part]
		rec.calls += 1
		rec.total_ms += ms
		if ms > rec.max_ms: rec.max_ms = ms

	func _has_file(rel: String) -> bool:
		return _manifest.has(rel) if _later != null else FileAccess.file_exists(from.path_join(rel))

	func _has_picture(rel: String) -> bool:
		var atex := rel.get_basename() + ".atex"
		if _later != null:
			return _manifest.has(rel) or _manifest.has(atex)
		return _preloaded_tex.has(rel) or _preloaded_tex.has(atex) or FileAccess.file_exists(from.path_join(rel)) or FileAccess.file_exists(from.path_join(atex))

	func _pick_picture(base_rel: String) -> String:
		var atex := base_rel.get_basename() + ".atex"
		if _later != null:
			if _manifest.has(atex) and OS.has_feature("bptc"): return atex
			return base_rel
		return base_rel

	# Fetch one remote file as bytes; returns true when bytes are ready in _got_bytes.
	func _need_bytes(rel: String, inflate := false) -> bool:
		if _later == null:
			var p := from.path_join(rel)
			_got_bytes = FileAccess.get_file_as_bytes(p)
			_got_inflated = false
			if consume_staged: _drop_file(p)
			return true
		if _has_got:
			_has_got = false
			return true
		if _waiting_path.is_empty():
			var rpath := from.path_join(rel)
			_waiting_path = rpath
			var gen := _gen
			if inflate:
				_later.ask_inflated(rpath, func(bytes: PackedByteArray, was_inflated: bool) -> bool:
					if gen != _gen or _waiting_path != rpath: return true
					if bytes.is_empty(): return false
					_waiting_path = ""
					_got_bytes = bytes
					_got_inflated = was_inflated
					_has_got = true
					return true, _away)
			else:
				_later.ask(rpath, func(bytes: PackedByteArray) -> bool:
					if gen != _gen or _waiting_path != rpath: return true
					if bytes.is_empty(): return false
					_waiting_path = ""
					_got_bytes = bytes
					_got_inflated = false
					_has_got = true
					return true, _away)
			_later.hurry()
		return false

	# Fetch one remote picture directly into an ImageTexture (zero MEMFS & zero WASM slice copy).
	func _need_tex(rel: String) -> bool:
		if _later == null:
			if _preloaded_tex.has(rel):
				_got_tex = _preloaded_tex[rel]
				_preloaded_tex.erase(rel)
				return true
			var atex := rel.get_basename() + ".atex"
			if _preloaded_tex.has(atex):
				_got_tex = _preloaded_tex[atex]
				_preloaded_tex.erase(atex)
				return true
			var p := from.path_join(rel)
			_got_tex = Surface.picture(p)
			if consume_staged:
				_drop_file(p)
				_drop_file(p.get_basename() + ".atex")
			return true
		if _has_got:
			_has_got = false
			return true
		if _waiting_path.is_empty():
			var rpath := from.path_join(rel)
			_waiting_path = rpath
			var gen := _gen
			_later.ask_texture(rpath, func(tex: ImageTexture) -> bool:
				if gen != _gen or _waiting_path != rpath: return true
				if tex == null: return false
				_waiting_path = ""
				_got_tex = tex
				_has_got = true
				return true, _away)
			_later.hurry()
		return false

	func step(budget_override_usec := -1) -> bool:
		if done: return true
		var budget_usec := int(budget_ms * 1000.0) if budget_override_usec < 0 else budget_override_usec
		match _phase:
			0:
				# Phase 0: town/town.json
				if not _has_file("town/town.json"):
					_fail()
					return true
				if not _need_bytes("town/town.json"): return false
				var t0 := Time.get_ticks_usec()
				var text := _got_bytes.get_string_from_utf8()
				_got_bytes = PackedByteArray()
				var parsed = JSON.parse_string(text)
				text = ""
				if not parsed is Dictionary or parsed.get("version") != 1.0 or not parsed.has("land"):
					_fail()
					return true
				_plan = parsed
				_out = {"folder": from, "row": row, "town": {"folder": from.path_join("town"), "plan": _plan, "footing": Footing.new()}, "net": Network.new(), "bridges": []}
				if not remote_town.is_empty(): _out.remote_town = remote_town
				_note("town_json", t0)
				_phase = 1
			1:
				# Phase 1: ground picture straight to GPU (before land.bin so source bytes never overlap in WASM).
				var grel := _pick_picture("ground.webp")
				if not _need_tex(grel): return false
				var t0 := Time.get_ticks_usec()
				_out.photo = _got_tex
				_got_tex = null
				_note("ground_tex", t0)
				if _out.photo == null:
					_fail()
					return true
				_phase = 2
			2:
				# Phase 2: growth.json header (floor-only mode fetches floor picture right away before land.bin).
				var skip_plants := not look.is_empty() and not look.has("plants")
				if not _has_file("growth.json") or not skip_plants:
					_phase = 4
					return false
				if not _need_bytes("growth.json"): return false
				var t0 := Time.get_ticks_usec()
				var text := _got_bytes.get_string_from_utf8()
				_got_bytes = PackedByteArray()
				var grown := Growth.new()
				if grown.open_floor_text(text):
					_out.growth = grown
				_note("growth_json", t0)
				_phase = 3 if (_out.has("growth") and _out.growth.below) else 4
			3:
				# Phase 3: floor picture straight to GPU.
				var frel := _pick_picture(String(_out.growth.below))
				if not _has_picture(frel):
					_phase = 4
					return false
				if not _need_tex(frel): return false
				var t0 := Time.get_ticks_usec()
				_out.below = _got_tex
				_got_tex = null
				_note("floor_tex", t0)
				_phase = 4
			4:
				# Phase 4: town/land.bin -> incremental Heights.Decoder (4 ms slices).
				if _heights_dec == null:
					var lrel := "town/" + String(_plan.land.file)
					if not _has_file(lrel):
						_fail()
						return true
					if not _need_bytes(lrel, true): return false
					var t0 := Time.get_ticks_usec()
					var packed := _got_bytes
					var was_inf := _got_inflated
					_got_bytes = PackedByteArray()
					_got_inflated = false
					_heights_dec = Land.Heights.Decoder.begin_bytes(_plan.land, packed, Land.Heights, was_inf)
					_heights_dec.step(budget_usec)
					_note("land_decode", t0)
					if not _heights_dec.done: return false
				else:
					var t0 := Time.get_ticks_usec()
					_heights_dec.step(budget_usec)
					_note("land_decode", t0)
					if not _heights_dec.done: return false
				var land_res := _heights_dec.result
				_heights_dec = null
				if land_res.is_empty():
					_fail()
					return true
				_out.town.land = land_res
				_bed_half = PackedByteArray()
				_bed_row = 0
				_phase = 5
			5:
				# Phase 5: bed R16F texture built in 64-row bands within 4 ms budget; upload runs on its own step.
				var t0 := Time.get_ticks_usec()
				var heights: Land.Heights = _out.town.land.heights
				var cols := heights.columns
				var rows := heights.rows
				if _bed_row < rows:
					var band := 64
					while _bed_row < rows:
						var take := mini(band, rows - _bed_row)
						var chunk := Image.create_from_data(cols, take, false, Image.FORMAT_RF, heights.y.slice(_bed_row * cols, (_bed_row + take) * cols).to_byte_array())
						chunk.convert(Image.FORMAT_RH)
						_bed_half.append_array(chunk.get_data())
						_bed_row += take
						if budget_usec > 0 and Time.get_ticks_usec() - t0 >= budget_usec:
							_note("bed_tex", t0)
							return false
					_note("bed_tex", t0)
					if budget_usec > 0: return false
					t0 = Time.get_ticks_usec()
				var image := Image.create_from_data(cols, rows, false, Image.FORMAT_RH, _bed_half)
				_bed_half = PackedByteArray()
				_out.bed = ImageTexture.create_from_image(image)
				_note("bed_upload", t0)
				# If plants are enabled (local native/desktop), open full Growth now that heights exist.
				if _later == null and not _out.has("growth") and _has_file("growth.json"):
					var t1 := Time.get_ticks_usec()
					var grown := Growth.new()
					if grown.open(from.path_join("growth.json"), heights):
						_out.growth = grown
						if grown.below:
							var brel := String(grown.below)
							var batex := brel.get_basename() + ".atex"
							if _preloaded_tex.has(batex):
								_out.below = _preloaded_tex[batex]
								_preloaded_tex.erase(batex)
							elif _preloaded_tex.has(brel):
								_out.below = _preloaded_tex[brel]
								_preloaded_tex.erase(brel)
							else:
								_out.below = Surface.picture(from.path_join(brel))
								if consume_staged:
									_drop_file(from.path_join(brel))
									_drop_file(from.path_join(batex))
					if consume_staged:
						_drop_file(from.path_join("growth.json"))
						_drop_file(from.path_join("growth.bin"))
					_note("growth_full", t1)
				_phase = 6
			6:
				# Phase 6: levels.bin
				if not _has_file("town/levels.bin"):
					_levels_bytes = PackedByteArray()
					_phase = 7
					return false
				if not _need_bytes("town/levels.bin"): return false
				_levels_bytes = _got_bytes
				_got_bytes = PackedByteArray()
				_phase = 7
			7:
				# Phase 7: walls.bin + Footing.open_from_bytes (sparse _over, no ground.y copy) + budgeted wall sort.
				var walls_bytes := PackedByteArray()
				if _has_file("town/walls.bin"):
					if not _need_bytes("town/walls.bin"): return false
					walls_bytes = _got_bytes
					_got_bytes = PackedByteArray()
				var t0 := Time.get_ticks_usec()
				var footing: Footing = _out.town.footing
				footing.open_from_bytes(_plan, from.path_join("town"), _levels_bytes, walls_bytes, _out.town.land.heights, false)
				_levels_bytes = PackedByteArray()
				walls_bytes = PackedByteArray()
				_wall_idx = footing.step_sort_walls(0, budget_usec)
				_note("footing", t0)
				_phase = 8 if _wall_idx < footing._walls.size() / 5 else 9
			8:
				var t0 := Time.get_ticks_usec()
				var footing: Footing = _out.town.footing
				_wall_idx = footing.step_sort_walls(_wall_idx, budget_usec)
				_note("footing", t0)
				if _wall_idx >= footing._walls.size() / 5: _phase = 9
			9:
				# Phase 9: network.json -> incremental Network.Loader (4 ms slices).
				if _net_loader == null:
					if not _has_file("town/network.json"):
						_fail()
						return true
					if not _need_bytes("town/network.json"): return false
					var t0 := Time.get_ticks_usec()
					var nb := _got_bytes
					_got_bytes = PackedByteArray()
					_net_loader = Network.Loader.begin_bytes(_out.net, nb)
					_net_loader.step(budget_usec)
					_note("network", t0)
					if not _net_loader.done: return false
				else:
					var t0 := Time.get_ticks_usec()
					_net_loader.step(budget_usec)
					_note("network", t0)
					if not _net_loader.done: return false
				var net_ok := _net_loader.ok
				_net_loader = null
				if not net_ok:
					_fail()
					return true
				_phase = 10
			10:
				# Phase 10: swell.json + swell.bin
				if not look.get("sea", {}) or not _has_file("swell.json") or not _has_file("swell.bin"):
					_phase = 12
					return false
				if not _need_bytes("swell.json"): return false
				_swell_json = _got_bytes.get_string_from_utf8()
				_got_bytes = PackedByteArray()
				_phase = 11
			11:
				if not _need_bytes("swell.bin"): return false
				var t0 := Time.get_ticks_usec()
				var sb := _got_bytes
				_got_bytes = PackedByteArray()
				_out.swell = Sea.bent_from_bytes(_swell_json, sb)
				_swell_json = ""
				_note("swell", t0)
				_phase = 12
			12:
				# Phase 12: optional small JSONs (shore, falls, parked, people).
				var extras := ["shore", "falls", "parked", "people"]
				while _extra_idx < extras.size() and not _has_file(extras[_extra_idx] + ".json"):
					_extra_idx += 1
				if _extra_idx >= extras.size():
					_phase = 13
					return false
				var what: String = extras[_extra_idx]
				if not _need_bytes(what + ".json"): return false
				var t0 := Time.get_ticks_usec()
				var text := _got_bytes.get_string_from_utf8()
				_got_bytes = PackedByteArray()
				_out[what] = JSON.parse_string(text)
				_note("extras", t0)
				_extra_idx += 1
				if _extra_idx >= extras.size(): _phase = 13
			13:
				# Phase 13: houses/* (remote fetches raw buffers; local reads styles.json and Fronts reads folder).
				if not _has_file("houses/index.json"):
					_phase = 14
					_init_bridges()
					return done
				if _later == null:
					var t0 := Time.get_ticks_usec()
					_out.houses = JSON.parse_string(FileAccess.get_file_as_string(from.path_join("houses/styles.json")))
					_note("houses", t0)
					_phase = 14
					_init_bridges()
					return done
				while _house_idx < _house_files.size() and not _has_file(_house_files[_house_idx]):
					_house_idx += 1
				if _house_idx >= _house_files.size():
					_out.houses_bytes = _houses_bytes
					_houses_bytes = {}
					_phase = 14
					_init_bridges()
					return done
				var hrel: String = _house_files[_house_idx]
				if not _need_bytes(hrel): return false
				var t0 := Time.get_ticks_usec()
				if hrel == "houses/styles.json":
					_out.houses = JSON.parse_string(_got_bytes.get_string_from_utf8())
				elif hrel == "houses/index.json":
					_houses_bytes["index"] = _got_bytes.get_string_from_utf8()
				else:
					_houses_bytes[hrel.get_file()] = _got_bytes
				_got_bytes = PackedByteArray()
				_note("houses", t0)
				_house_idx += 1
				if _house_idx >= _house_files.size():
					_out.houses_bytes = _houses_bytes
					_houses_bytes = {}
					_phase = 14
					_init_bridges()
					return done
			14:
				# Phase 14: bridges (one bridge per step; remote fetches bridge.json + piece glbs sequentially).
				if _bridge_idx >= _bridge_names.size():
					result = _out
					done = true
					return true
				var bname: String = _bridge_names[_bridge_idx]
				if _later == null:
					var t0 := Time.get_ticks_usec()
					var bdir := from.path_join("bridges").path_join(bname)
					var bridge := Bridge.new()
					bridge.materials = look.get("bridges", {})
					_out.bridges.append(bridge)
					var ok := bridge.open(bdir, _out.town.footing)
					if consume_staged: _drop_dir(bdir)
					_note("bridges", t0)
					if not ok:
						_fail()
						return true
					_bridge_idx += 1
					if _bridge_idx >= _bridge_names.size():
						result = _out
						done = true
						return true
					return false
				if _bridge_meta.is_empty():
					var brel := "bridges/%s/bridge.json" % bname
					if not _need_bytes(brel): return false
					var parsed = JSON.parse_string(_got_bytes.get_string_from_utf8())
					_got_bytes = PackedByteArray()
					if not parsed is Dictionary or not parsed.get("pieces") is Array:
						_fail()
						return true
					_bridge_meta = parsed
					_bridge_pieces = {}
					_bridge_piece_idx = 0
					return false
				var pieces: Array = _bridge_meta.pieces
				if _bridge_piece_idx < pieces.size():
					var pname := String(pieces[_bridge_piece_idx])
					if not _need_bytes("bridges/%s/%s" % [bname, pname]): return false
					_bridge_pieces[pname] = _got_bytes
					_got_bytes = PackedByteArray()
					_bridge_piece_idx += 1
					return false
				var t0 := Time.get_ticks_usec()
				var bridge := Bridge.new()
				bridge.materials = look.get("bridges", {})
				_out.bridges.append(bridge)
				var ok := bridge.open_parsed(_bridge_meta, _bridge_pieces, _out.town.footing)
				_bridge_meta = {}
				_bridge_pieces = {}
				_note("bridges", t0)
				if not ok:
					_fail()
					return true
				_bridge_idx += 1
				if _bridge_idx >= _bridge_names.size():
					result = _out
					done = true
					return true
		return false

	func _init_bridges() -> void:
		_bridge_names = PackedStringArray()
		_bridge_idx = 0
		if _later == null:
			var shelf := from.path_join("bridges")
			if DirAccess.dir_exists_absolute(shelf): _bridge_names = DirAccess.get_directories_at(shelf)
		else:
			var seen := {}
			for rel in _manifest.keys():
				var s := String(rel)
				if s.begins_with("bridges/") and s.ends_with("/bridge.json"):
					var parts := s.split("/")
					if parts.size() >= 3 and not seen.has(parts[1]):
						seen[parts[1]] = true
						_bridge_names.append(parts[1])
		if _bridge_names.is_empty():
			result = _out
			done = true

	func _fail() -> void:
		for one in _out.get("bridges", []):
			if is_instance_valid(one): one.free()
		_out.clear()
		result.clear()
		done = true


## Truncate and unlink staged files already consumed by Stretch.read(), keeping only houses/ for Stretch.take() / end_at().
static func drop_staged_core(from: String) -> void:
	if from.is_empty() or not DirAccess.dir_exists_absolute(from): return
	for f in ["town/town.json", "town/land.bin", "town/levels.bin", "town/buildings.json", "town/network.json",
			"ground.webp", "ground.atex", "floor.webp", "floor.atex", "growth.json", "growth.bin",
			"swell.json", "swell.bin", "shore.json", "falls.json", "parked.json", "people.json"]:
		Reader._drop_file(from.path_join(f))
	Reader._drop_dir(from.path_join("bridges"))


## All of it that needs no scene, or {} if there is no such stretch. `row` is its line in the list of tools/landscape/onward.py, and `look` as for take().
static func read(from: String, row := {}, look := {}, preloaded_tex := {}) -> Dictionary:
	var town_ := Town.read(from.path_join("town"))
	if town_.is_empty() or not town_.has("land"): return {}
	var photo: Texture2D = preloaded_tex.get("ground.atex", preloaded_tex.get("ground.webp", null))
	if photo == null: photo = Surface.picture(from.path_join("ground.webp"))
	var out := {"folder": from, "row": row, "town": town_, "net": Network.new(), "photo": photo, "bed": picture(town_.land.heights)}
	if out.photo == null or not out.net.open(from.path_join("town")): return {}
	for what in ["shore", "falls", "parked", "people"]:
		if FileAccess.file_exists(from.path_join(what + ".json")): out[what] = JSON.parse_string(FileAccess.get_file_as_string(from.path_join(what + ".json")))
	if FileAccess.file_exists(from.path_join("growth.json")):
		var grown := Growth.new()
		var gpath := from.path_join("growth.json")
		var ok := grown.open_floor(gpath) if (not look.is_empty() and not look.has("plants")) else grown.open(gpath, town_.land.heights)
		if ok: out.growth = grown
		if out.has("growth") and grown.below:
			var btex: Texture2D = preloaded_tex.get(grown.below.get_basename() + ".atex", preloaded_tex.get(grown.below, null))
			out.below = btex if btex != null else Surface.picture(from.path_join(grown.below))
	if look.get("sea", {}): out.swell = Sea.bent(from)
	if FileAccess.file_exists(from.path_join("houses/index.json")): out.houses = JSON.parse_string(FileAccess.get_file_as_string(from.path_join("houses/styles.json")))
	out.bridges = []
	var shelf := from.path_join("bridges")
	if DirAccess.dir_exists_absolute(shelf):
		for name in DirAccess.get_directories_at(shelf):
			var bridge := Bridge.new()
			bridge.materials = look.get("bridges", {})
			out.bridges.append(bridge)
			if bridge.open(shelf.path_join(name), town_.footing): continue
			# A road over a hole is no road.
			for one in out.bridges: one.free()
			return {}
	return out


## The heights as a picture for the sea, half as fine as the ground: a seabed has no more to tell.
## Converts in row bands so a large stretch never allocates a full 32-bit float byte copy beside the grid.
static func picture(heights: Land.Heights) -> ImageTexture:
	return Reader._bed_picture(heights)


## `look`, what all stretches have in common:
##   scans      environment/scanned.gd, open
##   ground     which scan is what, as in landscape/ground.gd: {"plants", "soil", "rock", "cliff"}
##   finishes   materials of the streets by finish, for town.gd
##   bridges    materials of bridges by finish
##   sea        {"level", "wind", "way": [x, z], "swell", "length"}, or none for dry country. A bay's murky water adds "fades", "deep", "sand" as in water/sea.gd, tint()
##   cars, people   shelves for those who stand there: "res://assets/cars", "res://assets/people/lookout"
##   bind       a function that gets every new material that shows the air, such as light_rig.gd's bind()
##   houses     what the fronts of houses are told: a function that gets each new fronts/fronts.gd before its setup()
##   scrub      metres from which on the ground itself looks like scrub, as nobody draws it any more
##   shade      metres to which the sun's shade is drawn, 100 as Godot has it: directional_shadow_max_distance
##   reach      metres to which streets are seen, 4000
func take(got: Dictionary, look: Dictionary) -> bool:
	if got.is_empty(): return false
	folder = got.folder
	_look = look
	var row: Dictionary = got.row
	id = row.get("id", folder.get_file())
	name = id
	if row.has("at"): at = Vector2i(int(row.at[0]), int(row.at[1]))
	if row.has("own"): own = Rect2(row.own[0], row.own[1], row.own[2] - row.own[0], row.own[3] - row.own[1])
	ends = row.get("ends", []).map(func(side): return int(side))
	if row.has("open"):
		var open_sides = row.open if row.open is Array else [row.open]
		for side in open_sides: own = own.merge(_beyond(got.town.land.heights, int(side)))
	net = got.net
	shore = got.get("shore", {})
	growth = got.get("growth")
	var water: Dictionary = look.get("sea", {})
	var frame := Rect2(got.town.land.heights.x, got.town.land.heights.z, (got.town.land.heights.columns - 1) * got.town.land.heights.cell, (got.town.land.heights.rows - 1) * got.town.land.heights.cell)
	land = Land.new()
	add_child(land)
	land.own = own
	if look.has("incremental"): land.incremental = bool(look.incremental)
	if look.has("compress_land"): land.compress_vertices = bool(look.compress_land)
	if look.has("far_land"): land.farther = look.far_land
	land.material = Surface.surface(look.scans, got.photo, frame, look.ground)
	land.material.set_shader_parameter("scrub", Vector2(look.get("scrub", 0.0) if growth else 0.0, 2.4))
	if got.get("below"): Surface.below(land.material, got.below, growth.ground(), look.get("shade", 100.0))
	if water:
		land.water = water.level
		land.material.set_shader_parameter("water", water.level)
	land.take(got.town.land)
	materials.append(land.material)
	town = Town.new()
	add_child(town)
	town.own = own
	town.reach = look.get("reach", 4000.0)
	if look.has("later"): town.later = look.later
	if got.has("remote_town"): town.remote_folder = str(got.remote_town)
	if look.has("incremental"): town.incremental = bool(look.incremental)
	town.materials = look.get("finishes", {}).duplicate()
	# The town draws the strip beside its roads. It is the same ground.
	for finish in GROUND: town.materials[finish] = land.material
	_age_road(look.get("road_age", {}))
	if got.get("houses") is Dictionary:
		_styles = got.houses
		_build(look, got.get("houses_bytes", {}))
		got.erase("houses_bytes")
	town.take(got.town)
	town.set_network(net)
	town.footing.beyond = land
	if water:
		sea = Sea.new()
		add_child(sea)
		sea.setup(water.level, got.bed, Rect2(frame.position - Vector2.ONE * land.cell * 0.5, frame.size + Vector2.ONE * land.cell), got.photo, frame)
		sea.blow(water.wind, Vector2(water.way[0], water.way[1]), water.swell, water.length)
		sea.tint(water)
		# Reckoned for another swell it is of no use here.
		var swell: Dictionary = got.get("swell", {})
		if Sea.fits(swell, Vector2(water.way[0], water.way[1]), water.length):
			sea.bend(swell.late, swell.frame)
			_swell = swell.frame
		materials.append(sea.water)
	for one in got.get("falls", {}).get("falls", []):
		var fall := Fall.new()
		add_child(fall)
		if not fall.setup(one, land):
			fall.free()
			continue
		falls.append(fall)
		materials.append_array(fall.materials)
	claim()
	for mat in materials:
		if look.has("bind"): look.bind.call(mat)
		mat.set_shader_parameter("anka_air_share", 1.0)
	# Both neighbours know a bridge near their line. It is drawn by the one in whose ground its middle lies, and so with all that stands there.
	bridges.assign(got.bridges)
	for bridge in bridges:
		add_child(bridge)
		bridge.visible = own.has_point(bridge.middle)
	for what in ["parked", "people"]:
		if got.has(what): got[what] = got[what].filter(func(one): return own.has_point(Vector2(one.at[0], one.at[1])))
	# Those who stand there come when somebody comes near them.
	if got.has("parked") and look.has("cars"): _to_come.append(func():
		parked = Parked.new()
		add_child(parked)
		parked.beside(got.parked, look.cars, town.footing))
	if got.has("people") and look.has("people"): _to_come.append(func():
		visitors = Visitors.new()
		add_child(visitors)
		visitors.set_down(got.people, look.people, town.footing))
	return true


# The houses as they were measured, and none of the town's.
func _build(look: Dictionary, houses_bytes := {}) -> void:
	town.without = []
	houses = Fronts.new()
	houses.own = own
	houses.together = true
	if look.has("houses"): look.houses.call(houses)
	add_child(houses)
	var scans_arg = look.scans if DisplayServer.get_name() != "headless" else null
	var inc := bool(look.get("incremental", false))
	var ok := false
	if not houses_bytes.is_empty():
		ok = houses.setup_from_bytes(_styles, str(houses_bytes.get("index", "")), houses_bytes.get("records.bin", PackedByteArray()), houses_bytes.get("roofs.bin", PackedByteArray()), houses_bytes.get("boxes.bin", PackedByteArray()), scans_arg, inc)
	else:
		ok = houses.setup(_styles, folder.path_join("houses"), scans_arg)
	if not ok:
		houses.free()
		houses = null
		return
	if inc and not houses_bytes.is_empty():
		houses.queue_boxes()
	else:
		houses.boxes()
	houses.lie()
	if _lit: houses.light(_lit[0], _lit[1], _lit[2])
	town.without = ["wall", "roof"]
	if look.has("bind"):
		for mat in houses.materials(): look.bind.call(mat)


# Where the road ends for now, all ground that is known is drawn: the half beyond that side as well.
func _beyond(heights: Land.Heights, side: int) -> Rect2:
	var low := own.position
	var high := own.end
	match side:
		0: low.x = heights.x
		1: low.y = heights.z
		2: high.x = heights.x + (heights.columns - 1) * heights.cell
		3: high.y = heights.z + (heights.rows - 1) * heights.cell
	return Rect2(low, high - low)


## The road does not go on through that side after all, so all ground that is known there is drawn.
func end_at(side: int) -> void:
	own = own.merge(_beyond(land.heights, side))
	land.own = own
	land.take({"heights": land.heights, "taken": land._taken})
	town.own = own
	if houses:
		houses.free()
		_build(_look)
	town.take({"folder": town.folder, "plan": town.plan, "footing": town.footing, "land": town.ground})
	for bridge in bridges: bridge.visible = own.has_point(bridge.middle)
	claim()


## Which falls are drawn here: those that land in this ground or a step beyond it. Neighbours reckon a fall each on its own map, some centimetres apart, so at a line both may claim it. The road
## lets one of them have it.
func claim() -> void:
	for fall in falls: fall.visible = own.grow(1.0).has_point(Vector2(fall.foot.x, fall.foot.z))


## Its place in the world, where the world's zero lies at `origin` on the road's map. Patterns stay where they are.
func lie(origin: Vector2i) -> void:
	position = Vector3(at.x - origin.x, 0, at.y - origin.y)
	for mat in materials: mat.set_shader_parameter("anka_origin", Vector2(origin))
	if houses: houses.lie()
	# Pictures of the ground lie on the ground.
	var first := Vector2(land.x + position.x, land.z + position.z)
	var size := Vector2((land.columns - 1) * land.cell, (land.rows - 1) * land.cell)
	land.material.set_shader_parameter("photo_frame", Vector4(first.x, first.y, 1.0 / size.x, 1.0 / size.y))
	if growth:
		var under: Rect2 = growth.ground()
		land.material.set_shader_parameter("below_frame", Vector4(under.position.x + position.x, under.position.y + position.z, 1.0 / under.size.x, 1.0 / under.size.y))
	if sea:
		sea.water.set_shader_parameter("photo_frame", Vector4(first.x, first.y, 1.0 / size.x, 1.0 / size.y))
		sea.water.set_shader_parameter("bed_frame", Vector4(first.x - land.cell * 0.5, first.y - land.cell * 0.5, 1.0 / (size.x + land.cell), 1.0 / (size.y + land.cell)))
		if _swell.has_area(): sea.water.set_shader_parameter("late_frame", Vector4(_swell.position.x + position.x, _swell.position.y + position.z, 1.0 / _swell.size.x, 1.0 / _swell.size.y))


## Its own ground in the world.
func box() -> Rect2: return Rect2(own.position + Vector2(position.x, position.z), own.size)


## Metres from its own ground to somebody in the world. 0 inside.
func away(from: Vector3) -> float:
	var p := Vector2(from.x, from.z)
	var b := box()
	return p.distance_to(p.clamp(b.position, b.end))


# The years on a through road: {age, half_width, marks, bleach, dust, wet, lines: {finish: colour of the asphalt below}}, by streets/middle.gd. `wet` is the
# weather/wet.gd that has made the finishes, so that these get wet with them.
func _age_road(how: Dictionary) -> void:
	if how.is_empty() or not town.materials.get("road") is ShaderMaterial: return
	var middle := Middle.of(net)
	if middle == null: return
	var lines: Dictionary = how.get("lines", {})
	for finish: String in ["road"] + lines.keys():
		if not town.materials.get(finish) is ShaderMaterial: continue
		var own_ := how.duplicate()
		if lines.has(finish): own_.under = lines[finish]
		var mat := Middle.aged(town.materials[finish], own_)
		middle.bind(mat)
		town.materials[finish] = mat
		materials.append(mat)
		if how.get("wet"):
			how.wet.adopt(mat)
			tree_exited.connect(how.wet.leave.bind(mat), CONNECT_ONE_SHOT)


## Light on level ground outside, the way to the sun, and the share of rooms with a lamp on: fronts/fronts.gd, light().
func light(outside: Vector3, sun: Vector3, lit: float) -> void:
	_lit = [outside, sun, lit]
	if houses: houses.light(outside, sun, lit)


func complete(eye: Vector3) -> bool:
	if houses != null and not houses.ready_far(): return false
	if land.incremental: return land.near_complete(eye, 1600.0) and town.complete_near(eye, 400.0)
	return land.complete() and town.complete(eye)


## Synchronously build only immediate ground around `eye` (for incremental cross() without a multi-second full-stretch stall).
func fill_near(eye: Vector3, radius := 64.0) -> void:
	if houses:
		while not houses.ready_far(): houses.step_far()
	land.fill_near(eye, radius)


## All that is in sight, at once: behind a curtain.
func fill(eye: Vector3) -> void:
	town.fill(eye)
	if houses: houses.fill(eye - position)
	land.fill(eye)
	while _to_come: _to_come.pop_front().call()


func follow(dt: float, eye: Vector3) -> void:
	if houses and not houses.ready_far():
		houses.step_far()
	town.follow(eye)
	if houses and houses.ready_far(): houses.follow(eye - position)
	land.follow(eye)
	if sea: sea.show_at(dt, eye)
	for fall in falls: if fall.visible: fall.show_at(dt)
	var far := away(eye)
	if far < NEARER and _to_come: _to_come.pop_front().call()
	if far > CLOSE: return
	if parked: parked.sync(eye - position)
	if visitors: visitors.step(dt, eye - position)


## Release heavy CPU/GPU references immediately on eviction (before queue_free completes).
func release_memory() -> void:
	if land: land.close()
	if town:
		if town.footing: town.footing.release_memory()
		town.close()
	# A restart can evict this stretch before Traffic.carry_over reads its old
	# lanes. Drop our reference now. The last owner frees the network arrays.
	net = null
	if houses: houses.release_memory()
	if sea:
		sea.mesh = null
		sea.material_override = null
	materials.clear()
	bridges.clear()
	falls.clear()
	_to_come.clear()
	_look = {}
	growth = null


func _exit_tree() -> void:
	materials.clear()
	bridges.clear()
	falls.clear()
	_to_come.clear()
	_look = {}
	growth = null
	net = null
