extends "stretch.gd"
## A resident surveyed section with a real street network and a single surface for
## vehicles and pedestrians. All positions except away() are in the local town.
const ProfilePictures := preload("../pictures.gd")
const Section := preload("../landscape/profile_land.gd")
const Survey := preload("../landscape/profile.gd")
const ProfileFooting := preload("profile_footing.gd")
const Panels := preload("../landscape/profile_surface.gd")
const BLOCK := 48.0
const STRIDE := 7
const ROWS := 32

var scene := Section.new()
var profile: Survey
var good := false
var rail_sheet := {"version":1, "rails":[]}
var _roadside: Script
var _verge := {}
var _post_spacing := 1.905
var _side_view: Node3D
var _entry := {}
var _photo_queue: Later
var _photo_path := ""
var _side := 1
var _speed := 17.0
var _lanes := []
var _loader: Network.Loader
var _near := {}
var _cursor := 0
var _first := 0
var _last := 0
var _links := PackedFloat32Array()
var _forward := PackedVector3Array()
var _back := PackedVector3Array()
var _width := INF
var _desired := [Vector3.INF, Vector3.INF]
var _distance := 0.0
var _phase := 0


func begin(row: Dictionary, source: Survey, ends_data: PackedFloat32Array, how: Dictionary) -> bool:
	if source.id != row.id or source.base_x != row.base_x or source.base_z != row.base_z: return false
	if absf(row.from_m - source.s[0]) > .0001 or absf(row.to_m - source.s[-1]) > .0001: return false
	if not scene.begin(source, how): return false
	id = source.id
	name = id
	profile = source
	_entry = row
	_roadside = how.get("roadside")
	_verge = how.get("verge",{})
	_post_spacing = maxf(.5,how.get("rail_spacing",1.905))
	at = Vector2i(row.at[0],row.at[1])
	_first = -int(row.before[1])
	_last = profile.s.size() + int(row.after[1]) - 1
	_cursor = _first
	_links = ends_data
	_side = -1 if how.get("side","right") == "left" else 1
	_speed = clampf(how.get("speed",17.0), 1.0, 100.0)
	town = Town.new()
	town.plan = {"sections": [], "map": {"credit": how.get("credit","")}}
	town.footing = ProfileFooting.new()
	net = Network.new()
	add_child(town)
	return true


## Advance one unit of the queued work. A complete section can still fail validation.
func advance(budget_usec: int) -> bool:
	if _phase == 0:
		if not scene.advance(budget_usec): return false
		if not scene.ready: return true
		_phase = 1
		return false
	if _phase == 1:
		for i in range(_cursor, mini(_last + 1, _cursor + ROWS)):
			_row(i)
		_cursor += ROWS
		if _cursor <= _last: return false
		_links = PackedFloat32Array()
		_loader = Network.Loader.begin_data(net, {"side": "right" if _side > 0 else "left", "lanes":_lanes})
		# The loader adopts this Array by reference. Leave its contents to the network.
		_lanes = []
		_phase = 2
		return false
	if _phase == 2:
		if not _loader.step(budget_usec): return false
		if not _loader.ok: return true
		_loader = null
		town.set_network(net)
		_phase = 3
		return false
	if _phase == 3:
		_barriers()
		_phase = 4
		return false
	if _phase == 4:
		if _side_view and _roadside and _side_view.more(budget_usec * .001): return false
		town.footing.take(scene)
		_phase = 5
		good = true
	return true


func _barriers() -> void:
	var settings: Dictionary = _verge.get("rail", {})
	var gap := _post_spacing
	for barrier: Dictionary in _entry.get("rails",[]):
		var line: Array = barrier.line
		var start: float = line[0][0]
		var end: float = line[-1][0]
		var before: bool = barrier.get("continues_before",false)
		var after: bool = barrier.get("continues_after",false)
		if end - start < gap and not (before or after): continue
		var n := maxi(3,roundi((end-start)/gap))
		var points := PackedVector3Array()
		var j := 0
		for i in n+1:
			var s := lerpf(start,end,float(i)/n)
			while j+2 < line.size() and line[j+1][0] < s: j += 1
			var u := inverse_lerp(line[j][0],line[j+1][0],s)
			var lateral := lerpf(line[j][1],line[j+1][1],u)
			# The centreline, width and rail may come from different surveys.
			# Preserve the observed alignment except for incursions onto a live lane.
			var off := signf(lateral) * maxf(absf(lateral),scene.half_at(s,false)+.25)
			var p := scene.deck(s,off)
			var road_y := scene.deck(s).y
			# Two adjacent ground packets need not own the same shoulder triangle.
			# Use the common road datum for a post that belongs to both sections.
			if (i == 0 and before) or (i == n and after): p.y = road_y
			else: p.y = clampf(scene.height_at(p.x,p.z),road_y-.35,road_y+.25)
			points.append(p)
		# The common roadside sheet runs with the roadway on its left.
		var reversed: bool = line[0][1] < 0
		if reversed: points.reverse()
		var flat := []
		for p in points: flat.append_array([p.x,p.y,p.z])
		var piece := {"points":flat}
		if before:
			var tangent := profile.forward(0)
			piece["exit_dir" if reversed else "entry_dir"] = [-tangent.x,-tangent.z] if reversed else [tangent.x,tangent.z]
		if after:
			var tangent := profile.forward(profile.s.size()-1)
			piece["entry_dir" if reversed else "exit_dir"] = [-tangent.x,-tangent.z] if reversed else [tangent.x,tangent.z]
		rail_sheet.rails.append(piece)
	if rail_sheet.rails.is_empty(): return
	if _roadside:
		_side_view = _roadside.new()
		_side_view.name = "Roadside"
		add_child(_side_view)
		_side_view.open(_verge)
		scene.walls.append_array(_side_view.walls(rail_sheet))
		_side_view.lay(rail_sheet,scene.height_at,true)
	else:
		_plain_rails(settings.get("top",.79))


