extends MeshInstance3D
# src/rain.js washers. Glass coordinates in metres, across and up the pane.
const Wipers = preload("wipers.gd")
const PIVOTS := [Vector4(-0.792, 0.014, 0.198, 0.917), Vector4(-0.061, 0.012, 0.222, 0.846)]
var parts := []
var drawn := Wipers.PARK
var water := ShaderMaterial.new()
var roof_water := ShaderMaterial.new()
var side_water := ShaderMaterial.new()
var hatch_water := ShaderMaterial.new()
var driver_water := ShaderMaterial.new()
var driver_window: MeshInstance3D
var driver_rain: MeshInstance3D


static func surface(x: float, v: float, lift: float) -> Vector3:
	var t := v / 1.07
	var u := x / (0.919 - 0.095 * t)
	return Vector3(
		x, 1.024 + 0.661 * t + lift * 0.786,
		-1.322 + 0.842 * t - 0.052 * sin(PI * t) - 0.074 * (1 - u * u) - lift * 0.618
	)


static func pose(pivot: Vector4, span: Vector3, direction: Vector2) -> Transform3D:
	var p := surface(pivot.x + direction.x * span.x, pivot.y + direction.y * span.x, span.z)
	var q := surface(pivot.x + direction.x * span.y, pivot.y + direction.y * span.y, span.z)
	var basis := Basis(Quaternion(Vector3.UP, p.direction_to(q)))
	basis.y *= p.distance_to(q) + 0.001
	return Transform3D(basis, (p + q) * 0.5)


func bind_blades(cabin: Node3D):
	# The baker flattens the instanced cylinders at park. Match by centre,
	# then undo only the baked pose, keeping the real radii and materials.
	var candidates := []
	for part in cabin.find_children("*", "MeshInstance3D", true, false):
		if part != self and part.mesh.surface_get_array_len(0) == 52:
			candidates.append(part)
	for pivot in PIVOTS:
		var mid: float = (pivot.z + pivot.w) / 2
		var spans := [
			Vector3(0, 0.039, 0.025),
			Vector3(0, mid, 0.031),
			Vector3(mid - 0.05, mid + 0.045, 0.022),
		]
		for i in 10:
			var a := lerpf(pivot.z, pivot.w, i / 10.0)
			var b := lerpf(pivot.z, pivot.w, (i + 1) / 10.0)
			spans.append(Vector3(a, b, 0.005))
			spans.append(Vector3(a, b, 0.011))
		for span in spans:
			var park := pose(pivot, span, Vector2.from_angle(Wipers.PARK))
			var found := false
			for node in candidates:
				if node.get_aabb().get_center().distance_to(park.origin) < 0.0001:
					parts.append({"node": node, "pivot": pivot, "span": span, "inverse": park.affine_inverse()})
					candidates.erase(node)
					found = true
					break
			if not found:
				parts.clear()
				push_error("Missing parked wiper part at " + str(park.origin))
				return


func add_pane(id: String, surface_mesh: Mesh, material: ShaderMaterial) -> MeshInstance3D:
	var pane := MeshInstance3D.new()
	pane.name = id
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	pane.mesh = surface_mesh
	pane.material_override = material
	add_child(pane)
	return pane


# The cockpit bake skips shader materials. Restore the mid-surfaces of
# src/trim.js in car metres. Axis vectors include the full width and height.
func fixed(id: String, center: Vector3, across: Vector3, up: Vector3, material: ShaderMaterial):
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	var arrays := quad.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	for i in points.size():
		var p := center + points[i].x * across + points[i].y * up
		if material == side_water: uv[i] = Vector2(p.z, p.y)
		elif material == roof_water: uv[i] = Vector2(p.x, p.z)
		else: uv[i] = Vector2(p.x, points[i].y * up.length())
		points[i] = p
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uv
	var geometry := ArrayMesh.new()
	geometry.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	add_pane(id, geometry, material)


const SIDE_DRIFT := -0.91
const HATCH_DRIFT := -0.60


