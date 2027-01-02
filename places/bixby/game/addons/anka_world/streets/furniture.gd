extends Node3D
## Street furniture and road signs built by tools/streets/furniture.py for any country's rules.
##
##   var furniture := StreetFurniture.new()
##   add_child(furniture)
##   furniture.open("res://data/furniture", town.footing)    # MultiMesh blocks (near + far), sign atlas, lamps, footing solids
##   furniture.lit(sun_elevation)                            # lamp glow, sign retroreflection, night pools
##   furniture.step(dt, camera.position)                     # nearest SpotLights & ground contact shadows
##
## Drawn cheaply: one near mesh and one low-poly far mesh per kind, batched in block MultiMeshes via roadside/spread.gd,
## and all signs in one atlas texture via roadside/plate.gdshader. Every upright solid matches its drawn pose in footing.
## Set `breakaway = true` before open() to let cars knock over lamps, sign posts and bins via roadside/furniture.gd and Blow.

const Kit := preload("../roadside/kit.gd")
const Spread := preload("../roadside/spread.gd")
const Lamps := preload("../roadside/lamps.gd")
const Breakable := preload("../roadside/furniture.gd")
const Grounds := preload("../roadside/grounds.gd")
const Courts := preload("../roadside/courts.gd")
const Bench := preload("../props/bench.gd")
const Shapes := preload("../props/shapes.gd")
const Foot := preload("../lighting/foot.gd")
const Pictures := preload("../pictures.gd")
const Blow := preload("../blow.gd")

const WARE_SHADER := preload("../roadside/ware.gdshader")
const PLATE_SHADER := preload("../roadside/plate.gdshader")
const SIGNAL_SHADER := preload("../roadside/signal.gdshader")
const MESH_FENCE_SHADER := preload("../roadside/mesh_fence.gdshader")

## Kinds that throw contact shadow discs or feet.
const UPRIGHT := ["lamp", "lamp_double", "lamp_low", "lamp_alley", "lamp_scroll", "lamp_park", "signal", "post", "bollard", "cable_pole", "bin", "hydrant", "planter", "hut", "parasol"]
const STANDS := ["bench", "booth", "cabin", "gate", "shelter", "charger", "scooter_box", "lounger", "stakes"]
## Kinds that can be knocked over via roadside/furniture.gd when `breakaway = true`.
const BREAK_KIND := {"lamp": "lamp", "lamp_low": "lamp", "post": "sign", "bin": "bin"}
## Metres to which near furniture casts shadows.
const SHADE := 70.0
## Block grid side shared by near & far MultiMesh pairs for seamless handoff.
const BLOCK_SIDE := 96.0

## Set true before open() to attach lightweight layer-16 hit triggers so cars (streets/bumps.gd) can knock over lamps, posts and bins.
var breakaway := false
var plan := {}
var counts := {}
var draw_nodes := 0
var near_nodes := 0
var far_nodes := 0
var sign_nodes := 0
var hidden_count := 0
var ware := ShaderMaterial.new()
var plates := ShaderMaterial.new()
var lamps := Lamps.new()
var foot := Foot.new()
var broken_fixtures: Array[Node3D] = []

var _footing: Object = null
# [kind, idx] -> {near: [MultiMesh, slot], far: [MultiMesh, slot], pose: Transform3D, body: StaticBody3D, block_key: String, broken: bool}
var _slots := {}
# post_idx -> Array of [MultiMesh, slot] for sign plates attached to that post
var _post_signs := {}
# StaticBody3D instance_id -> [kind, idx]
var _triggers := {}


