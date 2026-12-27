extends Node3D
# Runtime glTF import follows lab/engines/godot/block.gd. Materials are
# shared across tiles so large plant atlases are decoded only once.
const DATA = "res://data/"
const Surroundings := preload("res://addons/anka_world/vehicles/surroundings.gd")
const Bodywork := preload("res://addons/anka_world/vehicles/bodywork.gd")
const Worn := preload("res://addons/anka_world/streets/worn.gd")
const Stack := preload("res://addons/anka_world/display/stack.gd")
const Later := preload("res://addons/anka_world/onward/later.gd")
const Simple := preload("res://addons/anka_world/display/simple.gd")
const Pictures := preload("res://addons/anka_world/pictures.gd")
const _TERRAIN_FILES := ["coast_sand_02.webp", "coast_sand_02_n.webp", "coast_sand_04_diff.webp", "coast_sand_04_nor_gl.webp", "grass_path_3.webp", "aerial_rocks_02.webp", "rocky_terrain_02.webp"]
# The simple renderer, which is also the one of a browser.
static var lean := Simple.needed()
var world: Dictionary
var textures := {}
var materials := {}
var tiles := {}
var loaded := {}
var all_sections := {}
var total_vertices := 0
var terrain := ShaderMaterial.new()
var facade := ShaderMaterial.new()
var paving: Array[ShaderMaterial] = []
# The highway's own surface, off a photograph: godot/regions/malibu_road.
var worn: Worn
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
# The surveyed trees (trees.gd). Absent without their records.
var trees
# Loose sand, the tide line and what the sea left on it (coast.gd). Absent
# with the landscape, with --no-shore and in fixtures without it; the beach
# then draws as it did before.
var coast
# Frames, wall finish and entrance lights (buildings.gd). Absent without its
# records, with --no-architecture and in fixtures without it; the baked
# buildings then draw as they did before.
var buildings
# The measured houses between the road and the beach (beach_houses.gd). Absent
# without their records, with --no-fronts and in fixtures without them.
var beach_houses
var hill_houses
var _section := false
var _id := ""
# Sections that are not in the game itself and come along the way (the browser): what has arrived and is still to be built.
var later := Later.new()
# Where the player will stand, if somebody knows it before setup(). What lies there travels while all else is set up.
var begins := Vector3.INF
var _begun := false
var _come := {}
var _ask_again := 0
# Sections are visible within 590 m (hidden past 710 m). Ask 760 m ahead and release beyond 960 m so distant unseen sections do not sit in RAM and VRAM.
const ASK_WITHIN := 760.0
const KEEP_WITHIN := 960.0
# Those that came along the way. An app has all of them, and keeps them.
var _brought := {}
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
varying float rise;
varying float straw;
varying float kit;
void vertex() {
	crown_normal = MODELVIEW_NORMAL_MATRIX * NORMAL;
	// The baked vertices already use the rebased world axes. Restore
	// the browser atlas V before weighting each blade from root to tip.
	place = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	vec2 p = place.xz;
	float v = 1.-UV.y;
	rise = 1.;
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
		rise = h;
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
	// Where a card covers a sliver of a pixel, what its corners bring is carried on far beyond them,
	// and the bloom makes a green flash of one such pixel.
	float stem = clamp(rise, 0.0, 1.0);
	ALBEDO = leaf.rgb * clamp(COLOR.rgb, vec3(0.0), vec3(4.0));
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
		var bytes := FileAccess.get_file_as_bytes(DATA+file+".bin")
		var packed := Pictures.is_packed(bytes)
		var image := Pictures.decode_image(bytes)
		assert(image != null, file)
		if not packed:
			if flip_y: image.flip_y()
			# Old canvas PNGs lost the transparent border colours. Refill them
			# before mip generation without changing the cutout silhouette.
			if canopy and file.ends_with(".png"): image.fix_alpha_edges()
			image.generate_mipmaps()
		textures[key] = ImageTexture.create_from_image(image)
		if packed: textures[key].set_meta(&"dark", Pictures.is_dark_packed(bytes))
		# While all is set up, several want to look at it again (display/simple.gd, display/stack.gd).
		if lean and _setting_up and (not packed or file in _TERRAIN_FILES): textures[key].set_meta(&"image", image)
	return textures[key]

# It ends with the scenery, also where nothing is ever streamed.
func _init():
	add_child(later, false, INTERNAL_MODE_FRONT)

func setup():
	world = JSON.parse_string(FileAccess.get_file_as_string(DATA+"world.json"))
	assert(world.version == 1)
	for row in world.parts:
		tiles[row.id] = Rect2(row.min[0],row.min[2],row.max[0]-row.min[0],row.max[2]-row.min[2])
		total_vertices += int(row.vertices)
	var first_tile: String = world.parts[0].id
	world.erase("parts")
	if not begins.is_finite(): begins = vector(world.stations[0].position)
	if not Later.here(DATA+first_tile+".glb.bin"):
		later.together = 6
		_ask(Vector2(begins.x, begins.z), 700.0)
		later.hurry()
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
	if ResourceLoader.exists("res://beach_houses.gd") and not OS.get_cmdline_user_args().has("--no-fronts"):
		beach_houses = _houses("res://data/fronts")
		hill_houses = _houses("res://data/hillside")
	if ResourceLoader.exists("res://trees.gd") and not OS.get_cmdline_user_args().has("--no-trees") and DisplayServer.get_name() != "headless":
		trees = load("res://trees.gd").new()
		add_child(trees)
		if not trees.setup(landscape, OS.get_cmdline_user_args().has("--economy")):
			trees.free()
			trees = null
	# Browser TextureLoader flips the scan rows before upload.
	terrain.set_shader_parameter("beach",texture("coast_sand_02.webp", true))
	terrain.set_shader_parameter("beachN",texture("coast_sand_02_n.webp", true))
	terrain.set_shader_parameter("shellTone",texture("coast_sand_04_diff.webp", true))
	terrain.set_shader_parameter("shellFine",texture("coast_sand_04_nor_gl.webp", true))
	terrain.set_shader_parameter("groundTex",texture("grass_path_3.webp", true))
	terrain.set_shader_parameter("stone",texture("aerial_rocks_02.webp"))
	terrain.set_shader_parameter("grass",texture("rocky_terrain_02.webp"))
	if lean:
		if Stack.lean(terrain, ["stone", "grass", "groundTex", "beach", "shellTone"], ["beachN", "shellFine"]):
			# Terrain now reads from the stacked arrays alone; drop the seven standalone copies.
			for f in _TERRAIN_FILES:
				textures.erase(f)
				textures.erase(f + "#flip")
		else:
			push_error("The ground has more pictures than this renderer can take")
	facade.set_shader_parameter("roomA", texture("kiara_interior.webp", true))
	facade.set_shader_parameter("roomB", texture("lythwood_lounge.webp", true))
	facade.set_shader_parameter("surroundings", texture("illovo_beach_balcony.webp", true))
	apron.set_shader_parameter("cement",texture("brushed_concrete_diff.webp"))
	apron.set_shader_parameter("bitumen",texture("asphalt.webp"))

# Setting up is over, and nobody looks at the images themselves any more.
func forget():
	_setting_up = false
	for key in textures: textures[key].remove_meta(&"image")

var _setting_up := true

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
		finish.set_shader_parameter("aggregate", texture("asphalt_floor.webp"))
		finish.set_shader_parameter("binder", texture("asphalt.webp"))
		if worn == null:
			worn = Worn.new()
			if not worn.open(DATA + "road/worn.json"): push_error("The surface of the highway is missing")
		worn.bind(finish)
		# The highway is crowned and drains: a thick film, and no ponds between the lanes.
		finish.set_shader_parameter("puddles", 0.4)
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
			canopy_shader.code = Simple.adapt(code)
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
	mat.cull_mode = BaseMaterial3D.CULL_BACK if spec.get("front") else BaseMaterial3D.CULL_DISABLED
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
	materials[key] = Simple.shade(mat) if spec.unlit and spec.transparent else Simple.tinted(mat)
	if spec.kind == "wall" and buildings and _section:
		var finish = buildings.wall_finish(mat, landscape)
		if finish:
			materials[key] = finish
			return finish
	# Opaque parts of the place itself stand in its sky and canopy shade.
	# Glass and stickers follow only where a room lights them.
	var clear: bool = spec.transparent and not (station_light and station_light.near.has(key))
	if landscape and _section and spec.kind in ["solid", "wall"] and (not spec.unlit or printed.has(key)) and not clear:
		materials[key] = landscape.grounded(mat)
	# A faint print, such as the contact shadow under a chair, has no back.
	if spec.get("front") and spec.map and spec.opacity == 1: materials[key].next_pass = sign_back(spec)
	return materials[key]


# A sign is printed on one side. From behind it is bare metal.
func sign_back(spec: Dictionary) -> ShaderMaterial:
	if not sign_metal:
		sign_metal = Shader.new()
		sign_metal.code = Simple.adapt(SIGN_BACK)
	var back := ShaderMaterial.new()
	back.shader = sign_metal
	back.set_shader_parameter("face", texture(spec.map))
	return back


var sign_metal: Shader
const SIGN_BACK := """
shader_type spatial;
render_mode cull_front;
uniform sampler2D face : source_color, filter_linear_mipmap;
void fragment() {
	if (texture(face, UV).a < 0.5) discard;
	NORMAL = -NORMAL;
	ALBEDO = vec3(0.36, 0.37, 0.38);
	ROUGHNESS = 0.6;
	METALLIC = 0.35;
}
"""

func model(id: String, bytes := PackedByteArray()) -> Node3D:
	var doc = GLTFDocument.new()
	var state = GLTFState.new()
	# Drop the source GLB before preparing and packing the decoded meshes.
	var err = doc.append_from_buffer(bytes if bytes else FileAccess.get_file_as_bytes(DATA+id+".glb.bin"), "", state)
	if err != OK:
		push_error("%s cannot be read" % id)
		return null
	_section = tiles.has(id)
	_id = id
	prepare_meshes(state)
	var root = doc.generate_scene(state)
	if root == null:
		push_error("%s has no scene" % id)
		return null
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
				var finish = surface(mat)
				node.set_surface_override_material(i, finish)
				# A road lies on the ground: at the coarse shadow of the simple renderer it would only darken itself.
				if lean and spec and spec.kind in ["road", "stripe", "apron"]: node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				if finish is StandardMaterial3D and finish.has_meta("glow"):
					node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					node.visible = false
					glow_nodes.append(node)
					glow_level = -1.0
	if buildings and _section: buildings.attach(id, root)
	if id == "vehicle" and FileAccess.file_exists(DATA + "body.json"): dress(root)
	return root

# The measured car, inside and out. Its sheet says what every part does.
const Cabin := preload("res://addons/anka_world/vehicles/cabin.gd")
var bodywork := Bodywork.new()
var fittings := Cabin.new()
var cabin: Node3D

func dress(car: Node3D):
	var sheet: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DATA + "body.json"))
	bodywork.scan_folder = DATA
	var car_script := preload("res://addons/anka_world/vehicles/car.gd")
	var body: Node3D = car_script.kept(DATA + "cars/model_y").instantiate()
	body.name = "body"
	car.add_child(body)
	bodywork.setup(body, sheet)
	# The car says where its number plate goes, and the region brings the picture.
	for row in sheet.get("plates", []): body.add_child(car_script.plate(row, texture("plate.png")))
	Surroundings.adopt(car)
	cabin = Bodywork.read(DATA + "cabin.glb.bin")
	cabin.name = "cabin"
	car.add_child(cabin)
	bodywork.setup(cabin, sheet)
	Cabin.seat(bodywork, sheet.cabin.seats)
	fittings.setup(bodywork, sheet.cabin)
	if lean:
		# Nobody sees through the roof whether the seats throw a shadow too. The dash and the lining do: without them the sun lies on the hands at the wheel.
		for part in cabin.find_children("*", "GeometryInstance3D", true, false):
			if not str(part.name) in ["cabin_in-dash", "cabin_in-dark", "cabin_in-liner", "cabin_in-white"]: part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Surroundings.adopt(cabin, Surroundings.INSIDE)
	for part in sheet.parts:
		world.rig[part] = sheet.parts[part]
		motion[part] = bodywork.parts[part].duplicate()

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

