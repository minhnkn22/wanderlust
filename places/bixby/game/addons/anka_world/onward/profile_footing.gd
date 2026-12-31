extends "../streets/footing.gd"
## A surveyed town stands on the drawn triangles. A wheel or a shoe can already be
## across the join before its owner changes frames.
const Section := preload("../landscape/profile_land.gd")
var near_y := NAN # choose the occupied deck at a grade separation
var scene: Section
var other: Section
var offset := Vector3.ZERO


func take(land: Section) -> void:
	scene = land
	beyond = land
	add_walls(land.walls)
	add_boxes(land.blocks.values())


func connect_to(land: Section, by: Vector3) -> void:
	if other == land and offset == by: return
	other = land
	offset = by
	if other == null: return
	# The camera and a car's front corners can lead the origin change.
	# Keep walls near the seam in both frames. Footing deduplicates repeated rows.
	var first := scene.profile.s[-1] == land.profile.s[0]
	var join := land.profile.points[0 if first else -1]
	var reach := land.half_at(land.profile.s[0 if first else -1]) + 16.0
	var local := []
	for w: Array in land.walls:
		if minf(w[0],w[2]) > join.x + reach or maxf(w[0],w[2]) < join.x - reach: continue
		if minf(w[1],w[3]) > join.z + reach or maxf(w[1],w[3]) < join.z - reach: continue
		local.append([w[0]+by.x,w[1]+by.z,w[2]+by.x,w[3]+by.z,w[4],w[5]])
	add_walls(local)
	var buildings := []
	for box: Dictionary in land.blocks.values():
		var p: Vector3 = box.at
		var radius := reach + .5 * Vector2(box.size.x,box.size.z).length()
		if absf(join.x-p.x) <= radius and absf(join.z-p.z) <= radius:
			buildings.append({"at":p+by,"size":box.size,"rotation":box.rotation})
	add_boxes(buildings)


func knows(x: float, z: float) -> bool:
	return scene.inside(x, z) or (other != null and other.inside(x - offset.x, z - offset.z))


func _across(x: float, z: float, y: float) -> bool:
	if other == null: return false
	var local := scene.road_height(x,z,y)
	if not is_finite(local):
		return not scene.inside(x,z) or is_finite(other.road_height(x - offset.x, z - offset.z))
	if not is_finite(y) or absf(y - local) < .001: return false
	var there := other.road_height(x - offset.x, z - offset.z,y)
	return is_finite(there) and absf(y - there) < absf(y - local)


func kind(x: float, z: float) -> int:
	if places and _place(x, z): return FLUSH
	if is_finite(scene.road_height(x,z)): return FLUSH
	if other and is_finite(other.road_height(x - offset.x,z - offset.z)): return FLUSH
	if scene.inside(x,z): return NOTHING if is_finite(scene.base(x,z)) else WET
	if other and is_finite(other.base(x - offset.x,z - offset.z)): return FLUSH
	return WET


func base(x: float, z: float) -> float:
	if places:
		var place := _place(x, z)
		if place: return place.height.call(x, z)
	if _across(x,z,near_y):
		x -= offset.x
		z -= offset.z
		var next := other.base(x,z,near_y)
		return next if is_finite(next) else other.height_at(x,z)
	var y := scene.base(x,z,near_y)
	return y if is_finite(y) else scene.height_at(x,z)


func floor_height_at(p: Vector3) -> float:
	if floors or rooms or places:
		var y := height(floors,p)
		if is_finite(y): return y
		var room_at := _room(p.x, p.z, p.y) if rooms else {}
		if room_at: return _floor(room_at.room, room_at.at)
		if places and _place(p.x,p.z): return base(p.x,p.z)
	return other.floor_height_at(p - offset) if _across(p.x,p.z,p.y) else scene.floor_height_at(p)


func below(p: Vector3) -> bool:
	if _across(p.x,p.z,p.y):
		var q := p - offset
		var above := other.road_height(q.x,q.z,q.y)
		return q.y < above - UNDER and other.height_at(q.x,q.z) < above - UNDER
	var top := scene.road_height(p.x,p.z,p.y)
	return p.y < top - UNDER and scene.height_at(p.x,p.z) < top - UNDER


func room(at: Vector3, radius := 0.184) -> bool:
	var disc := Vector2(radius, radius)
	if not scene.body_clear(Transform3D(Basis.IDENTITY,at), disc): return false
	if other and not other.body_clear(Transform3D(Basis.IDENTITY,at - offset), disc): return false
	return super(at, radius)


func body_clear(pose: Transform3D, half: Vector2) -> bool:
	if not scene.body_clear(pose, half): return false
	if other and not other.body_clear(pose.translated(-offset), half): return false
	var last := near_y
	if pose.origin.y != 0.0 or not is_finite(near_y): near_y = pose.origin.y
	var ok := super(pose, half)
	near_y = last
	return ok


func release_memory() -> void:
	scene = null
	other = null
	beyond = null
	super()
