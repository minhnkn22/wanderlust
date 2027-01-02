extends SceneTree
## Packs the pictures of a place for graphics cards, once, before it is played or exported: a quarter of their memory, and a quicker start.
##
##   godot --headless --path game --script /WHERE/atum/tools/play/pack.gd
##
## It starts the game without a screen, packs whatever that asks for (and any foliage sheets and imported textures inside mounted places under res://places/),
## writes data/pictures (see addons/anka_world/pictures.gd), updates texture .import sidecars under res://places/ per each place.package.json `pictures`
## rules (defaulting to VRAM compression with mipmaps), and runs Godot --import when any .import changed. Needs the Godot editor's program, not an exported game.
## Run it again when scans, plants, people, goods, cars or mounted places change: packed.py tells.

const Fleet := preload("res://addons/anka_world/streets/fleet.gd")
const Grove := preload("res://addons/anka_world/planting/grove.gd")
const Pictures := preload("res://addons/anka_world/pictures.gd")
const Place := preload("res://addons/anka_world/place.gd")

const PICTURE_EXTS := [".png", ".jpg", ".jpeg", ".webp"]
const PICTURE_MODES := {"lossless": "0", "vram": "2"}
const PICTURE_NORMALS := {"auto": "0", "enabled": "1", "disabled": "2"}


func _initialize() -> void: run.call_deferred()


static func _segment_match(text: String, pattern: String) -> bool:
	return text.match(pattern)


static func _match_parts(path_parts: PackedStringArray, pat_parts: PackedStringArray, pi: int, qi: int) -> bool:
	while qi < pat_parts.size():
		var pat := pat_parts[qi]
		if pat == "**":
			if qi + 1 == pat_parts.size(): return true
			for skip in range(pi, path_parts.size() + 1):
				if _match_parts(path_parts, pat_parts, skip, qi + 1): return true
			return false
		if pi >= path_parts.size() or not _segment_match(path_parts[pi], pat): return false
		pi += 1
		qi += 1
	return pi == path_parts.size()


static func _picture_settings(rel: String, pictures: Dictionary) -> Dictionary:
	var out := {"mode": "vram", "mipmaps": true, "high_quality": false, "normal_map": "auto"}
	var defaults = pictures.get("default")
	if defaults is Dictionary:
		for k in out.keys():
			if defaults.has(k): out[k] = defaults[k]
	var rules = pictures.get("rules")
	if rules is Array:
		var rel_parts := rel.split("/")
		for rule in rules:
			if not (rule is Dictionary) or not (rule.get("match") is String): continue
			if _match_parts(rel_parts, String(rule.match).split("/"), 0, 0):
				for k in out.keys():
					if rule.has(k): out[k] = rule[k]
	return out


static func _import_params(settings: Dictionary) -> Dictionary:
	return {
		"compress/mode": String(PICTURE_MODES.get(String(settings.mode), "2")),
		"compress/high_quality": "true" if bool(settings.high_quality) else "false",
		"compress/normal_map": String(PICTURE_NORMALS.get(String(settings.normal_map), "0")),
		"mipmaps/generate": "true" if bool(settings.mipmaps) else "false",
	}


static func _ensure_import(res_path: String, settings: Dictionary) -> bool:
	var sidecar := res_path + ".import"
	var want := _import_params(settings)
	if not FileAccess.file_exists(sidecar):
		var fresh := FileAccess.open(sidecar, FileAccess.WRITE)
		if fresh == null: return false
		fresh.store_string(
			"[remap]\n\nimporter=\"texture\"\ntype=\"CompressedTexture2D\"\n\n[params]\n\n"
			+ "compress/mode=%s\ncompress/high_quality=%s\ncompress/normal_map=%s\nmipmaps/generate=%s\n"
			% [want["compress/mode"], want["compress/high_quality"], want["compress/normal_map"], want["mipmaps/generate"]]
		)
		return true
	var text := FileAccess.get_file_as_string(sidecar)
	var lines := text.split("\n")
	var have := {}
	var in_params := false
	for line in lines:
		var s := line.strip_edges()
		if s.begins_with("[") and s.ends_with("]"):
			in_params = s == "[params]"
			continue
		if in_params and s.contains("="):
			var eq := s.find("=")
			have[s.substr(0, eq).strip_edges()] = s.substr(eq + 1).strip_edges()
	var ok := true
	for k in want:
		if String(have.get(k, "")) != String(want[k]):
			ok = false
			break
	if ok: return false
	var out := PackedStringArray()
	in_params = false
	var seen := {}
	var inserted := false
	for line in lines:
		var s := line.strip_edges()
		if s.begins_with("[") and s.ends_with("]"):
			if in_params:
				for k in want:
					if not seen.has(k): out.append("%s=%s" % [k, want[k]])
				inserted = true
			in_params = s == "[params]"
			out.append(line)
			continue
		if in_params and s.contains("="):
			var eq := s.find("=")
			var key := s.substr(0, eq).strip_edges()
			if want.has(key):
				out.append("%s=%s" % [key, want[key]])
				seen[key] = true
				continue
		out.append(line)
	if in_params and not inserted:
		for k in want:
			if not seen.has(k): out.append("%s=%s" % [k, want[k]])
	elif not inserted:
		out.append("")
		out.append("[params]")
		out.append("")
		for k in want: out.append("%s=%s" % [k, want[k]])
	var f := FileAccess.open(sidecar, FileAccess.WRITE)
	if f == null: return false
	f.store_string("\n".join(out) + ("\n" if not out.is_empty() and out[out.size() - 1] != "" else ""))
	return true


