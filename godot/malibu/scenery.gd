extends Node3D
# Runtime glTF import follows lab/engines/godot/block.gd. Materials are
# shared across tiles so large plant atlases are decoded only once.
const DATA = "res://data/"
var world: Dictionary
var textures := {}
var materials := {}
var reef_materials: Array[StandardMaterial3D] = []
var tiles := {}
var loaded := {}
var all_sections := {}
var total_vertices := 0
var terrain := ShaderMaterial.new()
var facade := ShaderMaterial.new()
var paving: Array[ShaderMaterial] = []
var apron := ShaderMaterial.new()
var canopy_shader := Shader.new()
var wind_materials: Array[ShaderMaterial] = []
# Additive light spill baked from the browser (street lamp pools). These
# are lit only after dark and never write depth or cover what stands on them.
var glow_materials: Array[StandardMaterial3D] = []
var glow_nodes: Array[MeshInstance3D] = []
var glow_level := -1.0
# Sky visibility and canopy shade around the camera (landscape.gd). Absent
# in fixtures that stage scenery without it; everything then reads as open.
var landscape
# Kits and ground cover near the eye (flora.gd). Absent with the landscape,
# with --no-flora and in fixtures without it; the cards then draw everywhere.
var flora
# Loose sand, the tide line and what the sea left on it (coast.gd). Absent
# with the landscape, with --no-shore and in fixtures without it; the beach
# then draws as it did before.
var coast
# Frames, wall finish and entrance lights (buildings.gd). Absent without its
# records, with --no-architecture and in fixtures without it; the baked
# buildings then draw as they did before.
var buildings
var _section := false
var _id := ""
const GLOW_OPACITY := 0.083

# Caches exported before bake.js recorded `additive` list the pools as
# opaque. There, the only tinted, unlit, fully opaque transparent planes
# with a map are the illumination.js washes.
func is_glow(spec: Dictionary, mat: BaseMaterial3D) -> bool:
	if spec.has("additive"): return spec.additive
	var tint := mat.albedo_color
	return spec.kind == "solid" and spec.unlit and spec.transparent and spec.map != null \
		and spec.alpha == 0 and spec.opacity == 1 and minf(tint.r,minf(tint.g,tint.b)) < .98

func update_glow(night: float):
	var level := snappedf(night, .01)
	if level == glow_level: return
	glow_level = level
	for mat in glow_materials:
		mat.albedo_color.a = GLOW_OPACITY * level
	for i in range(glow_nodes.size()-1,-1,-1):
		if is_instance_valid(glow_nodes[i]): glow_nodes[i].visible = level > .01
		else: glow_nodes.remove_at(i)

func breeze(seconds: float, storm: float):
	for leaves in wind_materials:
		leaves.set_shader_parameter("seconds",seconds)
		leaves.set_shader_parameter("storm",storm)
	if flora: flora.wind(seconds, storm)
	if coast: coast.weather(seconds, storm)