func open(folder: String, footing: Object = null) -> bool:
	var json_path := folder.path_join("furniture.json")
	if not FileAccess.file_exists(json_path):
		push_error("No furniture.json in " + folder)
		return false
	var read = JSON.parse_string(FileAccess.get_file_as_string(json_path))
	if not read is Dictionary or int(read.get("version", 0)) != 1:
		push_error("Unreadable furniture.json of version 1 in " + folder)
		return false
	plan = read
	_footing = footing
	counts.clear()
	draw_nodes = 0
	near_nodes = 0
	far_nodes = 0
	sign_nodes = 0
	hidden_count = 0
	_slots.clear()
	_post_signs.clear()
	_triggers.clear()
	broken_fixtures.clear()

	ware.shader = WARE_SHADER
	plates.shader = PLATE_SHADER
	var atlas_path := folder.path_join("signs.bin")
	if FileAccess.file_exists(atlas_path):
		var img := Pictures.load_image(atlas_path, true)
		if img != null:
			plates.set_shader_parameter("map", ImageTexture.create_from_image(img))

	var set_data: Dictionary = plan.get("set", {})
	var styles: Dictionary = plan.get("styles", {})
	var seen_cfg: Dictionary = plan.get("seen", {})
	var side_str: String = plan.get("side", "right")
	var lit_heads := []

	for kind: String in set_data:
		var rows: Array = set_data[kind]
		if rows.is_empty(): continue
		counts[kind] = rows.size()
		var poses: Array[Transform3D] = []
		for row in rows: poses.append(pose_of(row))

		var style: Dictionary = styles.get(kind, {}).duplicate(true)
		if kind == "signal" and not style.has("arm_side"):
			style["arm_side"] = 1.0 if side_str == "left" else -1.0
		var near_mesh := build_mesh(kind, style)
		var far_mesh := build_far_mesh(kind, style)
		if near_mesh == null: continue

		var range_pair = seen_cfg.get(kind, [100.0, 260.0])
		var near_dist: float = float(range_pair[0]) if range_pair is Array else float(range_pair)
		var far_dist: float = float(range_pair[1]) if range_pair is Array and range_pair.size() > 1 else near_dist
		var flat := bool(style.get("flat", false))
		var cast_to := SHADE if not flat and near_mesh.get_aabb().size.y < 15.0 else near_dist
		var track := breakaway and BREAK_KIND.has(kind)
		var near_map := []
		var far_map := []
		if track:
			near_map.resize(poses.size())
			far_map.resize(poses.size())

		var n_near := Spread.lay(self, near_mesh, poses, ware, near_dist, not flat, PackedColorArray(), kind, cast_to, 0.0, BLOCK_SIDE, near_map)
		near_nodes += n_near
		draw_nodes += n_near

		if far_mesh != null and far_dist > near_dist + 1.0:
			var n_far := Spread.lay(self, far_mesh, poses, ware, far_dist, false, PackedColorArray(), kind + " far", INF, near_dist, BLOCK_SIDE, far_map)
			far_nodes += n_far
			draw_nodes += n_far

		if track:
			for i in poses.size():
				_slots[_key(kind, i)] = {
					"kind": kind, "idx": i, "pose": poses[i],
					"near": near_map[i], "far": far_map[i] if far_map.size() == poses.size() else null,
					"broken": false, "body": null, "block_key": "",
				}

		if kind in UPRIGHT: foot.plant(Foot.upright_as(near_mesh), poses)
		elif kind in STANDS:
			for one in Foot.feet_of(near_mesh): foot.plant(one[0], poses.map(func(p): return p * one[1]))

		if kind in ["lamp", "lamp_low"]:
			var high: float = float(style.get("height", 8.0))
			for p in poses: lit_heads.append([p * Kit.lamp_at(style), high])

	_lay_shelter_glass(set_data, styles, seen_cfg)
	_lay_signs(seen_cfg)
	_lay_signal_lights(set_data, styles, side_str)
	_lay_cables()

	add_child(lamps)
	add_child(foot)
	if not lit_heads.is_empty():
		lamps.setup(lit_heads, plan.get("night", {}))
		lamps.reach([ware])

	_wire_solids(footing, set_data, styles)
	return true


