extends "road.gd"
## A streaming surveyed road. Only its catalogue and short lane continuations travel
## with the application. Keep at most two scenes and one bounded request in flight.
const Part := preload("profile_stretch.gd")
const Profile := preload("../landscape/profile.gd")
const Verge := preload("../landscape/profile_verge.gd")
const Ocean := preload("../water/sea.gd")
const MAX_PACKET := 8 * 1024 * 1024 + 65536
const MAX_WAIT_MS := 90000

var options := {}
var stamp := ""
var ocean: Ocean
var _links := PackedFloat32Array()
var _numbers := {}
var _want := {}
var _token := 0
var _bytes := {}
var _started := 0
var _pending: Part
var _picked := ""
var _retries := {}
var _water_build := Bits.new()
var _growth_build := Bits.new()
var _foliage: Thicket
var _roots := Verge.View.new()
var _planted_at := Vector2i.ZERO
var _seen := Vector2.INF


static func _digest(data: PackedByteArray) -> String:
	var sha := HashingContext.new()
	sha.start(HashingContext.HASH_SHA256)
	sha.update(data)
	return sha.finish().hex_encode()


static func _simple(name: Variant) -> bool:
	return name is String and name.is_valid_filename() and name.get_file() == name


func _read_ends(path: String, index: Dictionary) -> bool:
	if not _simple(index.get("links")): return false
	var file := path.get_base_dir().path_join(index.links)
	if not FileAccess.file_exists(file): return false
	var data := FileAccess.get_file_as_bytes(file)
	if data.size() < 41 or data.size() > MAX_PACKET or data.size() != index.get("links_bytes"): return false
	if data.slice(0,4).get_string_from_ascii() != "AWJ1" or _digest(data) != index.get("links_sha256"): return false
	if _digest(data.slice(36)) != data.slice(4,36).hex_encode(): return false
	var size := data.decode_u32(36)
	if size % (4 * Part.STRIDE) or size > MAX_PACKET: return false
	if size == 0: return index.segments.size() == 1
	var unpacked := data.slice(40).decompress(size,FileAccess.COMPRESSION_DEFLATE)
	if unpacked.size() != size: return false
	_links = unpacked.to_float32_array()
	for n in _links:
		if not is_finite(n): return false
	return true


func _valid(row_data: Variant, previous: Dictionary) -> bool:
	if not row_data is Dictionary or not row_data.has_all(["id","at","base_x","base_z","from_m","to_m","before","after","shift","file","land","bytes","land_bytes","sha256","land_sha256"]): return false
	if not _simple(row_data.id) or not _simple(row_data.file) or not _simple(row_data.land): return false
	if row_data.has("photo"):
		if not _simple(row_data.photo) or row_data.photo in [row_data.file,row_data.land]: return false
		if not row_data.has_all(["photo_bytes","photo_sha256","photo_frame"]): return false
		var size = row_data.photo_bytes
		if not (size is float or size is int) or not is_finite(size) or size <= 0 or size > MAX_PACKET or size != int(size): return false
		var sha = row_data.photo_sha256
		if not sha is String or sha.length() != 64 or not sha.is_valid_hex_number(): return false
		var rect = row_data.photo_frame
		if not rect is Array or rect.size() != 4: return false
		for n in rect:
			if not (n is float or n is int) or not is_finite(n) or absf(n) > 1.0e6: return false
		if rect[2] < .01 or rect[3] < .01: return false
	for name in ["from_m","to_m","base_x","base_z","bytes","land_bytes"]:
		var n = row_data[name]
		if not (n is int or n is float) or not is_finite(n): return false
	if row_data.from_m >= row_data.to_m or _numbers.has(row_data.id): return false
	if not previous.is_empty() and row_data.from_m != previous.to_m: return false
	if row_data.bytes <= 40 or row_data.land_bytes <= 40 or row_data.bytes > MAX_PACKET or row_data.land_bytes > MAX_PACKET: return false
	if row_data.at != [row_data.base_x,row_data.base_z]: return false
	for n in row_data.at:
		if n != int(n) or absf(n) > 2147483647: return false
	var prior: Array = previous.get("at",row_data.at)
	if row_data.shift != [prior[0] - row_data.base_x,prior[1] - row_data.base_z]: return false
	if not row_data.get("rails",[]) is Array: return false
	for key in ["sha256","land_sha256"]:
		if not row_data[key] is String or row_data[key].length() != 64 or not row_data[key].is_valid_hex_number(): return false
	for key in ["before","after"]:
		var pair = row_data[key]
		if not pair is Array or pair.size() != 2: return false
		for n in pair:
			if not (n is int or n is float) or int(n) != n or n < 0: return false
		if (pair[0] + pair[1]) * Part.STRIDE > _links.size(): return false
	for guard in row_data.get("rails",[]):
		if not guard is Dictionary or not guard.get("line") is Array or guard.line.size() < 2: return false
		for key in ["continues_before","continues_after"]:
			if not guard.get(key,false) is bool: return false
		var station_m := -INF
		var last := 0.
		for p in guard.line:
			if not p is Array or p.size() != 2: return false
			for n in p:
				if not (n is int or n is float) or not is_finite(n): return false
			if p[0] <= station_m or p[0] < row_data.from_m or p[0] > row_data.to_m: return false
			if p[1] == 0 or p[1]*last < 0: return false
			station_m = p[0]
			last = p[1]
		if guard.get("continues_before",false) and guard.line[0][0] != row_data.from_m: return false
		if guard.get("continues_after",false) and guard.line[-1][0] != row_data.to_m: return false
	return true


