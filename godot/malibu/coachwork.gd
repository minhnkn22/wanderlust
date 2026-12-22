extends RefCounted
# Material roles are independent of glTF slot order. Existing exports lack
# roles, so recover only the original Juniper material signatures.
var finishes := {}

func setup(car: Node3D, scenery):
	for node in car.find_children("*","MeshInstance3D",true,false):
		if node.mesh.get_surface_count()!=1: continue
		var mat = node.get_surface_override_material(0)
		if not mat is StandardMaterial3D: continue
		var spec: Dictionary = scenery.world.specs.get(mat.resource_name,{})
		var role: String = spec.get("coachwork","")
		if not spec.has("coachwork"):
			if is_equal_approx(mat.metallic,.21) and is_equal_approx(mat.roughness,.23):
				role="lacquer"
			elif spec.get("transparent",false) and is_equal_approx(mat.metallic,.62) and is_equal_approx(mat.roughness,.095):
				# Both fixed sides can be batched into one wide mesh. They
				# share the moving pane material, unlike the panoramic roof.
				var side = scenery.panes[0].get_surface_override_material(0)
				role="sideGlass" if mat==side else "windscreen"
		if role not in ["sideGlass","windscreen","lacquer"]: continue
		if node == scenery.panes[0]: role="moving"
		if not finishes.has(role):
			var finish:=ShaderMaterial.new()
			finish.shader=preload("lacquer.gdshader") if role=="lacquer" else preload("solar.gdshader")
			finish.set_shader_parameter("pigment",mat.albedo_color)
			finish.set_shader_parameter("surroundings",scenery.facade.get_shader_parameter("surroundings"))
			if role!="lacquer":
				finish.set_shader_parameter("side",role!="windscreen")
				finish.set_shader_parameter("moving",role=="moving")
			finishes[role]=finish
		node.material_override=finishes[role]

func weather(daylight:float, rain:float):
	for finish in finishes.values():
		finish.set_shader_parameter("daylight",daylight)
		finish.set_shader_parameter("drizzle",rain)