# src/chaparral.js uses rounded, upward-facing normals on BOTH faces of
# each crossed card. Keep them independent of front/back raster winding.
const CANOPY := """
shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
#include "res://addons/anka_world/environment/foliage.gdshaderinc"
// NEAR RING
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform float cutoff;
uniform bool palm;
uniform float seconds;
uniform float storm;
varying vec3 crown_normal;
varying vec3 place;
varying float stem;
varying float straw;
varying float kit;
void vertex() {
	crown_normal = MODELVIEW_NORMAL_MATRIX * NORMAL;
	// The baked vertices already use the rebased world axes. Restore
	// the browser atlas V before weighting each blade from root to tip.
	place = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	vec2 p = place.xz;
	float v = 1.-UV.y;
	stem = 1.;
	straw = 0.;
	kit = 0.;
	if(palm){
		float gust=sin(.74*seconds+dot(p,vec2(.043,-.027)));
		float tip=v*v;
		float flex=sin(2.37*seconds+dot(p,vec2(.51,.26))+gust);
		VERTEX.xz+=vec2(.091,.053)*(1.+storm*2.75)*tip*(flex+.46*gust);
		VERTEX.y+=.045*tip*tip*sin(5.7*seconds+p.y*1.5+gust)*(1.+1.7*storm);
	}else{
		COLOR.rgb *= round(1.0 / COLOR.a);
		float h=clamp((fract(v*2.)-.008)/.984,0.,1.);
		stem = h;
		float gust=sin(seconds*1.36+dot(p,vec2(.24,.39)));
		float flutter=sin(seconds*3.7+dot(p,vec2(1.14,.66)));
		float tip=h*h*(1.+storm*2.61);
		VERTEX.x+=tip*(.055*gust+.021*sin(seconds*3.48+p.y));
		VERTEX.z+=tip*(.037*gust+.011*flutter);
		float grass=step(.667,UV.x)*(1.-step(.5,v));
		straw = grass;
		// The shrub fan and the grass become kits close to the eye.
		kit = step(.3334,UV.x)*(1.-step(.5,v));
		float bend=sin(seconds*.87-dot(p,vec2(.12,.054)));
		VERTEX.xz+=grass*tip*vec2(.073,.026)*bend;
		VERTEX.y-=grass*tip*.018*bend*bend;
	}
}
void fragment() {
	// NEAR FADE
	float fade = smoothstep(30.0, 149.0, length(VERTEX));
	vec4 leaf = texture(atlas, UV, mix(-0.51, 0.14, fade));
	ALBEDO = leaf.rgb * COLOR.rgb;
	if(!palm){
		// Chaparral leaves are darker and more saturated in the sun than
		// the plates, which were lit flat for the browser. Tips catch more
		// light than the wood below them. Cured grass stays pale straw.
		vec3 leafy = pow(ALBEDO, vec3(1.22)) * vec3(.9,.94,.82) * (.88 + .3*stem);
		vec3 cured = ALBEDO * vec3(1.08,1.,.8) * (.8 + .25*stem);
		ALBEDO = mix(leafy, cured, straw);
	}
	if(!palm) NORMAL = normalize(crown_normal);
	// Thin foliage transmits warm light through the blade edges.
	BACKLIGHT = ALBEDO * vec3(.29,.34,.13) * (1.0 - .6*fade);
	ALPHA = min(1.0, leaf.a * (1.0 + 0.24 * fade));
	ALPHA_SCISSOR_THRESHOLD = cutoff;
	// Cards cannot shade themselves. The environment field knows how deep
	// under the canopy this leaf sits and how much sun reaches that far.
	vec2 light = anka_foliage_light(place, stem, .55);
	if(!palm){
		// The cards cross at the stem, where a real shrub is densest.
		float core = 1. - abs(2.*fract(UV.x*3.) - 1.);
		light.y *= 1. - .5*core*core*(1. - .6*stem)*(1. - .6*straw);
		light.x *= 1. - .35*core*(1. - stem);
	}
	vec2 cover = anka_field_occlusion(light.x, light.y);
	AO = cover.x;
	AO_LIGHT_AFFECT = cover.y;
}
"""

func is_canopy(spec: Dictionary) -> bool:
	# Original v1 caches labelled both brush variants as solid. Only these
	# lit, vertex-painted cards used the 0.245 cutoff (palm fans use 0.31).
	if spec.map == null: return false
	return spec.kind == "canopy" or (spec.kind == "solid" and spec.vertex and
		spec.alpha == 0.245 and not spec.unlit)

