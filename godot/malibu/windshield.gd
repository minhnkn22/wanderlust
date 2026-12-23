extends Node3D
# The windscreen's wipers, and the water its driver looks through. The glass
# is the measured one in the car's sheet, metres across and up the pane.
const Wipers = preload("wipers.gd")
const Windscreen := preload("res://addons/anka_world/vehicles/windscreen.gd")
# Spindle, then where the rubber starts and ends: 26 and 20 inch blades.
const PIVOTS := [Vector4(-0.600, -0.030, 0.190, 0.850), Vector4(-0.010, -0.034, 0.170, 0.678)]
const SIDE_DRIFT := -0.91
const HATCH_DRIFT := -0.60
var glass := Windscreen.new()
var drawn := -1.0
var water := ShaderMaterial.new()
var roof_water := ShaderMaterial.new()
var side_water := ShaderMaterial.new()
var hatch_water := ShaderMaterial.new()
var driver_water := ShaderMaterial.new()
var front: MeshInstance3D
# Every sheet of water, on the pane it runs down.
var panes: Array[MeshInstance3D] = []
var blades: Array[MeshInstance3D] = []


# Lay water on a pane of the body. `chart` gives the shader's metres across
# and up the pane for a point on it. The sheet rides with the pane.
func wet(pane: MeshInstance3D, material: ShaderMaterial, chart: Callable) -> MeshInstance3D:
	var arrays := pane.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv := PackedVector2Array()
	uv.resize(points.size())
	for i in points.size(): uv[i] = chart.call(points[i])
	var plain := []
	plain.resize(Mesh.ARRAY_MAX)
	plain[Mesh.ARRAY_VERTEX] = points
	plain[Mesh.ARRAY_TEX_UV] = uv
	plain[Mesh.ARRAY_INDEX] = arrays[Mesh.ARRAY_INDEX]
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, plain)
	return sheet(pane, mesh, material)


func sheet(parent: Node3D, mesh: Mesh, material: ShaderMaterial) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	parent.add_child(node)
	panes.append(node)
	return node


func setup(body, plan: Dictionary):
	glass.setup(plan)
	for material in [water, driver_water, side_water, roof_water, hatch_water]:
		material.shader = preload("windshield.gdshader")
		# Above the tint of the same pane.
		material.render_priority = 1
		if material != water: material.set_shader_parameter("unswept", true)
	water.set_shader_parameter("left_pivot", PIVOTS[0])
	water.set_shader_parameter("right_pivot", PIVOTS[1])
	water.set_shader_parameter("arc", Vector2(Wipers.PARK, Wipers.THROW))
	front = sheet(self, glass.sheet_mesh(), water)
	for row in PIVOTS:
		var blade := glass.wiper(row)
		add_child(blade)
		blades.append(blade)
	var beside := func(p: Vector3): return Vector2(p.z, p.y)
	var driver: MeshInstance3D = body.node("door-fl", "pane-l")
	wet(driver, driver_water, beside)
	driver_water.set_shader_parameter("driver", true)
	for key in ["axis", "travel", "belt"]:
		driver_water.set_shader_parameter(key, body.finishes["pane-l"].get_shader_parameter(key))
	wet(body.node("door-fr", "pane-r"), side_water, beside)
	wet(body.node("body", "tint"), side_water, beside)
	wet(body.node("body", "roof"), roof_water, func(p: Vector3): return Vector2(p.x, p.z))
	wet(body.node("body", "rearscreen"), hatch_water, func(p: Vector3): return Vector2(p.x, -1.1 * p.z))
	for material in [driver_water, side_water]: material.set_shader_parameter("drift", SIDE_DRIFT)
	hatch_water.set_shader_parameter("drift", HATCH_DRIFT)
	sweep(Wipers.PARK)


func sweep(angle: float):
	if angle == drawn: return
	drawn = angle
	glass.sweep(angle)


func sync(state: Wipers, rain: float, speed: float, aperture: float, inside: bool):
	sweep(state.angle)
	# From the street the glass shows its own beads.
	var raining := inside and rain > 0.0
	for pane in panes: pane.visible = raining
	if not raining: return
	water.set_shader_parameter("travel_phase", state.front_travel)
	water.set_shader_parameter("sweep", Vector4(state.phase, state.rate, state.park_age, state.last_rate))
	var wind := minf(1, absf(speed) * 0.041)
	water.set_shader_parameter("drift", lerpf(-0.74, 1.36, wind))
	driver_water.set_shader_parameter("open", aperture)
	roof_water.set_shader_parameter("drift", wind)
	roof_water.set_shader_parameter("travel_phase", state.wind_seconds)
	driver_water.set_shader_parameter("travel_phase", state.seconds * SIDE_DRIFT)
	side_water.set_shader_parameter("travel_phase", state.seconds * SIDE_DRIFT)
	hatch_water.set_shader_parameter("travel_phase", state.seconds * HATCH_DRIFT)
	for material in [water, driver_water, side_water, roof_water, hatch_water]:
		material.set_shader_parameter("seconds", state.seconds)
		material.set_shader_parameter("rain", rain)