func open(path: String, from: String) -> bool:
	if not list.is_empty() or not FileAccess.file_exists(path): return false
	var index = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not index is Dictionary or index.get("format") != "AWP1": return false
	if not index.get("segments") is Array or index.segments.is_empty() or not index.get("stamp") is String: return false
	_numbers.clear()
	_links = PackedFloat32Array()
	if not _read_ends(path,index): return false
	var previous := {}
	for item in index.segments:
		if not _valid(item,previous): return false
		_numbers[item.id] = _numbers.size()
		previous = item
	list = index.segments
	folder = from
	stamp = index.stamp
	max_stretches = 2
	_prepare_growth()
	return true


# One collection of meshes, shared by all resident sections. Queue species
# separately from a packet so a cancelled neighbour cannot strand setup.
func _prepare_growth() -> void:
	var growth: Dictionary = options.get("growth",{})
	var path: String = look.get("plants",{}).get("folder","")
	if growth.get("kinds",[]).is_empty() or path.is_empty(): return
	if not FileAccess.file_exists(path.path_join("planting.json")): return
	var grove := Thicket.new()
	add_child(grove)
	if not grove.open(path,growth.get("view",{})):
		grove.free()
		return
	_foliage = grove
	grove.take(_roots,&"rows",growth.kinds)
	grove.begin_bits(_growth_build)
	_growth_build.add(_bind_growth)


func _bind_growth() -> void:
	if not _foliage or _foliage.failed: return
	var far := _foliage.afar()
	if look.has("bind"):
		look.bind.call(far)
		far.set_shader_parameter("anka_air_share",1.)


## Rows for planting/Thicket in current world metres. Also available with no plant meshes.
func plants_in(square: Rect2) -> PackedFloat32Array:
	return _roots.rows(square)


## Each row owns its first station. The last row owns the end of the whole route.
func locate(distance_m: float) -> String:
	if not is_finite(distance_m) or list.is_empty() or distance_m < list[0].from_m or distance_m > list[-1].to_m: return ""
	var lo := 0
	var hi := list.size()
	while lo + 1 < hi:
		var mid := (lo + hi) >> 1
		if list[mid].from_m <= distance_m: lo = mid
		else: hi = mid
	return list[lo].id


func ready_stretch(id: String) -> bool:
	return stretches.has(id) and stretches[id].good


func failed_stretch(id: String) -> bool:
	return not _numbers.has(id) or _stage_failed.has(id)