func prepare_meshes(state: GLTFState):
	for entry in state.get_meshes():
		var mesh: ImporterMesh = entry.mesh
		var mat := mesh.get_surface_material(0)
		if not mat or not world.specs.has(mat.resource_name): continue
		var spec = world.specs[mat.resource_name]
		if spec.kind == "glass" and facade.shader:
			var faces := mesh.get_surface_arrays(0)
			var seeds := PackedColorArray()
			faces[Mesh.ARRAY_TEX_UV] = preload("res://openings.gd").layout(faces[Mesh.ARRAY_VERTEX], seeds)
			faces[Mesh.ARRAY_COLOR] = seeds
			# The same rooms tell the buildings which windows light the street.
			if buildings and _section: buildings.glass(_id, faces[Mesh.ARRAY_VERTEX], seeds, faces[Mesh.ARRAY_TEX_UV])
			mesh.clear()
			mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, faces, [], {}, mat)
			continue
		if spec.kind == "wall" and buildings and _section:
			buildings.wall(_id, mesh, mat)
			continue
		if spec.kind == "coastalRock":
			# Generate UV tangents on this scan alone, before generate_scene
			# quantizes the geometry. ArrayMesh.regen_normal_maps packs twice.
			assert(mesh.get_surface_count() == 1)
			var rock := mesh.get_surface_arrays(0)
			var flags := mesh.get_surface_format(0)
			var tool := SurfaceTool.new()
			tool.create_from_arrays(rock, Mesh.PRIMITIVE_TRIANGLES)
			tool.generate_tangents()
			rock[Mesh.ARRAY_TANGENT] = tool.commit_to_arrays()[Mesh.ARRAY_TANGENT]
			mesh.clear()
			mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, rock, [], {}, mat, "", flags)
			continue
		if not is_canopy(spec): continue
		# GLTFDocument retains float colours until generate_scene packs them
		# into RGBA8. Store the reciprocal multiplier in unused vertex alpha.
		# Decode before interpolation. Coverage always comes from the atlas.
		assert(mesh.get_surface_count() == 1)
		var arrays := mesh.get_surface_arrays(0)
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		for i in colors.size():
			var tint := colors[i]
			if tint.v > 1.0:
				colors[i] = tint / ceilf(tint.v)
		arrays[Mesh.ARRAY_COLOR] = colors
		if landscape and _section: landscape.add_cards(arrays)
		if flora and _section: flora.add_cards(arrays)
		mesh.clear()
		mesh.add_surface(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, mat)

func texture(file: String, flip_y := false, canopy := false) -> ImageTexture:
	var key := file + "#flip" if flip_y else file
	if not textures.has(key):
		var image = Image.new()
		var bytes = FileAccess.get_file_as_bytes(DATA+file+".bin")
		var status = image.load_png_from_buffer(bytes) if file.ends_with(".png") else image.load_webp_from_buffer(bytes)
		assert(status == OK, file)
		if flip_y: image.flip_y()
		# Old canvas PNGs lost the transparent border colours. Refill them
		# before mip generation without changing the cutout silhouette.
		if canopy and file.ends_with(".png"): image.fix_alpha_edges()
		image.generate_mipmaps()
		textures[key] = ImageTexture.create_from_image(image)
	return textures[key]