# A simple two-sided beam when no local roadside renderer has been supplied.
func _plain_rails(top: float) -> void:
	var steel := Panels.new()
	for rail: Dictionary in rail_sheet.rails:
		var flat: Array = rail.points
		var n := flat.size()/3
		for i in n-1:
			var a := Vector3(flat[3*i],flat[3*i+1],flat[3*i+2])
			var b := Vector3(flat[3*i+3],flat[3*i+4],flat[3*i+5])
			var up := Vector3.UP * top
			var side := (b-a).cross(Vector3.UP)
			var first := i == 0 and not rail.has("entry_dir")
			var last := i+2 >= n and not rail.has("exit_dir")
			var left := a + (Vector3.ZERO if first else up)
			var right := b + (Vector3.ZERO if last else up)
			steel.panel(left,right,right-Vector3.UP*.31,left-Vector3.UP*.31,side)
			if not first and not last:
				scene.walls.append([a.x,a.z,b.x,b.z,maxf(a.y,b.y)+top,minf(a.y,b.y)-.1])
			if not first:
				var foot := Vector3.UP * (scene.height_at(a.x,a.z)-a.y-.1)
				var reach := (b-a).normalized()*.07
				steel.panel(a-reach+foot,a+reach+foot,a+reach+up,a-reach+up,side)
	if steel.triangles.is_empty(): return
	var beam := MeshInstance3D.new()
	beam.name = "Roadside"
	beam.mesh = steel.mesh()
	var metal := StandardMaterial3D.new()
	metal.cull_mode = BaseMaterial3D.CULL_DISABLED
	metal.albedo_color = Color("a2a5a4")
	metal.roughness = .58
	beam.material_override = metal
	add_child(beam)


func publish(look: Dictionary) -> void:
	scene.draw(self,look)
	materials = scene.materials
	var way: Array = look.get("sea",{}).get("way",[0.,0.])
	shore = {"level":scene.sea_level, "shore":_breakers(Vector2(way[0],way[1]).normalized())}


## The road is already driveable. A lost picture leaves the original
## survey colours intact and never triggers a map retry.
func bring_colour(folder: String, queue: Later, strength: float) -> void:
	if strength <= 0.0 or not scene.sampled_ground or not _entry.has("photo"): return
	var path := folder.path_join(_entry.photo)
	var take := _colour.bind(clampf(strength,0.,1.))
	if queue:
		_photo_queue = queue
		_photo_path = path
		if not queue.ask_optional(path,take):
			_photo_queue = null
			_photo_path = ""
	elif FileAccess.file_exists(path):
		take.call(FileAccess.get_file_as_bytes(path))


func _colour(bytes: PackedByteArray, strength: float) -> bool:
	var arriving := is_instance_valid(_photo_queue) and is_inside_tree()
	_photo_queue = null
	_photo_path = ""
	if not scene or bytes.size() != _entry.photo_bytes: return true
	var sha := HashingContext.new()
	sha.start(HashingContext.HASH_SHA256)
	sha.update(bytes)
	if sha.finish().hex_encode() != _entry.photo_sha256.to_lower(): return true
	var picture := ProfilePictures.texture_from_bytes(bytes)
	if not picture: return true
	var rect: Array = _entry.photo_frame
	var ground := scene.sampled_ground
	ground.set_shader_parameter("photo_frame",Vector4(rect[0],rect[1],1./rect[2],1./rect[3]))
	ground.set_shader_parameter("photo",picture)
	if arriving:
		# A late arrival should settle into the hills over a few frames.
		ground.set_shader_parameter("photo_strength", 0.)
		create_tween().tween_property(ground,"shader_parameter/photo_strength",strength,.65)
	else:
		ground.set_shader_parameter("photo_strength",strength)
	return true


