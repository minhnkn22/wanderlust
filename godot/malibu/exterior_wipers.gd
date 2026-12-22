extends RefCounted
const Wipers = preload("wipers.gd")
const Windshield = preload("windshield.gd")
var parts := []
var drawn := Wipers.PARK

# src/modelY.js roofAt in car metres (half width, height, longitudinal Z).
# The sweep reaches only the first two of eight centripetal Catmull-Rom
# intervals. Three.js extrapolates the preceding point at the nose.
const CANOPY := [
	Vector3(0.799, 0.952, -1.36), Vector3(0.824, 1.14, -1.1),
	Vector3(0.795, 1.464, -0.59), Vector3(0.746, 1.585, -0.19),
]


static func point(pivot: Vector4, direction: Vector2, d: float, lift: float) -> Vector3:
	var t := 8 * (0.011 + 0.243 * (pivot.y + direction.y * d))
	var i := floori(t)
	var a: Vector3 = CANOPY[i]
	var b: Vector3 = CANOPY[i + 1]
	var pre: Vector3 = CANOPY[i - 1] if i else 2 * a - b
	var post: Vector3 = CANOPY[i + 2]
	var dt := sqrt(a.distance_to(b))
	var v := a.cubic_interpolate_in_time(b, pre, post, t - i, dt,
		-sqrt(a.distance_to(pre)), dt + sqrt(b.distance_to(post)))
	var x := clampf((pivot.x + direction.x * d) * 0.957 / v.x, -0.986, 0.986)
	var y := v.y - 0.05 * smoothstep(1.06, 1.61, v.y) + 0.045 * (1 - x * x)
	return Vector3(v.x * x, y + lift * 0.81, v.z - lift * 0.64)


static func pose(pivot: Vector4, span: Vector3, direction: Vector2) -> Transform3D:
	var a := point(pivot, direction, span.x, span.z)
	var b := point(pivot, direction, span.y, span.z)
	var basis := Basis(Quaternion(Vector3.UP, a.direction_to(b)))
	basis.y *= a.distance_to(b) + 0.002
	return Transform3D(basis, (a + b) * 0.5)


func setup(scenery):
	# bake.js flattened bladePair into seven-sided cylinders in the roof rig.
	# Odd-sided bounds are slightly asymmetric. Match once, in any order.
	var candidates := []
	for key in scenery.motion:
		if scenery.world.rig[key].role == "roof":
			for node in scenery.motion[key]:
				if node.mesh.surface_get_array_len(0) == 46:
					candidates.append(node)
	for pivot in Windshield.PIVOTS:
		var mid: float = (pivot.z + pivot.w) / 2
		var spans := [Vector3(0, mid, 0.027), Vector3(mid - 0.04, mid + 0.04, 0.019)]
		for i in 10:
			spans.append(Vector3(lerpf(pivot.z, pivot.w, i / 10.0),
				lerpf(pivot.z, pivot.w, (i + 1) / 10.0), 0.009))
		for span in spans:
			var park := pose(pivot, span, Vector2.from_angle(Wipers.PARK))
			var match_index := candidates.find_custom(func(node):
				return node.get_aabb().get_center().distance_to(park.origin) < 0.001)
			if match_index < 0:
				parts.clear()
				push_warning("Exterior wiper bake changed at " + str(park.origin) + ". Leaving pair parked.")
				return
			parts.append({"node": candidates.pop_at(match_index), "pivot": pivot,
				"span": span, "inverse": park.affine_inverse()})


func sync(angle: float):
	if angle == drawn: return
	drawn = angle
	var direction := Vector2.from_angle(angle)
	for part in parts:
		part.node.transform = (
			Transform3D.IDENTITY if drawn == Wipers.PARK
			else pose(part.pivot, part.span, direction) * part.inverse
		)