## Open a `set.json` + `furniture.json` style book (e.g. built by a place's furniture pipeline),
## optionally merging extra lamp positions (`lamps_extra`), solids (`solids_path`), courts, open roofs,
## rope rails, mesh fences, sign plates and halos.
## `opts`: `{footing, signs_bin, lamps_extra, solids_path, lamps_enabled, signs_enabled, worn, reach_materials, lamp_lights}`
func open_set(plan_path: String, book: Dictionary, opts: Dictionary = {}) -> bool:
	if not FileAccess.file_exists(plan_path):
		push_error("No furniture set file at " + plan_path)
		return false
	var read = JSON.parse_string(FileAccess.get_file_as_string(plan_path))
	if not read is Dictionary or not (read.get("set") is Dictionary):
		push_error("Unreadable furniture set in " + plan_path)
		return false
	plan = read.duplicate(true)
	_footing = opts.get("footing", null)
	counts.clear()
	draw_nodes = 0
	near_nodes = 0
	far_nodes = 0
	sign_nodes = 0
	hidden_count = 0
	_slots.clear()
	_post_signs.clear()
	_triggers.clear()
	broken_fixtures.clear()

	var set_data: Dictionary = plan.set
	var styles: Dictionary = book.get("styles", {})
	var seen_cfg: Dictionary = book.get("seen", {})
	var lamps_enabled := bool(opts.get("lamps_enabled", true))
	var signs_enabled := bool(opts.get("signs_enabled", true))

	# Merge extra lamp positions (e.g. data/lamps.json) and furnish solids.
	var added_rounds := []
	var extra = opts.get("lamps_extra", {})
	if extra is Dictionary:
		for kind in extra:
			if not (extra[kind] is Array): continue
			set_data[kind] = set_data.get(kind, []) + extra[kind]
			for row in extra[kind]:
				if row is Array and row.size() >= 3:
					added_rounds.append([float(row[0]), float(row[2]), 0.09])
	var solids_path := str(opts.get("solids_path", ""))
	if _footing != null and _footing.has_method("furnish"):
		if not solids_path.is_empty() and FileAccess.file_exists(solids_path):
			var sol = JSON.parse_string(FileAccess.get_file_as_string(solids_path))
			if sol is Dictionary:
				_footing.furnish(sol.get("boxes", []), sol.get("rounds", []) + added_rounds)
		elif not added_rounds.is_empty():
			_footing.furnish([], added_rounds)

	ware.shader = WARE_SHADER
	ware.set_shader_parameter("worn", float(opts.get("worn", 1.0)))
	plates.shader = PLATE_SHADER
	var signs_bin := str(opts.get("signs_bin", plan_path.get_base_dir().path_join("signs.bin")))
	if signs_enabled and FileAccess.file_exists(signs_bin):
		var img := Pictures.load_image(signs_bin, true)
		if img != null:
			plates.set_shader_parameter("map", ImageTexture.create_from_image(img))

	var lit_heads := []
	for kind: String in set_data:
		var rows: Array = set_data[kind]
		if rows.is_empty(): continue
		counts[kind] = rows.size()
		var poses: Array[Transform3D] = []
		for row in rows: poses.append(_array_or_dict_pose(row))
		var style: Dictionary = styles.get(kind, {})
		var mesh := build_set_mesh(kind, style)
		var seen_dist := float(seen_cfg.get(kind, 250.0))
		if mesh != null:
			var cast_to := SHADE if mesh.get_aabb().size.y < 15.0 else seen_dist
			var n := Spread.lay(self, mesh, poses, ware, seen_dist, true, PackedColorArray(), kind, cast_to)
			near_nodes += n
			draw_nodes += n
			if kind in UPRIGHT: foot.plant(Foot.upright_as(mesh), poses)
			elif kind in STANDS:
				for one in Foot.feet_of(mesh): foot.plant(one[0], poses.map(func(p): return p * one[1]))
		if bool(style.get("mesh", false)):
			var wire := ShaderMaterial.new()
			wire.shader = MESH_FENCE_SHADER
			wire.set_shader_parameter("tone", Color(str(style.get("tone", "2e5c3e"))))
			draw_nodes += Spread.lay(self, Kit.pane(float(style.long), float(style.high) - 0.1, 0.08), poses, wire, seen_dist, false, PackedColorArray(), kind + " mesh")
		if lamps_enabled and str(style.get("make", "")) == "lamp":
			var high := float(style.get("height", 8.0))
			var arms := int(style.get("arms", 1))
			for p in poses:
				for arm in arms:
					lit_heads.append([p * Kit.lamp_at(style, arm), high])

	for row in plan.get("roofs", []):
		if not (row is Dictionary): continue
		var one: Array[Transform3D] = [Transform3D(Basis(Vector3.UP, float(row.turn)), Vector3(float(row.at[0]), 0.0, float(row.at[1])))]
		var rstyle: Dictionary = styles.get("open_roof", {}).merged(row, true)
		draw_nodes += Spread.lay(self, Kit.open_roof(rstyle), one, ware, 900.0, true, PackedColorArray(), "open roof")

	if signs_enabled:
		_lay_set_signs(set_data)

	var shelters: Array = set_data.get("shelter", [])
	if not shelters.is_empty():
		var glass := StandardMaterial3D.new()
		glass.albedo_color = Color(0.55, 0.65, 0.66, 0.25)
		glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		glass.roughness = 0.08
		glass.cull_mode = BaseMaterial3D.CULL_DISABLED
		var back: Array[Transform3D] = []
		for row in shelters: back.append(_array_or_dict_pose(row) * Transform3D(Basis(), Vector3(-0.1, 0.0, -0.6)))
		draw_nodes += Spread.lay(self, Kit.pane(3.0, 1.75, 0.35), back, glass, 200.0, false, PackedColorArray(), "shelter glass")

	if plan.get("courts") is Array and not plan.courts.is_empty():
		var courts := Courts.new()
		add_child(courts)
		courts.setup(plan.courts, ware, book.get("courts", {}))

	_lay_set_signal_lights(set_data.get("signal", []))
	_lay_cables()

	for run in plan.get("rails", []):
		if not (run is Dictionary): continue
		var rstyle_name := str(run.get("style", "rope"))
		var rstyle: Dictionary = styles.get(rstyle_name, {})
		var posts := MeshInstance3D.new()
		posts.name = "shore rail"
		posts.mesh = Kit.rope_rail(run, rstyle)
		posts.material_override = ware
		posts.visibility_range_end = float(seen_cfg.get(rstyle_name, 220.0))
		add_child(posts)
		draw_nodes += 1

	add_child(lamps)
	add_child(foot)
	if lamps_enabled and not lit_heads.is_empty():
		var night_cfg: Dictionary = book.get("night", {}).duplicate(true)
		night_cfg["cull_pools"] = true
		if not night_cfg.has("wet_pool"): night_cfg["wet_pool"] = 0.12
		if not night_cfg.has("wet_specular"): night_cfg["wet_specular"] = 0.3
		if opts.has("lamp_lights"): night_cfg["lights"] = int(opts.lamp_lights)
		lamps.setup(lit_heads, night_cfg)
		var reached: Array = [ware]
		if opts.get("reach_materials") is Array: reached.append_array(opts.reach_materials)
		lamps.reach(reached)
	return true