## Signed offsets locate crossings of the shoreline. CoastSound needs short lengths
## of that line. Estimate exposure from how directly the swell approaches the shore.
func _breakers(swell: Vector2) -> Array:
	var pieces := []
	var last := Vector2.INF
	var total := 0.0
	var centre := Vector2.ZERO
	var energy := 0.0
	for i in profile.shore.size():
		var point := Vector2.INF
		var exposure := 1.0
		if is_finite(profile.shore[i]):
			var right := profile.forward(i).cross(Vector3.UP)
			var p := profile.points[i] + right * profile.shore[i]
			point = Vector2(p.x,p.z)
			if swell != Vector2.ZERO:
				exposure = clampf(-signf(profile.shore[i]) * swell.dot(Vector2(right.x,right.z)),0.,1.)
		var length := point.distance_to(last) if point.is_finite() and last.is_finite() else 0.0
		# A change of side, a headland or a missing observation can skip a bay.
		if length > 0.0 and (profile.shore[i] * profile.shore[i-1] < 0.0 or length > maxf(24.,3. * (profile.s[i]-profile.s[i-1]))):
			length = 0.0
		if length > 0.0:
			centre += (last + point) * (.5 * length)
			total += length
			energy += exposure * length
		if total > 0.0 and (total >= 24.0 or length == 0.0 or i == profile.shore.size()-1):
			pieces.append([centre.x/total, centre.y/total, total, energy/total])
			centre = Vector2.ZERO
			total = 0.0
			energy = 0.0
		last = point
	return pieces


## One connected through lane in either direction. Others are painted and available to
## a manual driver. No lane changes or turns are inferred from a width alone.
func _row(i: int) -> void:
	var p: Vector3
	var direction: Vector3
	var half: float
	var lanes: int
	if i < 0 or i >= profile.s.size():
		var j := STRIDE * (int(_entry.before[0]) + i - _first if i < 0 else int(_entry.after[0]) + i - profile.s.size())
		p = Vector3(_links[j], _links[j+1], _links[j+2])
		var angle := deg_to_rad(_links[j+3])
		direction = Vector3(sin(angle),0,-cos(angle))
		half = _links[j+4]
		lanes = int(_links[j+5])
	else:
		p = profile.points[i]
		direction = profile.forward(i)
		half = scene.half_at(profile.s[i], false)
		lanes = profile.lanes[i]
		if i < profile.s.size()-1: _record(i)
	var offset := _lane(half,lanes)
	var right := direction.cross(Vector3.UP) * offset * _side
	var a := p + right
	var b := p - right
	if _forward.is_empty(): _desired[0] = b
	else: _distance += _forward[-1].distance_to(a)
	_width = minf(_width, 2.0 * offset)
	_forward.append(a)
	_back.append(b)
	if i == _last:
		_desired[1] = a
	elif _distance < 140.0 or i >= _last - 2:
		return
	# Traffic alternates a lane and a turn. Split the last bit of the existing
	# span into an uncontested straight connector. This creates no new geometry.
	var first := _lanes.size()
	if i < _last:
		_forward[-1] = _forward[-2].lerp(a,.75)
		_back[-1] = _back[-2].lerp(b,.75)
	_back.reverse()
	var rising := _lane_data(_forward, first, [first+2] if i < _last else [])
	var falling := _lane_data(_back, first, [first-1] if first else [])
	rising.enter = first == 0
	falling.enter = i == _last
	_lanes.append(rising)
	_lanes.append(falling)
	if i < _last:
		var rules := {"junction":first, "phase":-1, "cross":[], "turn":"straight"}
		_lanes.append(_lane_data(PackedVector3Array([_forward[-1],a]),first+2,[first+4]).merged(rules))
		_lanes.append(_lane_data(PackedVector3Array([b,_back[0]]),first+2,[first+1]).merged(rules))
	_forward = PackedVector3Array([a])
	_back = PackedVector3Array([b])
	_distance = 0.0
	_width = 2.0 * offset


func _lane_data(path: PackedVector3Array, road_id: int, turns: Array) -> Dictionary:
	var coords := []
	coords.resize(path.size() * 3)
	for i in path.size():
		coords[i*3] = path[i].x
		coords[i*3+1] = path[i].y
		coords[i*3+2] = path[i].z
	return {"points":coords,"kind":"primary","road":road_id,"width":_width,"clear":_width,"speed":_speed,"next":turns,"leave":turns.is_empty()}