func setup():
	world = JSON.parse_string(FileAccess.get_file_as_string(DATA+"world.json"))
	assert(world.version == 1)
	var cabin = JSON.parse_string(FileAccess.get_file_as_string(DATA+"cabin.json"))
	world.rig.merge(cabin.rig)
	world.specs.merge(cabin.specs)
	terrain.shader = load("res://ground.gdshader")
	apron.shader = load("res://apron.gdshader")
	# Field targets and point sprites have only been validated on Forward+.
	if RenderingServer.get_current_rendering_method() == "forward_plus" and ResourceLoader.exists("res://landscape.gd"):
		landscape = load("res://landscape.gd").new()
		add_child(landscape)
		var args := OS.get_cmdline_user_args()
		landscape.setup(args.has("--economy"))
		if ResourceLoader.exists("res://station_light.gd") and load("res://station_light.gd").available():
			station_light = load("res://station_light.gd").new()
			add_child(station_light)
			station_light.setup(self, world.stations, DATA + "roadside_cafe.json")
			landscape.station_light = station_light
		landscape.bind(terrain)
		landscape.bind(apron)
		if ResourceLoader.exists("res://flora.gd") and not args.has("--no-flora"):
			flora = load("res://flora.gd").new()
			add_child(flora)
			flora.setup(self, landscape, args.has("--economy"))
		if ResourceLoader.exists("res://coast.gd") and not args.has("--no-shore"):
			coast = load("res://coast.gd").new()
			add_child(coast)
			coast.setup(self, landscape, args.has("--economy"))
	facade.shader = load("res://facade.gdshader")
	if ResourceLoader.exists("res://buildings.gd") and not OS.get_cmdline_user_args().has("--no-architecture"):
		buildings = load("res://buildings.gd").new()
		add_child(buildings)
		if not buildings.setup(self, OS.get_cmdline_user_args().has("--economy")):
			buildings.free()
			buildings = null
	# Browser TextureLoader flips the scan rows before upload.
	terrain.set_shader_parameter("beach",texture("coast_sand_02.webp", true))
	terrain.set_shader_parameter("beachN",texture("coast_sand_02_n.webp", true))
	terrain.set_shader_parameter("shellTone",texture("coast_sand_04_diff.webp", true))
	terrain.set_shader_parameter("shellFine",texture("coast_sand_04_nor_gl.webp", true))
	terrain.set_shader_parameter("groundTex",texture("grass_path_3.webp", true))
	terrain.set_shader_parameter("stone",texture("aerial_rocks_02.webp"))
	terrain.set_shader_parameter("grass",texture("rocky_terrain_02.webp"))
	facade.set_shader_parameter("roomA", texture("kiara_interior.webp", true))
	facade.set_shader_parameter("roomB", texture("lythwood_lounge.webp", true))
	facade.set_shader_parameter("surroundings", texture("illovo_beach_balcony.webp", true))
	apron.set_shader_parameter("cement",texture("brushed_concrete_diff.webp"))
	apron.set_shader_parameter("bitumen",texture("asphalt.webp"))
	for row in world.parts:
		tiles[row.id] = Rect2(row.min[0],row.min[2],row.max[0]-row.min[0],row.max[2]-row.min[2])
		total_vertices += int(row.vertices)