static func _array_or_dict_pose(row: Variant) -> Transform3D:
	if row is Dictionary: return pose_of(row)
	return Transform3D(Basis(Vector3.UP, float(row[3])), Vector3(float(row[0]), float(row[1]), float(row[2])))


static func build_set_mesh(kind: String, style: Dictionary) -> ArrayMesh:
	if kind == "bench":
		return Bench.build(style)
	var make_name: String = str(style.get("make", ""))
	if make_name.is_empty():
		return null
	if make_name == "stakes": return Grounds.stakes(style)
	if make_name == "post": return Kit.post(float(style.get("height", 2.75)), float(style.get("radius", 0.038)), bool(style.get("banded", false)), style)
	if make_name == "bench": return Bench.build(style)
	var kit_obj := Kit.new()
	if kit_obj.has_method(make_name):
		return kit_obj.call(make_name, style)
	push_error("Unknown street furniture maker: " + make_name)
	return null


func _lay_set_signs(set_data: Dictionary) -> void:
	var rows: Array = plan.get("signs", [])
	var cells_list: Array = plan.get("cells", [])
	if cells_list.is_empty(): return
	var poses: Array[Transform3D] = []
	var custom := PackedColorArray()
	for row in rows:
		if row is Dictionary:
			var at: Array = row.at
			var sz: Array = row.size
			poses.append(Transform3D(Basis(Vector3.UP, float(row.turn)).scaled_local(Vector3(float(sz[0]), float(sz[1]), 1.0)), Vector3(float(at[0]), float(at[1]), float(at[2]))))
			var c: Array = cells_list[int(row.cell_id)]
			custom.append(Color(float(c[0]), float(c[1]), float(c[2]), float(c[3])))
		elif row is Array and row.size() >= 7:
			poses.append(Transform3D(Basis(Vector3.UP, float(row[4])).scaled_local(Vector3(float(row[5]), float(row[6]), 1.0)), Vector3(float(row[1]), float(row[2]), float(row[3]))))
			var c: Array = cells_list[int(row[0])]
			custom.append(Color(float(c[0]), float(c[1]), float(c[2]), float(c[3])))
	var names_list: Array = plan.get("names", [])
	var charger_idx := names_list.find("charger")
	if charger_idx >= 0 and charger_idx < cells_list.size():
		var c: Array = cells_list[charger_idx]
		for row in set_data.get("charger", []):
			poses.append(_array_or_dict_pose(row) * Transform3D(Basis.from_scale(Vector3(0.34, 0.68, 1.0)), Vector3(0.0, 1.45, 0.256)))
			custom.append(Color(float(c[0]), float(c[1]), float(c[2]), float(c[3])))
	if poses.is_empty(): return
	var n := Spread.lay(self, Kit.pane(1.0, 1.0, -0.5, true), poses, plates, 260.0, false, custom, "signs")
	sign_nodes += n
	draw_nodes += n