static func _lane(half: float, count: int) -> float:
	# Where a new lane begins the travelled width tapers ahead of its lane-count
	# observation. Keep a through lane from jumping sideways at this change.
	var centre := minf(1.85, maxf(minf(1.55, half * .5), half / maxi(2, count)))
	# An odd count gives one side an extra lane. Clear that side's first
	# dash with a 2.02 m car while keeping both directions off the median.
	var gap := half / maxi(1, (count + 1) / 2)
	return minf(centre, maxf(1.30, gap - 1.15))


func onward(step: int) -> Vector3:
	return _desired[0 if step < 0 else 1]


func pose_at(distance_m: float, step := 1, lateral_m := NAN) -> Transform3D:
	var i := profile.interval(distance_m)
	var u := clampf(inverse_lerp(profile.s[i],profile.s[i+1],distance_m),0.0,1.0)
	var direct := profile.forward(i).lerp(profile.forward(i+1),u).normalized()
	var facing := direct * (-1 if step < 0 else 1)
	if not is_finite(lateral_m):
		var a := _lane(scene.half_at(profile.s[i],false), profile.lanes[i])
		var b := _lane(scene.half_at(profile.s[i+1],false), profile.lanes[i+1])
		lateral_m = _side * (-1 if step < 0 else 1) * lerpf(a,b,u)
	return Transform3D(Basis.looking_at(facing), scene.deck(distance_m,lateral_m))


func _record(i: int) -> void:
	var p := profile.points[i]
	var q := profile.points[i+1]
	var lo := Vector2(minf(p.x,q.x),minf(p.z,q.z))
	var hi := Vector2(maxf(p.x,q.x),maxf(p.z,q.z))
	var margin := Vector2.ONE * maxf(14.0, scene.half_at(profile.s[i]))
	lo = (lo - margin) / BLOCK
	hi = (hi + margin) / BLOCK
	for x in range(floori(lo.x),floori(hi.x)+1):
		for z in range(floori(lo.y),floori(hi.y)+1):
			var cell := Vector2i(x,z)
			if not _near.has(cell): _near[cell] = PackedInt32Array()
			_near[cell].append(i)


## Horizontal projection with a preference for the occupied level at a crossing.
## Outside the first and final cross sections the station continues past the end.
func station(p: Vector3) -> float:
	var key := Vector2i(floori(p.x/BLOCK),floori(p.z/BLOCK))
	var rows: PackedInt32Array = _near.get(key, PackedInt32Array())
	var along := NAN
	var best := INF
	for n in (rows.size() if not rows.is_empty() else profile.points.size() - 1):
		var i := rows[n] if not rows.is_empty() else n
		var a := profile.points[i]
		var b := profile.points[i + 1]
		var d := Vector2(p.x - a.x,p.z - a.z)
		var span := Vector2(b.x - a.x,b.z - a.z)
		var raw := d.dot(span) / maxf(.00001,span.length_squared())
		var u := clampf(raw,0.0,1.0)
		var dh := minf(8.0, absf(p.y - lerpf(a.y,b.y,u)))
		var score := (d - u*span).length_squared() + dh*dh
		if score >= best: continue
		best = score
		if (i == 0 and raw < 0.0) or (i == profile.s.size() - 2 and raw > 1.0): u = raw
		along = lerpf(profile.s[i],profile.s[i+1],u)
	return along


func lie(origin: Vector2i) -> void:
	position = Vector3(at.x - origin.x, 0, at.y - origin.y)
	for mat in materials: mat.set_shader_parameter("anka_origin", Vector2(origin))


func away(from: Vector3) -> float:
	var p := from - position
	if is_finite(scene.road_height(p.x,p.z,p.y)): return 0.0
	var s := station(p)
	if s < profile.s[0]: return profile.s[0] - s
	if s > profile.s[-1]: return s - profile.s[-1]
	return 0.0 if scene.inside(p.x,p.z) else 1.0


func complete(_eye: Vector3) -> bool:
	return good


func fill_near(_eye: Vector3, _radius := 64.0) -> void:
	pass


func fill(_eye: Vector3) -> void:
	pass


func follow(_dt: float, _eye: Vector3) -> void:
	pass


func release_memory() -> void:
	if is_instance_valid(_photo_queue): _photo_queue.cancel(_photo_path)
	_photo_queue = null
	_photo_path = ""
	if _loader: _loader.cancel()
	_loader = null
	if scene: scene.cancel()
	# A distant restart can retire this part before Traffic.carry_over reads
	# the old lanes. Release our reference without clearing a shared network.
	net = null
	super()
	scene = null
	profile = null
	_entry = {}
	rail_sheet.clear()
	_near.clear()
	_lanes.clear()
	_links = PackedFloat32Array()