func _walk_place(root_dir: String, rel_dir: String, pictures: Dictionary, counts: Dictionary) -> void:
	var full := root_dir if rel_dir.is_empty() else root_dir.path_join(rel_dir)
	var dir := DirAccess.open(full)
	if dir == null: return
	var subdirs := PackedStringArray()
	var files := PackedStringArray()
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if not name.begins_with("."):
			if dir.current_is_dir(): subdirs.append(name)
			else: files.append(name)
		name = dir.get_next()
	subdirs.sort()
	files.sort()
	for fn in files:
		var rel := fn if rel_dir.is_empty() else rel_dir + "/" + fn
		var low := fn.to_lower()
		var res_path := full.path_join(fn)
		if low.ends_with(".leaf.bin"):
			Grove.picture(res_path)
			counts.leaves += 1
			continue
		for ext in PICTURE_EXTS:
			if low.ends_with(ext):
				counts.checked += 1
				var settings := _picture_settings(rel, pictures)
				if _ensure_import(res_path, settings):
					counts.updated += 1
					counts.needs_import = true
				elif not bool(counts.needs_import):
					var txt := FileAccess.get_file_as_string(res_path + ".import")
					if not txt.contains("dest_files=["):
						counts.needs_import = true
					elif String(settings.mode) == "vram" and not txt.contains("\"vram_texture\": true"):
						counts.needs_import = true
					elif String(settings.mode) == "lossless" and txt.contains("\"vram_texture\": true"):
						counts.needs_import = true
				break
	for sd in subdirs:
		var next_rel := sd if rel_dir.is_empty() else rel_dir + "/" + sd
		_walk_place(root_dir, next_rel, pictures, counts)


func _pack_places() -> Dictionary:
	var counts := {"places": 0, "checked": 0, "updated": 0, "leaves": 0, "needs_import": false}
	for id in Place.mounted():
		counts.places += 1
		var manifest := Place.manifest(id)
		var raw_pics = manifest.get("pictures")
		var pictures: Dictionary = raw_pics if raw_pics is Dictionary else {}
		_walk_place(Place.root(id), "", pictures, counts)
	return counts


func run() -> void:
	Pictures.packing = true
	var begun := Time.get_ticks_msec()
	var place_counts := _pack_places()
	var game: Node = null
	if ResourceLoader.exists("res://main.tscn"):
		var packed_scene := load("res://main.tscn") as PackedScene
		if packed_scene:
			game = packed_scene.instantiate()
			root.add_child(game)
			game.set_process(false)
			await process_frame
			# Vehicles read theirs when somebody comes near.
			for node in game.find_children("*", "Node3D", true, false):
				if node is Fleet: node.prepare()
	var stay := Pictures.tidy()
	var bytes := 0
	for name in DirAccess.get_files_at(Pictures.folder) if stay else PackedStringArray():
		bytes += FileAccess.open(Pictures.folder.path_join(name), FileAccess.READ).get_length()
	if game:
		game.queue_free()
		await process_frame
	if bool(place_counts.needs_import):
		var proj := ProjectSettings.globalize_path("res://")
		var out := []
		var rc := OS.execute(OS.get_executable_path(), ["--headless", "--path", proj, "--import"], out, true)
		if rc != 0:
			push_error("Re-import after updating place picture settings failed (%d):\n%s" % [rc, "\n".join(out)])
			quit(1)
			return
	print("PACKED %d pictures, %.0f MB in %s, %.0f s" % [stay, bytes / 1048576.0, Pictures.folder, (Time.get_ticks_msec() - begun) / 1000.0])
	if int(place_counts.places) > 0:
		print("PLACE IMPORTS %d/%d updated across %d places (%d foliage sheets)" % [
			place_counts.updated, place_counts.checked, place_counts.places, place_counts.leaves
		])
	quit()