func _lay_set_signal_lights(signals: Array) -> void:
	if signals.is_empty(): return
	var poses: Array[Transform3D] = []
	var tones := PackedColorArray()
	var lamps_local := Kit.signal_lamps()
	for row in signals:
		var p := _array_or_dict_pose(row)
		var turn := float(row.turn) if row is Dictionary else float(row[3])
		var phase_bit := 1.0 if absf(cos(turn)) > 0.7 else 0.0
		for at in lamps_local:
			for k in 3:
				poses.append(p * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), at + Vector3(0.0, 0.32 - 0.32 * k, 0.1)))
				tones.append(Color(float(k), phase_bit, 0.0, 0.0))
	var disc := CylinderMesh.new()
	disc.top_radius = 0.12
	disc.bottom_radius = 0.12
	disc.height = 0.02
	disc.radial_segments = 14
	disc.rings = 1
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, disc.get_mesh_arrays())
	var look := ShaderMaterial.new()
	look.shader = SIGNAL_SHADER
	draw_nodes += Spread.lay(self, mesh, poses, look, 400.0, false, tones, "signal lights")


static func _key(kind: String, idx: int) -> String:
	return "%s:%d" % [kind, idx]


static func pose_of(row: Dictionary) -> Transform3D:
	var at: Array = row.at
	return Transform3D(Basis(Vector3.UP, float(row.turn)), Vector3(float(at[0]), float(at[1]), float(at[2])))


static func build_mesh(kind: String, style: Dictionary) -> ArrayMesh:
	var make_name: String = style.get("make", kind)
	match make_name:
		"bench":
			var mesh := Bench.build(style)
			return mesh
		"post":
			return Kit.post(float(style.get("height", 2.75)), float(style.get("radius", 0.038)), bool(style.get("banded", false)), style)
		"hydrant":
			return Kit.hydrant(style)
		"lamp":
			return Kit.lamp(style)
		"signal_post":
			return Kit.signal_post(style)
		"shelter":
			return Kit.shelter(style)
		"bin":
			return Kit.bin(style)
		"bollard":
			return Kit.bollard(style)
		"cable_pole":
			return Kit.cable_pole(style)
		"manhole":
			return Kit.manhole(style)
		"drain":
			return Kit.drain(style)
		"charger":
			return Kit.charger(style)
	push_error("Unknown street furniture maker: " + make_name)
	return null