# Something solid that is not baked scenery shades the ground and holds back light as if it were.
func stand(box: AABB, at: Transform3D, albedo: Color):
	var mesh := BoxMesh.new()
	mesh.size = box.size
	at = at.translated_local(box.get_center())
	if landscape: landscape.add_mesh(mesh, at, landscape.OBJECT)
	if station_light: station_light.add_box(mesh, at, albedo)

# cut hurries work that is otherwise spread thin.
# One side of the highway's houses, or nothing where its records are absent.
func _houses(data: String):
	var row = load("res://beach_houses.gd").new()
	row.data = data
	add_child(row)
	if row.setup(landscape, buildings.style.lights if buildings else {}, OS.get_cmdline_user_args().has("--economy")): return row
	row.free()
	return null


func environment_sync(camera: Camera3D, light, cut := true):
	# The same share of the solar disc the light rig gives its sun.
	var open: float = (1.0 - light.cover) * (1.0 - light.cover)
	if landscape: landscape.sync(camera, light.sun_direction, open)
	if station_light: station_light.sync(camera.global_position, light, cut)
	if flora: flora.sync(camera)
	if coast: coast.sync(camera)
	for row in [beach_houses, hill_houses]:
		if row: row.sync(camera.global_position, light, night, wet, cut)
	if trees: trees.sync(camera.global_position, light, cut)

