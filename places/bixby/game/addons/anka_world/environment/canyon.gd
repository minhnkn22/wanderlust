extends Node
## Narrow-street canyon shade and sunlit opposite-wall bounce light for materials
## that include `environment/field.gdshaderinc`.
##
## Built once at startup from a town's precomputed height map (`environment/still.gd`),
## with zero runtime shader text replacement and no global shader parameters:
##
##   var canyon := Canyon.new()
##   add_child(canyon)
##   canyon.setup(still)
##   canyon.bind(fronts.materials() + paving.materials())
##   canyon.light(rig)       # after each lighting update

## Default share of sky light returned by occluding opposite walls (vs 0.4 in plain Still).
const DEFAULT_THROWS := 0.2
## Default sunlit opposite-wall bounce factor (wall reflectance * unshaded fraction).
const DEFAULT_PAINT := 0.16
const DEFAULT_SIZE := Vector2i(2048, 1024)

## Toggle narrow-street shade and opposite-wall bounce on/off at run time.
var on := true
var throws := DEFAULT_THROWS
var paint := DEFAULT_PAINT
var size := DEFAULT_SIZE
## Current uniform values pushed to bound materials (read by tests).
var shade := Vector4(0.0, 0.4, 0.0, 0.0)
var thrown := Vector3.ZERO

var _view: SubViewport
var _texture: Texture2D
var _bound: Array[WeakRef] = []


## Build the directional canyon map from an `environment/still.gd` instance.
func setup(still: RefCounted) -> bool:
	if still == null or still.map == null or still.frame.z <= 0.0:
		return false
	return setup_map(still.map, 1.0 / still.frame.z)


## Build the directional canyon map from any height-map texture (blue = height over ground in metres)
## and its total world span in metres.
func setup_map(height_map: Texture2D, metres: float) -> bool:
	if height_map == null or metres <= 0.0:
		return false
	if _view != null:
		_view.queue_free()
		_view = null
		_texture = null
	# Compatibility omits anka_canyon_map to keep fronts/cell and fronts/shell within the 11-sampler cap.
	if DisplayServer.get_name() != "headless" and RenderingServer.get_current_rendering_method() != "gl_compatibility":
		_view = SubViewport.new()
		_view.size = size
		_view.disable_3d = true
		_view.use_hdr_2d = true
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE
		var look := ShaderMaterial.new()
		look.shader = preload("canyon.gdshader")
		look.set_shader_parameter("heights", height_map)
		look.set_shader_parameter("metres", metres)
		var sheet := ColorRect.new()
		sheet.size = size
		sheet.material = look
		_view.add_child(sheet)
		add_child(_view)
		_texture = _view.get_texture()
	for mat in _live():
		_apply(mat)
	return true


## Generated canyon map texture (null in headless mode or Compatibility).
func texture() -> Texture2D:
	return _texture


## Bind an array of ShaderMaterials (or materials returned by fronts/paving/planting) to receive canyon shade and bounce.
func bind(materials: Array) -> void:
	for mat in materials:
		if mat is ShaderMaterial:
			bind_material(mat)


## Bind one ShaderMaterial; kept as a weak reference so evicted materials are freed cleanly.
func bind_material(mat: ShaderMaterial) -> void:
	if mat == null:
		return
	var found := false
	var count := 0
	for ref in _bound:
		var live = ref.get_ref()
		if live == null:
			continue
		if live == mat:
			found = true
		_bound[count] = ref
		count += 1
	_bound.resize(count)
	if not found:
		_bound.append(weakref(mat))
	_apply(mat)


## Update canyon shade and bounced sunlight from a `lighting/light_rig.gd`.
func light(rig) -> void:
	if rig == null:
		return
	update_light(rig.day, rig.sun_direction, rig.sun_light())


## Update canyon shade and bounced sunlight directly.
func update_light(day: float, sun_direction: Vector3, sun_light: Vector3) -> void:
	var up := smoothstep(0.25, 0.9, day) if on else 0.0
	shade = Vector4(up, throws, sun_direction.x, sun_direction.z)
	thrown = sun_light * paint * up
	for mat in _live():
		mat.set_shader_parameter("anka_canyon_shade", shade)
		mat.set_shader_parameter("anka_canyon_thrown", thrown)


func _live() -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	for ref in _bound:
		var mat = ref.get_ref()
		if mat != null:
			out.append(mat)
	return out


func _apply(mat: ShaderMaterial) -> void:
	if _texture != null:
		mat.set_shader_parameter("anka_canyon_map", _texture)
	mat.set_shader_parameter("anka_canyon_shade", shade)
	mat.set_shader_parameter("anka_canyon_thrown", thrown)