## Low-poly silhouette mesh for distant blocks (12-48 triangles per kind, same ware.gdshader material).
static func build_far_mesh(kind: String, style: Dictionary) -> ArrayMesh:
	if bool(style.get("flat", false)): return null
	var make_name: String = style.get("make", kind)
	var s := Shapes.new()
	var col := Kit.tone(String(style.get("tone", "8f9496")), 0.65)
	match make_name:
		"lamp":
			var h: float = float(style.get("height", 8.0))
			var arm: float = float(style.get("arm", 1.4))
			var rise: float = float(style.get("rise", 0.35))
			s.bar(Transform3D(Basis.IDENTITY, Vector3(0, h * 0.5, 0)), Vector3(0.16, h, 0.16), col, 0.0)
			s.bar(Transform3D(Basis.IDENTITY, Vector3(0, h + rise * 0.5, arm * 0.55)), Vector3(0.24, 0.16, arm + 0.3), Kit.tone("4a4d50", 0.6), 0.0)
		"signal_post":
			var h: float = float(style.get("height", 6.2))
			var arm: float = float(style.get("arm", 5.5))
			var side := float(style.get("arm_side", -1.0))
			s.bar(Transform3D(Basis.IDENTITY, Vector3(0, h * 0.5, 0)), Vector3(0.20, h, 0.20), col, 0.0)
			s.bar(Transform3D(Basis.IDENTITY, Vector3(side * arm * 0.5, h, 0)), Vector3(arm, 0.20, 0.20), col, 0.0)
		"post":
			var h: float = float(style.get("height", 2.75))
			var c := Kit.tone(String(style.get("band_a", "c41f26")), 0.55) if bool(style.get("banded", false)) else col
			s.bar(Transform3D(Basis.IDENTITY, Vector3(0, h * 0.5, 0)), Vector3(0.08, h, 0.08), c, 0.0)
		"shelter":
			var l: float = float(style.get("long", 3.6))
			var d: float = float(style.get("deep", 1.5))
			var h: float = float(style.get("high", 2.55))
			s.bar(Transform3D(Basis.IDENTITY, Vector3(0, h, 0)), Vector3(l, 0.18, d), Kit.tone(String(style.get("trim", "14785a")), 0.55), 0.0)
			for sx in [-1.0, 1.0]:
				s.bar(Transform3D(Basis.IDENTITY, Vector3(sx * (l * 0.44), h * 0.5, -d * 0.38)), Vector3(0.14, h, 0.14), Kit.tone("5c6164", 0.55), 0.0)
		"bench":
			var bay: float = float(style.get("bay", 1.4))
			s.bar(Transform3D(Basis.IDENTITY, Vector3(0, 0.42, 0)), Vector3(bay, 0.48, 0.55), Kit.tone(String(style.get("slat_color", "6b4b32")), 0.75), 0.0)
		"bin":
			var h: float = float(style.get("high", 0.98))
			var tones: Array = style.get("tones", ["2f7d3b"])
			s.bar(Transform3D(Basis.IDENTITY, Vector3(0, h * 0.5, 0)), Vector3(0.45 * tones.size(), h, 0.40), Kit.tone(String(tones[0]), 0.6), 0.0)
		"hydrant":
			var h: float = float(style.get("high", 0.80))
			var r: float = float(style.get("radius", 0.12))
			s.bar(Transform3D(Basis.IDENTITY, Vector3(0, h * 0.5, 0)), Vector3(r * 2.2, h, r * 2.2), col, 0.0)
		"bollard":
			var h: float = float(style.get("high", 0.75))
			var r: float = float(style.get("radius", 0.08))
			s.bar(Transform3D(Basis.IDENTITY, Vector3(0, h * 0.5, 0)), Vector3(r * 2.0, h, r * 2.0), col, 0.0)
		"cable_pole":
			var h: float = float(style.get("high", 8.5))
			s.bar(Transform3D(Basis.IDENTITY, Vector3(0, h * 0.5, 0)), Vector3(0.28, h, 0.28), col, 0.0)
			s.bar(Transform3D(Basis.IDENTITY, Vector3(0, h - 0.3, 0)), Vector3(1.3, 0.12, 0.12), Kit.tone("6b6e6f", 0.6), 0.0)
		_:
			return null
	var mesh := ArrayMesh.new()
	s.add_to(mesh)
	return mesh


func _lay_shelter_glass(set_data: Dictionary, styles: Dictionary, seen_cfg: Dictionary) -> void:
	var shelters: Array = set_data.get("shelter", [])
	if shelters.is_empty(): return
	var style: Dictionary = styles.get("shelter", {})
	var long: float = float(style.get("long", 3.6))
	var deep: float = float(style.get("deep", 1.5))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.55, 0.65, 0.66, 0.25)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.08
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var poses: Array[Transform3D] = []
	for row in shelters:
		poses.append(pose_of(row) * Transform3D(Basis.IDENTITY, Vector3(-0.08, 0.0, -deep * 0.4)))
	var seen_val = seen_cfg.get("shelter", [120.0, 380.0])
	var near_dist: float = float(seen_val[0]) if seen_val is Array else float(seen_val)
	var n := Spread.lay(self, Kit.pane(long * 0.82, 1.75, 0.35), poses, glass, near_dist, false, PackedColorArray(), "shelter glass", INF, 0.0, BLOCK_SIDE)
	draw_nodes += n


