extends "people.gd"
## Stand-in humanoid cast library for blockouts and tests when no character pack is installed.
## Subclasses `people.gd` so `figure(look)`, `spawn(look)` and `person(look)` work identically to a
## real library and drive `Controller`, `Feet`, `Wrists`, `Gestures`, `Face` and `Cinema.talk`.
##
##   var book := StandIn.new({"keeper": {"height": 1.66, "top": "#b87a38", "legs": "#2c3c4f"}})
##   var body := book.figure({"like": "keeper"})
##   person.setup(body, body.player.get_animation_library(""), ground)
##
## Replace `StandIn.new(...)` with `People.new("res://people", "game")` once real characters exist.

const Face := preload("face.gd")
const BASE_HEIGHT := 1.70
const HIPS := 0.87
const FPS := 24
const PALETTE := {
	"body": Color("d8b292"),
	"hair": Color("2a221d"),
	"top": Color("4a6274"),
	"legs": Color("2d333b"),
	"shoes": Color("1f1d1b"),
}

var _specs := {}
var _bodies := {}
var _clips: Part


func _init(specs := {}) -> void:
	super("res://no-library-installed")
	_clips = _build_clips()
	if specs.is_empty():
		specs = {"default": {}}
	for id in specs:
		var spec: Dictionary = specs[id] if specs[id] is Dictionary else {}
		var key := str(id)
		_specs[key] = spec.duplicate(true)
		looks[key] = {"body": key}


func offers(id: String) -> bool:
	return looks.has(id)


func part(id: String) -> Resource:
	if id.begins_with("clips."):
		return _clips
	if id.begins_with("body."):
		var key := id.substr(5)
		if not _specs.has(key):
			return null
		if not _bodies.has(key):
			var spec: Dictionary = _specs[key]
			var factor := clampf(float(spec.get("height", BASE_HEIGHT)) / BASE_HEIGHT, 0.5, 1.6)
			_bodies[key] = _build_body(key, factor)
		return _bodies[key]
	return null


func person(look: Dictionary) -> Actor:
	var key := str(look.get("like", look.get("body", "")))
	var out := super(look)
	if out == null:
		return null
	var spec: Dictionary = _specs.get(key, {})
	for zone: String in PALETTE:
		var node := out.rig.get_node_or_null(zone.capitalize()) as MeshInstance3D
		if node == null:
			continue
		var mat := StandardMaterial3D.new()
		var raw = spec.get(zone, PALETTE[zone])
		mat.albedo_color = raw if raw is Color else Color(str(raw))
		mat.roughness = 0.86
		node.material_override = mat
	var factor := clampf(float(spec.get("height", BASE_HEIGHT)) / BASE_HEIGHT, 0.5, 1.6)
	var face := Face.new()
	face.setup(out.rig, [[0.035 * factor, 1.62 * factor, 0.09 * factor], [-0.035 * factor, 1.62 * factor, 0.09 * factor]],
		Vector3.ZERO, [], hash(key))
	out.add_child(face)
	return out


static func _point(p: Vector3, factor: float) -> Array:
	return [p.x * factor, p.y * factor, p.z * factor]


static func _add_bone(about: Dictionary, id: String, parent: String, at: Vector3, factor: float) -> void:
	about.parents.append(about.bones.find(parent))
	about.bones.append(id)
	about.at.append(_point(at, factor))


static func _add_box(tool: SurfaceTool, about: Dictionary, bone: String, at: Vector3, extent: Vector3, factor: float) -> void:
	var box := BoxMesh.new()
	box.size = extent
	var a := box.get_mesh_arrays()
	var idx: int = about.bones.find(bone)
	tool.set_bones([idx, 0, 0, 0])
	tool.set_weights([1.0, 0.0, 0.0, 0.0])
	for i in a[Mesh.ARRAY_INDEX]:
		tool.set_normal(a[Mesh.ARRAY_NORMAL][i])
		tool.add_vertex((at + a[Mesh.ARRAY_VERTEX][i]) * factor)