func environment_settling() -> bool:
	return (landscape != null and landscape.settling()) or (flora != null and flora.settling()) \
		or (coast != null and coast.settling()) or (station_light != null and station_light.settling())

# `hurry` is for behind the curtain: as much as fits into a short moment, instead of one thing a frame.
func stream(eye: Vector3, instant=false, hurry=false):
	if not _begun:
		_begun = true
		var began = Time.get_ticks_msec()
		for id in tiles:
			if not Later.here(DATA+id+".glb.bin"): continue
			var tile = model(id)
			tile.visible = false
			add_child(tile)
			all_sections[id] = tile
		if station_light: station_light.build()
		print("Prepared ",all_sections.size()," sections in ",Time.get_ticks_msec()-began," ms")
	var center = Vector2(eye.x,eye.z)
	if all_sections.size() < tiles.size() or not _brought.is_empty():
		var since := Time.get_ticks_msec()
		later.together = 6 if hurry else 4
		while _bring(center) and hurry and Time.get_ticks_msec() - since < 100: pass
	var next = []
	for id in tiles:
		var bounds = tiles[id]
		var delta = center - center.clamp(bounds.position,bounds.end)
		var dist = delta.length()
		if dist > 710 and loaded.has(id):
			loaded[id].visible = false
			loaded.erase(id)
		elif dist < 590 and not loaded.has(id) and all_sections.has(id):
			next.append([dist,id])
	next.sort_custom(func(a,b):return a[0]<b[0])
	for item in next:
		var node = all_sections[item[1]]
		node.visible = true
		loaded[item[1]] = node
		if not instant and not hurry: break