func _drop_pending() -> void:
	_token += 1
	_water_build.drop()
	if is_instance_valid(later) and _want:
		for key in ["file","land"]:
			if not _bytes.has(key): later.cancel(folder.path_join(_want[key]))
	_bytes.clear()
	_want = {}
	if _pending != null:
		_pending.release_memory()
		_pending.free()
		_pending = null


func _paths(one: Dictionary) -> PackedStringArray:
	var out := PackedStringArray()
	for key in ["file", "land", "photo"]: if one.has(key): out.append(folder.path_join(one[key]))
	return out


func cancel_bring(id := "") -> void:
	if not _want.is_empty() and (id == "" or _want.id == id): _drop_pending()


func _failed() -> void:
	_stage_failed[_want.id] = true
	_retries[_want.id] = Time.get_ticks_msec() + 3000
	_drop_pending()


func _arrived(data: PackedByteArray, key: String, request: int) -> bool:
	if request != _token or _want.is_empty(): return true
	var prefix := "" if key == "file" else "land_"
	if data.size() != _want[prefix + "bytes"] or _digest(data) != _want[prefix + "sha256"]:
		_failed()
	else:
		_bytes[key] = data
	return true


func bring(id: String, away := 0.0, keep_at: Array = []) -> void:
	if not _numbers.has(id): return
	if _want.get("id") == id: return
	cancel_bring()
	if ready_stretch(id): return
	_stage_failed.erase(id)
	if stretches.size() >= 2:
		var occupied := _occupied_stretches(keep_at)
		var focus := here.position if here else Vector3.ZERO
		var victim := _farthest_other(focus, id, occupied)
		if victim == null:
			_stage_failed[id] = true
			_retries[id] = Time.get_ticks_msec() + 400
			return
		_leave(victim.id)
	_token += 1
	_started = Time.get_ticks_msec()
	_want = row(id)
	for key in ["file","land"]:
		if _want.is_empty(): break
		var path := folder.path_join(_want[key])
		if later != null:
			later.ask(path, _arrived.bind(key,_token), away)
		elif FileAccess.file_exists(path):
			_arrived(FileAccess.get_file_as_bytes(path), key, _token)
		else:
			_failed()


func _process(_dt: float) -> void:
	if _want.is_empty(): return
	if _pending == null and Time.get_ticks_msec() - _started >= MAX_WAIT_MS:
		_failed()
		return
	_pump(clampi(options.get("budget_usec",4000), 100, 20000))


func _pump(budget: int) -> void:
	if _pending == null:
		if not _bytes.has_all(["file","land"]): return
		_pending = Part.new()
		var profile := Profile.new()
		var how := options.duplicate()
		how.land = _bytes.land
		if not profile.decode(_bytes.file) or not _pending.begin(_want,profile,_links,how):
			_failed()
			return
		_bytes.clear()
		return
	if not _pending.good:
		if _pending.advance(budget):
			if not _pending.good: _failed()
			elif look.has("sea") and _pending.scene.has_sea(): Ocean.ahead(_water_build)
		return
	if _water_build.more(budget * .001): return
	if _growth_build.more(budget * .001): return
	var part := _pending
	_pending = null
	_want = {}
	var finishes := look.duplicate()
	if look.has("bind"): finishes.bind = _bind_surface
	part.publish(finishes)
	if here == null: origin = part.at
	part.lie(origin)
	add_child(part)
	stretches[part.id] = part
	part.bring_colour(folder, later, options.get("photo_strength", 1.0))
	_show(part)


# A local material follows its section out. Shared ones stay in look for
# the whole journey. Register those with the existing lighting callback
# only once, even after their section has been evicted and brought back.
func _bind_surface(mat: ShaderMaterial) -> void:
	var bind: Callable = look.get("bind",Callable())
	if not bind.is_valid() or mat in materials: return
	if mat in [look.get("terrain"),look.get("asphalt"),look.get("facade")] \
			or mat in look.get("finishes",{}).values() or mat in look.get("bridges",{}).values():
		materials.append(mat)
	bind.call(mat)