static func _build_body(key: String, factor: float) -> Part:
	var body := Part.new()
	var about := {
		"name": key,
		"height": BASE_HEIGHT * factor,
		"bones": [],
		"parents": [],
		"at": [],
		"measures": {"seat": 0.1 * factor, "sits": []},
		"textures": {},
		"clips": {},
	}
	body.about = about
	var tools := {}
	for zone: String in PALETTE:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		tools[zone] = st

	_add_bone(about, "Hips", "", Vector3(0, HIPS, 0), factor)
	_add_bone(about, "Spine", "Hips", Vector3(0, 1.0, 0), factor)
	_add_bone(about, "Chest", "Spine", Vector3(0, 1.16, 0), factor)
	_add_bone(about, "UpperChest", "Chest", Vector3(0, 1.32, 0), factor)
	_add_bone(about, "Neck", "UpperChest", Vector3(0, 1.43, 0), factor)
	_add_bone(about, "NeckTwist", "Neck", Vector3(0, 1.46, 0), factor)
	_add_bone(about, "Head", "Neck", Vector3(0, 1.51, 0), factor)

	_add_box(tools.top, about, "Hips", Vector3(0, 1.12, 0), Vector3(0.35, 0.56, 0.21), factor)
	_add_box(tools.body, about, "Neck", Vector3(0, 1.45, 0), Vector3(0.10, 0.10, 0.10), factor)
	_add_box(tools.body, about, "Head", Vector3(0, 1.59, 0), Vector3(0.17, 0.22, 0.18), factor)
	_add_box(tools.body, about, "Head", Vector3(0, 1.58, 0.10), Vector3(0.04, 0.05, 0.04), factor)
	_add_box(tools.hair, about, "Head", Vector3(0, 1.67, -0.015), Vector3(0.185, 0.10, 0.195), factor)
	_add_box(tools.hair, about, "Head", Vector3(0, 1.59, -0.085), Vector3(0.18, 0.16, 0.05), factor)

	for pair in [["Left", "L", 1.0], ["Right", "R", -1.0]]:
		var s: String = pair[0]
		var short_s: String = pair[1]
		var d: float = pair[2]
		var x := 0.10 * d
		_add_bone(about, s + "Eye", "Head", Vector3(0.035 * d, 1.62, 0.09), factor)
		_add_bone(about, short_s + "Eye", "Head", Vector3(0.035 * d, 1.62, 0.09), factor)
		_add_bone(about, short_s + "EyeBlinkTop", "Head", Vector3(0.035 * d, 1.635, 0.095), factor)
		_add_bone(about, s + "Shoulder", "UpperChest", Vector3(x, 1.35, 0), factor)
		_add_bone(about, s + "UpperArm", s + "Shoulder", Vector3(0.20 * d, 1.35, 0), factor)
		_add_bone(about, s + "LowerArm", s + "UpperArm", Vector3(0.27 * d, 1.06, -0.035), factor)
		_add_bone(about, s + "Hand", s + "LowerArm", Vector3(0.29 * d, 0.81, 0.05), factor)
		for i in Actor.FINGERS.size():
			var parent := s + "Hand"
			for j in Actor.PARTS.size():
				var fid: String = s + Actor.FINGERS[i] + Actor.PARTS[j]
				_add_bone(about, fid, parent, Vector3(0.29 * d, 0.73 - 0.032 * j, 0.07 - 0.02 * i), factor)
				parent = fid
		_add_bone(about, s + "UpperLeg", "Hips", Vector3(x, HIPS, 0), factor)
		_add_bone(about, s + "LowerLeg", s + "UpperLeg", Vector3(x, 0.47, 0.04), factor)
		_add_bone(about, s + "Foot", s + "LowerLeg", Vector3(x, 0.07, 0), factor)
		_add_bone(about, s + "Toes", s + "Foot", Vector3(x + 0.011 * d, 0.025, 0.15), factor)
		for limb in ["UpperArm", "LowerArm", "UpperLeg", "LowerLeg"]:
			var lid: String = s + limb
			var a: Array = about.at[about.bones.find(lid)]
			var p := Vector3(a[0], a[1], a[2]) / factor
			var ends := ["1", "2"] if limb == "LowerArm" else ["0", "1"]
			for end in ([""] if limb == "LowerLeg" else ends):
				_add_bone(about, lid + "Twist" + end, lid, p, factor)
		about.measures[s] = {
			"heel": _point(Vector3(x, 0, -0.055), factor),
			"ball": _point(Vector3(x, 0, 0.15), factor),
			"toe": _point(Vector3(x + d * 0.017, 0, 0.18), factor),
			"palm": [-d, 0, 0],
			"depth": 0.012 * factor,
		}
		_add_box(tools.top, about, s + "UpperArm", Vector3(0.23 * d, 1.21, 0), Vector3(0.11, 0.33, 0.11), factor)
		_add_box(tools.top, about, s + "LowerArm", Vector3(0.27 * d, 0.94, 0), Vector3(0.085, 0.26, 0.09), factor)
		_add_box(tools.body, about, s + "Hand", Vector3(0.29 * d, 0.74, 0.05), Vector3(0.055, 0.15, 0.085), factor)
		_add_box(tools.legs, about, s + "UpperLeg", Vector3(x, 0.67, 0.02), Vector3(0.14, 0.42, 0.15), factor)
		_add_box(tools.legs, about, s + "LowerLeg", Vector3(x, 0.27, 0.02), Vector3(0.11, 0.40, 0.11), factor)
		_add_box(tools.shoes, about, s + "Foot", Vector3(x, 0.045, 0.06), Vector3(0.11, 0.09, 0.24), factor)

	for zone: String in PALETTE:
		body.surfaces[zone] = {"arrays": tools[zone].commit_to_arrays(), "shapes": {}, "lods": {}}
	return body