# Ask for what comes next, the nearest first, and build one of those that have come. A long frame each, and never two.
func _bring(center: Vector2) -> bool:
	# Twice a second is often enough to say how far off each one is.
	if Time.get_ticks_msec() >= _ask_again:
		_ask_again = Time.get_ticks_msec() + 500
		_let_go(center)
		_ask(center, ASK_WITHIN)
	var near := ""
	for id in _come:
		if near == "" or _away(id, center) < _away(near, center): near = id
	# What is far off can wait a little, so that the frames between stay short.
	if near == "" or (_away(near, center) > 590.0 and Engine.get_process_frames() % 4): return false
	var tile := model(near, _come[near])
	_come.erase(near)
	if tile == null:
		# Whole and still not to be read: a fault of the build, so no hurry to fetch it again.
		_ask_again = Time.get_ticks_msec() + 10000
		_unread += 1
		return true
	tile.visible = false
	add_child(tile)
	all_sections[near] = tile
	_brought[near] = true
	return true

func _ask(center: Vector2, within: float):
	for id in tiles:
		if all_sections.has(id) or _come.has(id): continue
		var away := _away(id, center)
		if away < within: later.ask(DATA+id+".glb.bin", _arrived.bind(id), away)

# Two at a time, for each has a hundred things to take apart.
func _let_go(center: Vector2):
	for id in _come.keys():
		if _away(id, center) > KEEP_WITHIN: _come.erase(id)
	var far := _brought.keys().filter(func(id): return _away(id, center) > KEEP_WITHIN)
	for id in far.slice(0, 4):
		_brought.erase(id)
		loaded.erase(id)
		all_sections[id].queue_free()
		all_sections.erase(id)