func surface(mat):
	var key = mat.resource_name
	if materials.has(key): return materials[key]
	if not world.specs.has(key):
		push_error("Unknown material "+key)
		return mat
	var spec = world.specs[key]
	if spec.kind == "terrain": return terrain
	if spec.kind == "apron": return apron
	if spec.kind == "glass" and facade.shader: return facade
	if spec.kind in ["road", "stripe"]:
		var finish := ShaderMaterial.new()
		finish.shader = load("res://pavement.gdshader")
		finish.set_shader_parameter("paint", spec.kind == "stripe")
		finish.set_shader_parameter("aggregate", texture(spec.map if spec.map else "asphalt.webp"))
		finish.set_shader_parameter("binder", texture("asphalt.webp"))
		paving.append(finish)
		if landscape: landscape.bind(finish)
		materials[key] = finish
		return finish
	var palm: bool = spec.map != null and spec.vertex and spec.alpha == .31 and not spec.unlit
	if palm or is_canopy(spec):
		if canopy_shader.code.is_empty():
			var code := CANOPY
			if flora and flora.stand:
				# Cards hand their plant to a kit inside the near ring.
				code = code.replace("// NEAR RING", '#include "res://addons/anka_world/vegetation/vegetation.gdshaderinc"')
				code = code.replace("// NEAR FADE", "if(kit > .5 && !anka_stand_far_keeps(place, FRAGCOORD.xy)) discard;")
			canopy_shader.code = code
		var leaves := ShaderMaterial.new()
		leaves.shader = canopy_shader
		leaves.set_shader_parameter("palm",palm)
		wind_materials.append(leaves)
		if landscape: landscape.bind(leaves)
		if flora and not palm: flora.bind_far(leaves)
		leaves.set_shader_parameter("atlas", texture(spec.map, false, true))
		leaves.set_shader_parameter("cutoff", spec.alpha)
		materials[key] = leaves
		return leaves
	if is_glow(spec, mat):
		mat.albedo_texture = texture(spec.map)
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		mat.disable_fog = true
		mat.albedo_color.a = 0.0
		mat.set_meta("glow", true)
		glow_materials.append(mat)
		glow_level = -1.0
		materials[key] = mat
		return mat
	mat.vertex_color_use_as_albedo = spec.vertex
	mat.vertex_color_is_srgb = false
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	if spec.kind == "wall":
		mat.albedo_texture = texture("white_stucco.webp")
		mat.normal_enabled = true
		mat.normal_texture = texture("white_stucco_nor_gl.webp")
		mat.normal_scale = .55
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3.ONE * .28
		mat.albedo_color = Color(1.15,1.15,1.15)
		mat.roughness = .84
	elif spec.kind == "glass":
		mat.roughness = .095
		mat.metallic_specular = .72
	if spec.kind == "coastalRock":
		# Three MeshStandardMaterial uses Lambert diffuse with GGX specular.
		mat.diffuse_mode = BaseMaterial3D.DIFFUSE_LAMBERT
		mat.texture_repeat = false
		# Reduce direct glare and retain diffuse sky bounce in shaded facets.
		# The additive fill is mostly constant with a smaller scan contribution.
		mat.metallic_specular = 0.12
		mat.albedo_color = Color(0.83, 0.85, 0.88)
		mat.emission_enabled = true
		mat.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
		mat.emission_texture = texture(spec.map)
		mat.emission = Color("93add4")
		mat.emission_energy_multiplier = 0.0
		reef_materials.append(mat)
	if spec.map:
		mat.albedo_texture = texture(spec.map)
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		if spec.get("normalMap"):
			mat.normal_enabled = true
			mat.normal_texture = texture(spec.normalMap)
			mat.normal_scale = spec.normalScale
		if spec.get("roughnessMap"):
			mat.roughness_texture = texture(spec.roughnessMap)
			mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
	# A scan brought to the reflectance measured at the place itself.
	if spec.get("tone"): mat.albedo_color = Color(spec.tone[0], spec.tone[1], spec.tone[2]).linear_to_srgb()
	if spec.alpha > 0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = spec.alpha
	elif spec.transparent or spec.kind == "glass":
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		var color = mat.albedo_color
		color.a = 0.52 if spec.kind == "glass" else spec.opacity
		mat.albedo_color = color
	if spec.unlit and not printed.has(key): mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if spec.emission != "000000":
		mat.emission_enabled = true
		mat.emission = Color.html(spec.emission)
		mat.emission_energy_multiplier = spec.power
	materials[key] = mat
	if spec.kind == "wall" and buildings and _section:
		var finish = buildings.wall_finish(mat, landscape)
		if finish:
			materials[key] = finish
			return finish
	# Opaque parts of the place itself stand in its sky and canopy shade.
	# The reef scan is relit every frame through its standard material.
	# Glass and stickers follow only where a room lights them.
	var clear: bool = spec.transparent and not (station_light and station_light.near.has(key))
	if landscape and _section and spec.kind in ["solid", "wall"] and (not spec.unlit or printed.has(key)) and not clear:
		materials[key] = landscape.grounded(mat)
	return materials[key]

func model(id: String) -> Node3D:
	var doc = GLTFDocument.new()
	var state = GLTFState.new()
	var flags := 0
	if id == "cockpit" and world.specs.values().any(
		func(s): return s.kind == "solid" and s.map and s.get("normalMap")
	):
		flags = GLTFDocument.IMPORT_FLAG_GENERATE_TANGENT_ARRAYS
	# Drop the source GLB before preparing and packing the decoded meshes.
	var err = doc.append_from_buffer(FileAccess.get_file_as_bytes(DATA+id+".glb.bin"), "", state, flags)
	assert(err == OK, id)
	_section = tiles.has(id)
	_id = id
	prepare_meshes(state)
	var root = doc.generate_scene(state)
	state = null # Release import arrays before decoding surface textures.
	root.name = id
	for node in root.find_children("*","MeshInstance3D",true,false):
		register_part(node)
		if landscape and _section: survey(root, node)
		for i in node.mesh.get_surface_count():
			var mat = node.mesh.surface_get_material(i)
			if mat:
				var spec = world.specs.get(mat.resource_name)
				# The exported car includes horizontal, unlit contact planes.
				# Keep these on the road with the tyres, independent of suspension.
				if id == "vehicle" and spec and spec.transparent and spec.unlit and spec.map:
					var box: AABB = node.mesh.get_aabb()
					if box.size.y < .001 and absf(box.position.y) < .08:
						contact_patches.append(node)
						node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if spec and spec.kind == "coastalRock":
					# headlands.js receives shadows but casts none on this scan.
					node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var finish = surface(mat)
				node.set_surface_override_material(i, finish)
				if finish is StandardMaterial3D and finish.has_meta("glow"):
					node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					node.visible = false
					glow_nodes.append(node)
					glow_level = -1.0
	if buildings and _section: buildings.attach(id, root)
	return root

