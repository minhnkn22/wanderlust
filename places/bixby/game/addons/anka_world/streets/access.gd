extends RefCounted
## Drive into and out of a surveyed site. Keep each arm connected to the
## aisle and stop where its centreline first leaves the loaded ground.
const Network := preload("network.gd")
const Footing := preload("footing.gd")

var net: Network
var parking := Transform3D.IDENTITY
var entry := Transform3D.IDENTITY
var exit_pose := Transform3D.IDENTITY


func setup(land: Footing, plan: Dictionary, options: Dictionary = {}) -> bool:
	var side := str(options.get("side", "right"))
	var speed: Variant = options.get("speed", 7.5)
	var width: Variant = options.get("width", 3.4)
	if not land or side not in ["left", "right"]: return false
	if not _number(speed) or speed <= 0 or not _number(width) or width <= 0: return false
	var bay: Variant = plan.get("bay")
	if not bay is Dictionary or not _coords(bay.get("at"), 3) or not _coords(bay.get("nose"), 2): return false
	var nose := Vector3(bay.nose[0], 0, bay.nose[1])
	var spot := _point(land, bay.at)
	if not nose.is_finite() or not is_finite(nose.length_squared()) or nose.length_squared() < 0.0001: return false
	if not spot.is_finite() or not is_finite(land.floor_at(spot.x,spot.z)): return false
	var arrival := _arm(land, plan.get("approach"), true)
	var departure := _arm(land, plan.get("depart"), false)
	if arrival.size() < 2 or departure.size() < 2 or not arrival[-1].is_equal_approx(departure[0]): return false
	# Separate street lanes with a short turn. Ordinary traffic reads its
	# turn and exit before committing. Do not send a car back into the lot.
	var aisle := arrival[-1]
	var a := aisle.lerp(arrival[-2], minf(0.5, 1.0 / aisle.distance_to(arrival[-2])))
	var b := aisle.lerp(departure[1], minf(0.5, 1.0 / aisle.distance_to(departure[1])))
	a.y = land.base(a.x,a.z)
	b.y = land.base(b.x,b.z)
	if not a.is_finite() or not b.is_finite(): return false
	arrival[-1] = a
	departure[0] = b
	var lanes := []
	for arm: PackedVector3Array in [arrival, PackedVector3Array([a,aisle,b]), departure]:
		var points := PackedFloat32Array()
		for p in arm: points.append_array(PackedFloat32Array([p.x, p.y, p.z]))
		lanes.append({"road":0, "name":str(plan.get("title", "")), "width":width,
			"clear":width, "speed":speed, "points":points, "next":[lanes.size() + 1] if lanes.size() < 2 else []})
	lanes[1].merge({"junction":0, "turn":"straight", "phase":-1, "cross":[]})
	lanes[2].leave = true
	var built := Network.new()
	built.setup({"side":side, "lanes":lanes})
	if built.at.size() != 3: return false
	net = built
	parking = Transform3D(Basis.looking_at(nose), spot)
	entry = Transform3D(Basis.looking_at(arrival[1] - arrival[0]), arrival[0])
	exit_pose = Transform3D(Basis.looking_at(departure[-1] - departure[-2]), departure[-1])
	return true


static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(value)


static func _coords(row: Variant, count: int) -> bool:
	if not row is Array or row.size() != count: return false
	for value: Variant in row:
		if not _number(value): return false
	return true


static func _point(land: Footing, row: Array) -> Vector3:
	if not land.knows(row[0], row[2]): return Vector3.INF
	return Vector3(row[0], land.base(row[0],row[2]), row[2])


static func _arm(land: Footing, arm: Variant, inbound: bool) -> PackedVector3Array:
	var path := PackedVector3Array()
	if not arm is Dictionary or not arm.get("points") is Array: return path
	var rows: Array = arm.points
	var length := rows.size()
	for i in length:
		var row: Variant = rows[length-1-i if inbound else i]
		if not _coords(row, 3): return PackedVector3Array()
		var p := _point(land, row)
		if not p.is_finite(): break
		if path.is_empty() or Vector2(path[-1].x - p.x, path[-1].z - p.z).length() > 0.01:
			path.append(p)
	if inbound: path.reverse()
	return path