func _lay_signs(seen_cfg: Dictionary) -> void:
	var rows: Array = plan.get("signs", [])
	var cells_list: Array = plan.get("cells", [])
	if rows.is_empty() or cells_list.is_empty(): return
	var poses: Array[Transform3D] = []
	var custom := PackedColorArray()
	for row in rows:
		var at: Array = row.at
		var sz: Array = row.size
		var t := Transform3D(Basis(Vector3.UP, float(row.turn)).scaled_local(Vector3(float(sz[0]), float(sz[1]), 1.0)), Vector3(float(at[0]), float(at[1]), float(at[2])))
		poses.append(t)
		var c: Array = cells_list[int(row.cell_id)]
		custom.append(Color(float(c[0]), float(c[1]), float(c[2]), float(c[3])))
	var slot_map := []
	if breakaway: slot_map.resize(poses.size())
	var seen_dist: float = float(seen_cfg.get("signs", 220.0))
	var n := Spread.lay(self, Kit.pane(1.0, 1.0, -0.5, true), poses, plates, seen_dist, false, custom, "signs", INF, 0.0, BLOCK_SIDE, slot_map)
	sign_nodes += n
	draw_nodes += n
	if breakaway:
		for i in rows.size():
			var post_idx: int = int(rows[i].get("post", -1))
			if post_idx >= 0:
				if not _post_signs.has(post_idx): _post_signs[post_idx] = []
				_post_signs[post_idx].append(slot_map[i])


func _lay_signal_lights(set_data: Dictionary, styles: Dictionary, side_str: String) -> void:
	var signals: Array = set_data.get("signal", [])
	if signals.is_empty(): return
	var style: Dictionary = styles.get("signal", {}).duplicate(true)
	if not style.has("arm_side"): style["arm_side"] = 1.0 if side_str == "left" else -1.0
	var poses: Array[Transform3D] = []
	var tones := PackedColorArray()
	var lamps_local := Kit.signal_lamps(style)
	for row in signals:
		var p := pose_of(row)
		var phase_bit := 1.0 if absf(cos(float(row.turn))) > 0.7 else 0.0
		for at in lamps_local:
			for k in 3:
				poses.append(p * Transform3D(Basis(Vector3.RIGHT, PI / 2.0), at + Vector3(0.0, 0.32 - 0.32 * k, 0.1)))
				tones.append(Color(float(k), phase_bit, 0.0, 0.0))
	var disc := CylinderMesh.new()
	disc.top_radius = 0.12
	disc.bottom_radius = 0.12
	disc.height = 0.02
	disc.radial_segments = 12
	disc.rings = 1
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, disc.get_mesh_arrays())
	var look := ShaderMaterial.new()
	look.shader = SIGNAL_SHADER
	var n := Spread.lay(self, mesh, poses, look, 320.0, false, tones, "signal lights", INF, 0.0, BLOCK_SIDE)
	draw_nodes += n


func _lay_cables() -> void:
	var spans_raw: Array = plan.get("cables", [])
	if spans_raw.is_empty(): return
	var pole_h: float = float(plan.get("styles", {}).get("cable_pole", {}).get("high", 8.5)) - 0.15
	var spans := []
	for s in spans_raw:
		var a := Vector3(float(s[0]), pole_h, float(s[1]))
		var b := Vector3(float(s[2]), pole_h, float(s[3]))
		var side_v := (b - a).cross(Vector3.UP).normalized()
		for off in [-0.5, 0.0, 0.5]:
			spans.append([a + side_v * off, b + side_v * off])
	var node := MeshInstance3D.new()
	node.name = "cables"
	node.mesh = Kit.cables(spans)
	node.material_override = ware
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	draw_nodes += 1