var _unread := 0

func trouble() -> bool: return _unread >= 3 or later.trouble()

# A model says how long it is. Half of one, or a page that says sorry, does not fit.
func _arrived(bytes: PackedByteArray, id: String) -> bool:
	var whole := bytes.size() > 12 and bytes.decode_u32(0) == 0x46546C67 and bytes.decode_u32(8) == bytes.size()
	if whole: _come[id] = bytes
	return whole

func _away(id: String, center: Vector2) -> float:
	var bounds: Rect2 = tiles[id]
	return (center - center.clamp(bounds.position, bounds.end)).length()

# Whether everything within so many metres is there. The curtain waits for it.
func ready_near(eye: Vector3, metres: float) -> bool:
	if all_sections.size() == tiles.size(): return true
	return tiles.keys().all(func(id): return all_sections.has(id) or _away(id, Vector2(eye.x, eye.z)) > metres)

var motion := {}
# How far the street lamps have come on.
var night := 0.0
var wet := 0.0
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

func animate(game,dt):
	if bodywork.sheet: bodywork.window("pane-l", game.aperture)
	apron.set_shader_parameter("rain",game.rain)
	for finish in paving:
		finish.set_shader_parameter("wet", game.rain)
		finish.set_shader_parameter("falling", game.rain)
		if game.rain > 0.0: finish.set_shader_parameter("seconds", fmod(Time.get_ticks_msec() * 0.001, 600.0))
	wet = game.rain
	night = maxf(smoothstep(16.8,19.2,game.hour),1.-smoothstep(5.,7.4,game.hour))
	update_glow(night)
	if station_light: station_light.night = night
	if buildings: buildings.sync(night, game.rain)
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
			"wheel", "hub":
				# Same axle geometry as play.js. +Y yaw points the nose toward -X.
				# At an assisted stop the yaw filter can outlast forward motion.
				var lock: float = game.route.vehicle.turn
				var tangent := tan(clampf(game.wheel_angle, -lock, lock))
				var along: float = 1.0 + pivot.x * tangent / game.route.vehicle.axle
				var across := tangent if pivot.z < 0 else 0.0
				var steer := atan2(across, along)
				if part.role == "hub":
					# The caliper steers with its wheel and does not spin.
					orientation = Basis(Vector3.UP, steer)
					for item in motion[key]: item.transform = planted*Transform3D(orientation,pivot-orientation*pivot)
					continue
				# Each tyre travels a different arc around the rear turn centre.
				var travel: float = game.speed * dt
				if not game.assist:
					var weight: float = game.Motor.parking_weight(game.speed) * (1.0 - absf(game.slide))
					travel *= lerpf(1.0, Vector2(along, across).length(), weight)
				var spin := fmod(wheel_spin.get(key,0.0) - travel/part.radius, TAU)
				wheel_spin[key] = spin
				orientation = Basis(Vector3.UP,steer)*Basis(Vector3.RIGHT,spin)
			"steering":
				orientation = Basis(vector(part.axis),game.wheel_turn())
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