# Tell the environment field what this baked mesh is. Sections sit at the
# scene origin, so a node's place under its section root is its world place.
func survey(root: Node3D, node: MeshInstance3D):
	var mat = node.mesh.surface_get_material(0)
	var spec = world.specs.get(mat.resource_name) if mat else null
	if not spec: return
	var at := node.transform
	var parent := node.get_parent()
	while parent != root:
		at = parent.transform * at
		parent = parent.get_parent()
	var kind: int = landscape.role(spec, is_canopy(spec))
	landscape.add_mesh(node.mesh, at, kind)
	if station_light:
		station_light.add_mesh(node.mesh, at, spec, mat)
		if station_light.printed(node.mesh, at, spec): printed[mat.resource_name] = true
	if flora: flora.add_mesh(node.mesh, at, kind, spec.kind == "terrain")

# cut hurries work that is otherwise spread thin.
func environment_sync(camera: Camera3D, light, cut := true):
	# The same share of the solar disc the light rig gives its sun.
	var open: float = (1.0 - light.cover) * (1.0 - light.cover)
	if landscape: landscape.sync(camera, light.sun_direction, open)
	if station_light: station_light.sync(camera.global_position, light, cut)
	if flora: flora.sync(camera)
	if coast: coast.sync(camera)

func environment_settling() -> bool:
	return (landscape != null and landscape.settling()) or (flora != null and flora.settling()) \
		or (coast != null and coast.settling()) or (station_light != null and station_light.settling())

func stream(eye: Vector3, instant=false):
	if all_sections.is_empty():
		var began = Time.get_ticks_msec()
		for id in tiles:
			var tile = model(id)
			tile.visible = false
			add_child(tile)
			all_sections[id] = tile
		if station_light: station_light.build()
		print("Prepared ",all_sections.size()," sections in ",Time.get_ticks_msec()-began," ms")
	var center = Vector2(eye.x,eye.z)
	var next = []
	for id in tiles:
		var bounds = tiles[id]
		var delta = center - center.clamp(bounds.position,bounds.end)
		var dist = delta.length()
		if dist > 710 and loaded.has(id):
			loaded[id].visible = false
			loaded.erase(id)
		elif dist < 590 and not loaded.has(id):
			next.append([dist,id])
	next.sort_custom(func(a,b):return a[0]<b[0])
	for item in next:
		var node = all_sections[item[1]]
		node.visible = true
		loaded[item[1]] = node
		if not instant: break

# The cache stores all driver-door meshes in the hinge group. The side
# pane is its only transparent surface. The cockpit shader pane was omitted
# by bake.js, so use the same curved mesh there with the cabin tint.
var panes: Array[MeshInstance3D] = []
var driver_window: MeshInstance3D