func _wire_solids(footing: Object, set_data: Dictionary, styles: Dictionary) -> void:
	if not breakaway:
		if footing != null:
			var solids: Dictionary = plan.get("solids", {})
			footing.furnish(solids.get("boxes", []), solids.get("rounds", []))
		return

	# Breakaway mode: non-breakable solids go into static footing.furnish(); breakable items get keyed footing.blocks + StaticBody3D triggers.
	var static_boxes := []
	var static_rounds := []
	for kind: String in set_data:
		var style: Dictionary = styles.get(kind, {})
		if bool(style.get("flat", false)): continue
		var rows: Array = set_data[kind]
		var tall: float = float(style.get("height", style.get("high", 2.4)))
		var is_break := BREAK_KIND.has(kind)
		for i in rows.size():
			var r: Dictionary = rows[i]
			var at: Array = r.at
			var turn: float = float(r.turn)
			var size_xz: Vector2
			if style.has("box"):
				size_xz = Vector2(float(style.box[0]) * 2.0, float(style.box[1]) * 2.0)
			else:
				var rad: float = float(style.get("radius", 0.08))
				size_xz = Vector2(rad * 2.0, rad * 2.0)
			if not is_break:
				if style.has("box"):
					static_boxes.append([float(at[0]), float(at[2]), size_xz.x * 0.5, size_xz.y * 0.5, turn, tall])
				else:
					static_rounds.append([float(at[0]), float(at[2]), size_xz.x * 0.5, tall])
				continue
			var k := _key(kind, i)
			var entry: Dictionary = _slots[k]
			var block_key := "sf_" + k
			entry["block_key"] = block_key
			if footing != null:
				footing.blocks[block_key] = {
					"at": Vector3(float(at[0]), float(at[1]), float(at[2])),
					"size": Vector3(size_xz.x, tall, size_xz.y),
					"rotation": turn,
				}
			var body := StaticBody3D.new()
			body.collision_layer = 16
			body.collision_mask = 0
			body.transform = entry.pose
			var shape := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(maxf(size_xz.x, 0.14), maxf(tall, 1.0), maxf(size_xz.y, 0.14))
			shape.shape = box
			shape.position = Vector3(0.0, box.size.y * 0.5, 0.0)
			body.add_child(shape)
			Blow.feel(body, self)
			add_child(body)
			entry["body"] = body
			_triggers[body.get_instance_id()] = k
	if footing != null and (not static_boxes.is_empty() or not static_rounds.is_empty()):
		footing.furnish(static_boxes, static_rounds)


## Blow.land() / streets/bumps.gd entry point for breakaway furniture. Reuses roadside/furniture.gd without new physics.
func struck(blow: Dictionary) -> Dictionary:
	var hit_body = blow.get("on")
	if hit_body == null or not _triggers.has(hit_body.get_instance_id()):
		return {}
	var k: String = _triggers[hit_body.get_instance_id()]
	var entry: Dictionary = _slots[k]
	if entry.broken:
		return {}
	var break_kind: String = BREAK_KIND[entry.kind]
	var spec: Array = Breakable.SPEC[break_kind]
	var mass: float = float(spec[0])
	var threshold: float = float(spec[1])
	var transfer := 0.5 * float(blow.get("push", 0.0)) ** 2 / mass
	if transfer < threshold and float(blow.get("energy", 0.0)) < threshold:
		return {}

	entry.broken = true
	var hidden := Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), Vector3(0.0, -9999.0, 0.0))
	if entry.near is Array:
		(entry.near[0] as MultiMesh).set_instance_transform(int(entry.near[1]), hidden)
		hidden_count += 1
	if entry.far is Array:
		(entry.far[0] as MultiMesh).set_instance_transform(int(entry.far[1]), hidden)
	if entry.kind == "post" and _post_signs.has(entry.idx):
		for pair in _post_signs[entry.idx]:
			(pair[0] as MultiMesh).set_instance_transform(int(pair[1]), hidden)
			hidden_count += 1
	if _footing != null and entry.block_key != "":
		_footing.blocks.erase(entry.block_key)
	if is_instance_valid(entry.body):
		entry.body.queue_free()
		_triggers.erase(hit_body.get_instance_id())

	var fixture := Breakable.new(break_kind)
	fixture.transform = entry.pose
	add_child(fixture)
	broken_fixtures.append(fixture)
	var fwd := blow.duplicate()
	fwd["on"] = fixture.body
	fixture.struck(fwd)
	return {"broke": true, "mass": mass}


## Updates lamp emission, sign retroreflection, wetness, halo dampness and night ground pools from sun elevation.
func lit(sun: float, wet_amount := 0.0, rain_amount := 0.0) -> void:
	night(smoothstep(0.03, -0.06, sun), wet_amount, rain_amount)


## Directly sets night blend (0.0 by day, 1.0 at night), surface wetness (0..1) and rain (0..1).
func night(share: float, wet_amount := 0.0, rain_amount := 0.0) -> void:
	ware.set_shader_parameter("lit", 6.0 * share)
	ware.set_shader_parameter("wet", wet_amount)
	plates.set_shader_parameter("glow", 0.04 * share)
	lamps.wet = wet_amount
	lamps.damp = 1.0 + 1.4 * rain_amount
	lamps.night = share


func step(_dt: float, eye: Vector3) -> void:
	lamps.update(eye)
	foot.follow(eye)


func fill(eye: Vector3) -> void:
	lamps.update(eye)
	foot.follow(eye)