func setup_panes(window: MeshInstance3D):
	for material in [driver_water, side_water, roof_water, hatch_water]:
		material.shader = water.shader
		material.set_shader_parameter("unswept", true)
	# The curved mesh shares an exact sort centre with the tint. Keep
	# the wet layer on top even when other transparent surfaces change.
	driver_water.render_priority = 1
	driver_water.set_shader_parameter("driver", true)
	side_water.set_shader_parameter("side", true)
	driver_water.set_shader_parameter("drift", SIDE_DRIFT)
	side_water.set_shader_parameter("drift", SIDE_DRIFT)
	hatch_water.set_shader_parameter("drift", HATCH_DRIFT)
	driver_window = window
	driver_rain = add_pane("Driver", window.mesh, driver_water)
	driver_rain.transform = window.transform
	for side in [-1, 1]:
		var up := Vector3.UP.rotated(Vector3.BACK, side * 0.132) * 0.62
		fixed("RearLeft" if side < 0 else "RearRight", Vector3(side * 0.893, 1.317, 0.934),
			Vector3.BACK * 1.04, up, side_water)
		if side > 0:
			fixed("Passenger", Vector3(0.893, 1.317, -0.271), Vector3.BACK * 1.42, up, side_water)
	fixed("Roof", Vector3(0, 1.718, 0.448), Vector3.RIGHT * 1.58, Vector3.BACK * 1.76, roof_water)
	fixed("Hatch", Vector3(0, 1.365, 1.69), Vector3.RIGHT * 1.59,
		Vector3.FORWARD.rotated(Vector3.RIGHT, 0.763) * 0.89, hatch_water)


func setup(cabin: Node3D, window: MeshInstance3D = null):
	bind_blades(cabin)
	# The shader-only pane is absent from the bake. Bend the same 40 × 14
	# grid as src/upholstery.js and interpolate glass metres directly.
	var grid := PlaneMesh.new()
	grid.subdivide_width = 39
	grid.subdivide_depth = 13
	var arrays := grid.get_mesh_arrays()
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	for i in points.size():
		var t := uv[i].y
		uv[i] = Vector2((uv[i].x * 2 - 1) * (0.919 - 0.095 * t), t * 1.07)
		points[i] = surface(uv[i].x, uv[i].y, 0)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_TEX_UV] = uv
	mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	water.shader = preload("windshield.gdshader")
	water.set_shader_parameter("left_pivot", PIVOTS[0])
	water.set_shader_parameter("right_pivot", PIVOTS[1])
	water.set_shader_parameter("arc", Vector2(Wipers.PARK, Wipers.THROW))
	material_override = water
	if window: setup_panes(window)
	visible = false


func sync(state: Wipers, rain: float, speed: float):
	if state.angle != drawn:
		drawn = state.angle
		var direction := Vector2.from_angle(drawn)
		for part in parts:
			part.node.transform = (
				Transform3D.IDENTITY if drawn == Wipers.PARK
				else pose(part.pivot, part.span, direction) * part.inverse
			)
	visible = rain > 0.0 and not parts.is_empty()
	if visible:
		water.set_shader_parameter("seconds", state.seconds)
		water.set_shader_parameter("rain", rain)
		var wind := minf(1, absf(speed) * 0.041)
		water.set_shader_parameter("drift", lerpf(-0.74, 1.36, wind))
		water.set_shader_parameter("travel_phase", state.front_travel)
		water.set_shader_parameter("sweep", Vector4(state.phase, state.rate, state.park_age, state.last_rate))
		if driver_window:
			driver_rain.visible = driver_window.visible
			driver_water.set_shader_parameter("aperture", driver_window.material_override.get_shader_parameter("aperture"))
			roof_water.set_shader_parameter("drift", wind)
			roof_water.set_shader_parameter("travel_phase", state.wind_seconds)
			driver_water.set_shader_parameter("travel_phase", state.seconds * SIDE_DRIFT)
			side_water.set_shader_parameter("travel_phase", state.seconds * SIDE_DRIFT)
			hatch_water.set_shader_parameter("travel_phase", state.seconds * HATCH_DRIFT)
			for material in [driver_water, side_water, roof_water, hatch_water]:
				material.set_shader_parameter("seconds", state.seconds)
				material.set_shader_parameter("rain", rain)