func start(id: String, at: Vector3, within := INF) -> bool:
	if not ready_stretch(id):
		bring(id)
		# A local start may run behind a curtain. Remote callers wait for ready_stretch.
		while not _want.is_empty() and (_pending != null or _bytes.size() == 2):
			_pump(1000000000)
	if not ready_stretch(id): return false
	here = stretches[id]
	_move_to(here.at)
	_keep_points.clear()
	_last_body = at
	for sid: String in stretches.keys():
		if absi(_numbers[id] - _numbers[sid]) > 1: _leave(sid)
	fill(at,within)
	return true


func _neighbour(at: Vector3, reach: float) -> void:
	if here == null or not _want.is_empty(): return
	var i: int = _numbers[here.id]
	var part: Part = here
	var s := part.station(at - part.position)
	var before := s - part.profile.s[0] if i > 0 else INF
	var after := part.profile.s[-1] - s if i + 1 < list.size() else INF
	var away := minf(before,after)
	if away > reach or not is_finite(away): return
	var next: String = list[i + (-1 if before < after else 1)].id
	if ready_stretch(next) or Time.get_ticks_msec() < _retries.get(next,0): return
	bring(next,maxf(0.0,away))


func fill(at: Vector3, within := INF) -> void:
	_neighbour(at,minf(fetch,within))
	if ocean: ocean.show_at(0.0,at)


func follow(dt: float, eye: Vector3) -> void:
	if here == null: return
	_clock += dt
	if ocean and ocean.visible: ocean.show_at(dt,eye)
	if _foliage:
		_seen = Vector2(eye.x,eye.z)
		_foliage.follow(eye)
	_neighbour(eye,fetch)


func light(outside: Vector3, sun: Vector3, lit: float) -> void:
	super(outside,sun,lit)
	if _foliage: _foliage.light(outside)


func occupy(points: Array) -> void:
	super(points)
	if _keep_points.is_empty(): return
	for part: Part in stretches.values():
		part.town.footing.near_y = _keep_points[0].y


func whose(at: Vector3) -> Stretch:
	var land: Part
	var deck: Part
	var distance := INF
	# A bridge and the road beneath it can belong to different local frames.
	for part: Part in stretches.values():
		var p := at - part.position
		var y := part.scene.road_height(p.x,p.z,p.y)
		if is_finite(y):
			var gap := absf(y - p.y)
			if gap < .001: return part
			if gap < distance:
				deck = part
				distance = gap
		elif deck == null and part.scene.inside(p.x,p.z) and part.away(at) == 0.0: land = part
	return deck if deck else land


func cross(body: Vector3) -> bool:
	_last_body = body
	if here == null or here.away(body) < .55: return false
	var part := whose(body)
	if part == null or part == here: return false
	_enter_stretch(part,body)
	return true


func station(local_at: Vector3) -> float:
	var part: Part = whose(local_at)
	if not part: part = here
	return part.station(local_at - part.position) if part else NAN


func pose_at(distance_m: float, step := 1, lateral_m := NAN) -> Transform3D:
	var part: Part = stretches.get(locate(distance_m))
	if part == null and here and distance_m == row(here.id).to_m: part = here
	if part == null: return Transform3D(Basis.IDENTITY, Vector3.INF)
	return part.pose_at(distance_m, step, lateral_m).translated(part.position)


func onward(step := 1) -> Vector3:
	var part: Part = here
	return part.onward(step) + part.position if part else Vector3.INF


func height_at(x: float, z: float) -> float:
	# Sound rays cross water and cliffs. Use the indexed ground directly. Projecting
	# each sample to the nearest lane would scan the whole road away from a street.
	var active: Part = here
	if not active: return NAN
	var y := active.scene.terrain_height(x - active.position.x, z - active.position.z)
	if is_finite(y): return y
	for part: Part in stretches.values():
		if part == active: continue
		y = part.scene.terrain_height(x - part.position.x, z - part.position.z)
		if is_finite(y): return y
	return active.scene.sea_level