# The modelY.js door stops at the exterior post. The detailed trim.js
# B-pillar sits farther aft. Continue the six curved rows into that pillar
# on the cabin copy only, keeping the original vertices at the join.
func cabin_glass(door: Mesh) -> Mesh:
	var source := door.surface_get_arrays(0)
	var points: PackedVector3Array = source[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = source[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = source[Mesh.ARRAY_INDEX]
	# The cache splits triangle vertices. The penultimate column ends at
	# z=0.164 m and the trailing edge runs from 0.211 to 0.269 m.
	var edge := {}
	for i in points.size():
		if points[i].z > 0.19:
			edge[points[i]] = i
	var rows := edge.keys()
	if rows.size() != 7: return door
	rows.sort_custom(func(a, b): return a.y > b.y)
	var tilt := Basis(Vector3.BACK, -0.132)
	for i in rows.size():
		var tip := points.size()
		points.append(Vector3(-0.893, 1.317, 0.425) + tilt.y * (0.31 - 0.62 * i / 6.0))
		normals.append(-tilt.x)
		if i > 0:
			indices.append_array([edge[rows[i - 1]], tip - 1, edge[rows[i]], edge[rows[i]], tip - 1, tip])
	# Tint and rain use car coordinates directly. Drop unused attributes.
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = points
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var glass := ArrayMesh.new()
	glass.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return glass


func setup_window(vehicle: Node3D, cabin: Node3D):
	for key in motion:
		var part = world.rig[key]
		if part.role != "door" or part.angle >= 0:
			continue
		for node in motion[key]:
			var mat = node.get_active_material(0)
			if mat.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA:
				continue
			var inside := node.duplicate() as MeshInstance3D
			inside.mesh = cabin_glass(node.mesh)
			cabin.add_child(inside)
			driver_window = inside
			for pane in [node, inside]:
				var glass := ShaderMaterial.new()
				glass.shader = load("res://window.gdshader")
				glass.set_shader_parameter("interior", pane == inside)
				glass.set_shader_parameter("tint", Color("75a3b2") if pane == inside else mat.albedo_color)
				glass.set_shader_parameter("opacity", 0.18 if pane == inside else mat.albedo_color.a)
				glass.set_shader_parameter("metal", mat.metallic)
				glass.set_shader_parameter("rough", mat.roughness)
				pane.material_override = glass
				panes.append(pane)
		# Reuse the padded sill from interior.js on the simplified exterior
		# door. Extend its underside to meet the lower outer weather strip.
		for trim in cabin.find_children("*", "MeshInstance3D", true, false):
			var bounds: AABB = trim.get_aabb()
			if bounds.get_center().distance_to(Vector3(-0.881, 1.044, -0.196)) > 0.001:
				continue
			var pad := trim.duplicate() as MeshInstance3D
			var hinge := Node3D.new()
			vehicle.add_child(hinge)
			hinge.add_child(pad)
			pad.scale.y = 3.0
			pad.position.y = -2.0 * bounds.end.y
			motion[key].append(hinge)
			break
	assert(panes.size() == 2, "Expected one transparent driver pane")


var motion := {}
# How far the street lamps have come on.
var night := 0.0
# Light in and under the roadside café (station_light.gd). Absent without a
# rendering device. Names of materials that are print rather than glow there.
var station_light
var printed := {}
var wheel_spin := {}
var contact_patches: Array[MeshInstance3D] = []
var lamps := []
var traffic_model

func register_part(node):
	var key = str(node.name).get_slice("_",0)
	if not world.rig.has(key): return
	if not motion.has(key): motion[key] = []
	motion[key].append(node)

func station_lighting():
	# The room brings its own lamps.
	if station_light: return
	for station in world.stations:
		var anchor = Node3D.new()
		add_child(anchor)
		anchor.position = vector(station.position)
		anchor.rotation.y = station.angle
		# src/services.js hangs the canopy strips just above the light.
		# Only the interior bulb spills upward onto the ceiling.
		var canopy := SpotLight3D.new()
		anchor.add_child(canopy)
		canopy.position = Vector3(9.1, 3.68, 0)
		canopy.rotation.x = -PI / 2
		canopy.spot_angle = 84.0
		canopy.spot_range = 12.0
		canopy.spot_angle_attenuation = 0.55
		canopy.light_color = Color("ffead2")
		var interior := OmniLight3D.new()
		anchor.add_child(interior)
		interior.position = Vector3(17.45, 2.79, 0)
		interior.omni_range = 10.0
		interior.omni_attenuation = 0.75
		interior.light_color = Color("ffdfa8")
		for lamp in [canopy, interior]:
			lamp.light_energy = 0
			lamps.append(lamp)

func vector(a):
	return Vector3(a[0],a[1],a[2])

# Approximate diffuse sky and water bounce independently of nearby lamps.
func update_rock_light(hour: float, rain: float):
	var fill := smoothstep(5.0, 7.0, hour) * (1.0 - smoothstep(17.5, 19.0, hour))
	for reef in reef_materials:
		# A storm darkens porous stone and tightens the reflected highlight.
		reef.roughness = lerpf(1., .47, rain)
		reef.metallic_specular = lerpf(.12, .38, rain)
		reef.albedo_color = Color(.83,.85,.88).lerp(Color(.64,.67,.71), rain)
		reef.emission_energy_multiplier = 0.03 * fill * (1.0 - 0.65 * rain)

func animate(game,dt):
	for pane in panes:
		pane.visible = game.aperture < 1.0
		pane.material_override.set_shader_parameter("aperture", game.aperture)
	apron.set_shader_parameter("rain",game.rain)
	for finish in paving:
		finish.set_shader_parameter("rain", game.rain)
	night = maxf(smoothstep(16.8,19.2,game.hour),1.-smoothstep(5.,7.4,game.hour))
	update_glow(night)
	if station_light: station_light.night = night
	if buildings: buildings.sync(night, game.rain)
	update_rock_light(game.hour, game.rain)
	var sprung: Transform3D = game.chassis.body() if "chassis" in game else Transform3D.IDENTITY
	var planted := sprung.affine_inverse()
	for patch in contact_patches:
		patch.transform = planted
	for lamp in lamps:
		lamp.light_energy = (2.2 if lamp is SpotLight3D else 0.78) * night
	for key in motion:
		var part = world.rig[key]
		var pivot = vector(part.pivot) if part.has("pivot") else Vector3.ZERO
		var orientation = Basis.IDENTITY
		var offset = Vector3.ZERO
		match part.role:
			"wheel":
				# Same axle geometry as play.js. +Y yaw points the nose toward -X.
				# At an assisted stop the yaw filter can outlast forward motion.
				var lock: float = game.route.vehicle.turn
				var tangent := tan(clampf(game.wheel_angle, -lock, lock))
				var along: float = 1.0 + pivot.x * tangent / game.route.vehicle.axle
				var across := tangent if pivot.z < 0 else 0.0
				var steer := atan2(across, along)
				# Each tyre travels a different arc around the rear turn centre.
				var travel: float = game.speed * dt
				if not game.assist:
					var weight: float = game.Motor.parking_weight(game.speed) * (1.0 - absf(game.slide))
					travel *= lerpf(1.0, Vector2(along, across).length(), weight)
				var spin := fmod(wheel_spin.get(key,0.0) - travel/part.radius, TAU)
				wheel_spin[key] = spin
				orientation = Basis(Vector3.UP,steer)*Basis(Vector3.RIGHT,spin)
			"steering":
				orientation = Basis(Vector3(0,.286,.958).normalized(),game.wheel_turn())
			"door":
				if part.angle < 0 and game.boarding:
					orientation = Basis(Vector3.UP,part.angle*game.boarding.opening)
			"slider":
				var frame = Basis(Vector3.UP,part.angle)
				var pt = frame.inverse()*(game.feet-vector(part.position))
				var near = not game.driving and abs(pt.x-14.7)<3.88 and abs(pt.z-part.center)<2.26
				if near: offset = frame*Vector3(0,0,part.side*part.width)
		var nodes = motion[key]
		for n in range(nodes.size()-1,-1,-1):
			var item = nodes[n]
			if not is_instance_valid(item):
				nodes.remove_at(n)
				continue
			if part.role == "roof": item.visible = not game.driver_view
			elif part.role == "slider": item.position = item.position.lerp(offset,1.-exp(-9.*dt))
			elif part.role == "wheel": item.transform = planted*Transform3D(orientation,pivot-orientation*pivot)
			else: item.transform = Transform3D(orientation,pivot-orientation*pivot)