static func _track(clip: Animation, path: String, keys: Array, length := 1.0) -> void:
	var track := clip.add_track(Animation.TYPE_POSITION_3D if keys[0] is Vector3 else Animation.TYPE_ROTATION_3D)
	clip.track_set_path(track, NodePath(path))
	for i in keys.size():
		clip.track_insert_key(track, length * float(i) / (keys.size() - 1), keys[i])


static func _build_clips() -> Part:
	var p := Part.new()
	p.about = {"clips": {}}
	p.clips = AnimationLibrary.new()
	for action: String in ["Idle", "Walk", "Run", "Sit", "SitDown", "Rise", "Turn"]:
		var clip := Animation.new()
		var run: bool = action == "Run"
		var walk: bool = action == "Walk" or run
		var length := 0.65 if run else 1.0
		clip.length = length
		var info := {"loop": action in ["Idle", "Walk", "Run", "Sit"]}
		if info.loop:
			clip.loop_mode = Animation.LOOP_LINEAR
		if action == "Idle":
			info.merge({"group": "idle", "stand": true})
		if action == "Sit":
			info.group = "sit idle"
		if action == "Turn":
			info.turns = PI / 2
			_track(clip, ".", [Vector3.ZERO, Vector3.BACK * 0.45 / HIPS])
			_track(clip, ".", [Quaternion.IDENTITY, Quaternion(Vector3.UP, PI / 2)])
		if walk:
			var spd := 3.0 if run else 1.35
			info.merge({"speed": spd, "stride": spd * length, "fps": FPS, "down": PackedByteArray()})
			clip.set_meta("speed", spd)
		var hips := []
		var count := FPS + 1 if walk else 2
		for i in count:
			var t := float(i) / float(count - 1)
			var sit: float = {"Sit": 1.0, "SitDown": t, "Rise": 1.0 - t}.get(action, 0.0)
			var low := (0.075 if run else 0.055) * pow(cos(TAU * t), 2) if walk else 0.0
			hips.append(Vector3(0, HIPS - low - 0.32 * sit, -0.315 * sit) / HIPS)
			if walk:
				var left := int(t < 0.5)
				info.down.append_array(PackedByteArray([left, left, 1 - left, 1 - left]))
		_track(clip, "Skeleton3D:Hips", hips, length)
		_track(clip, "Skeleton3D:Hips", [Quaternion.IDENTITY, Quaternion.IDENTITY], length)
		for s in Actor.SIDES:
			var thigh := []
			var shin := []
			var foot := []
			var arm := []
			for i in hips.size():
				var phase := TAU * i / float(FPS) + (0.0 if s == "Left" else PI)
				var bend: float = maxf(-sin(phase), 0.0) * (1.15 if run else 0.85) if walk else -hips[i].z * HIPS / 0.315 * PI / 2
				var swing := (-0.52 if run else -0.38) * cos(phase) - bend / 2 if walk else -bend
				thigh.append(Quaternion(Vector3.RIGHT, swing))
				shin.append(Quaternion(Vector3.RIGHT, bend))
				foot.append(Quaternion(Vector3.RIGHT, -swing - bend))
				arm.append(Quaternion(Vector3.RIGHT, (0.45 if run else 0.24) * cos(phase) if walk else 0.0))
			_track(clip, "Skeleton3D:" + s + "UpperLeg", thigh, length)
			_track(clip, "Skeleton3D:" + s + "LowerLeg", shin, length)
			_track(clip, "Skeleton3D:" + s + "Foot", foot, length)
			_track(clip, "Skeleton3D:" + s + "UpperArm", arm, length)
		p.about.clips[action] = info
		p.clips.add_animation(action, clip)
	return p