## Sections share a station but never a span. Each local breaker contributes once.
func shore() -> Dictionary:
	var active: Part = here
	var level: float = active.scene.sea_level if active else look.get("sea", {}).get("level", 0.0)
	var pieces := []
	for part: Part in stretches.values():
		for row: Array in part.shore.get("shore", []):
			pieces.append([row[0] + part.position.x, row[1] + part.position.z, row[2], row[3]])
	return {"level":level, "shore":pieces, "incremental":true}


func clear(pose: Transform3D, half: Vector2) -> bool:
	var part := whose(pose.origin)
	return part != null and part.town.footing.body_clear(pose.translated(-part.position),half)


func _share_out() -> void:
	for part: Part in stretches.values():
		var next: Part
		for seen: Part in stretches.values():
			if absi(_numbers[part.id] - _numbers[seen.id]) == 1: next = seen
		part.town.footing.connect_to(next.scene if next else null, next.position - part.position if next else Vector3.ZERO)
	if here and look.has("sea"): _water()
	if options.has("growth"): _share_growth()


func _share_growth() -> void:
	var next := Verge.View.new()
	var ids := stretches.keys()
	ids.sort_custom(func(a,b): return _numbers[a] < _numbers[b])
	for id: String in ids:
		var part: Part = stretches[id]
		if part.scene.growth: next.parts[id] = [part.scene.growth,Vector2(part.position.x,part.position.z)]
	if _foliage:
		# The ground can span kilometres either side. Invalidate only changed
		# patches, never the whole visible planting at a distant load.
		_forget_growth(_roots,next)
		var shift := Vector2(_planted_at-origin)
		if not shift.is_zero_approx():
			_foliage.carry_over(Vector3(shift.x,0.,shift.y),Vector2(origin))
			_seen += shift
		_forget_growth(next,_roots)
		_foliage.ask(next)
	_roots = next
	_planted_at = origin


func _forget_growth(before: Verge.View, after: Verge.View) -> void:
	if not _seen.is_finite(): return
	var reach: float = _foliage.profile.far + 2. * _foliage.profile.tile
	for id: String in before.parts:
		if after.parts.has(id): continue
		var area: Array = before.parts[id]
		for cell: Vector2i in area[0].patches:
			var box := Rect2(Vector2(cell)*Verge.PATCH+Vector2(area[1]),Vector2.ONE*Verge.PATCH)
			if _seen.distance_to(_seen.clamp(box.position,box.end)) < reach:
				_foliage.forget(box)


func _water() -> void:
	var part: Part = here
	if not part.scene.has_sea():
		for other: Part in stretches.values():
			if other.scene.has_sea(): part = other
	if not part.scene.has_sea():
		if ocean: ocean.visible = false
		_picked = ""
		return
	var frame := part.scene.frame()
	frame.position += Vector2(part.position.x,part.position.z)
	var first := ocean == null
	if first:
		ocean = Ocean.new()
		add_child(ocean)
	if _picked != part.id:
		ocean.setup(part.scene.sea_level, part.scene.picture(), frame)
		var settings: Dictionary = look.sea
		if settings.has_all(["wind","way","swell","length"]):
			ocean.blow(settings.wind,Vector2(settings.way[0],settings.way[1]),settings.swell,settings.length)
		ocean.tint(settings)
		# The sea keeps a single material as the active depth texture changes.
		# Bind it once so the sky does not accumulate another listener at every join.
		if first and look.has("bind"):
			look.bind.call(ocean.water)
			ocean.water.set_shader_parameter("anka_air_share",1.0)
		_picked = part.id
	ocean.water.set_shader_parameter("anka_origin",Vector2(origin))
	ocean.water.set_shader_parameter("bed_frame",Vector4(frame.position.x,frame.position.y,1.0/frame.size.x,1.0/frame.size.y))
	ocean.visible = true


func _exit_tree() -> void:
	_growth_build.drop()
	cancel_bring()
	super()
