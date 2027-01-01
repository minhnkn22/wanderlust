extends RefCounted
## Shaders written for the full renderer, made to look the same in the simple one (Compatibility, WebGL 2).
##
## The full renderer hands a shader light: pictures and colours marked source_color are turned into it, and what the shader gives is taken as light. The simple one leaves that to the
## shader, so the same lines come out dark, hard and too colourful. adapt() turns what goes in and what comes out, and leaves the lines between as they are:
##
##     shader.code = Simple.adapt(code)      in a script that writes a shader; does nothing in the full renderer
##     godot --headless --path COPY --script res://addons/anka_world/display/simple_files.gd      for every shader file of a copy of a game that goes to the browser
##
## A shader that asks for OUTPUT_IS_SRGB takes care of itself and is left alone. So is one for flat drawing. A function that takes a picture is turned inside if all it is ever given are colours,
## and around each call otherwise; it must then hand back the colour alone.

const HELP := "#include \"res://addons/anka_world/display/simple.gdshaderinc\""
const READ := "\\b(?:texture|textureLod|textureGrad|textureProj|textureProjLod|textureProjGrad|texelFetch)\\s*\\(\\s*(%s)\\s*,"

const Grounding := preload("res://addons/anka_world/environment/grounding.gd")
static var _tints := {}
static var _needed := RenderingServer.get_current_rendering_method() == "gl_compatibility"

static func needed() -> bool:
	return _needed


## A number of one thing's own, for a shader that says `ANKA_OWN` where the full renderer has `instance uniform` (people/standing.gdshader). A browser keeps those numbers for 64 things
## in the whole world and no more, so there each thing gets a material of its own once it is told something.
static func tell(node: GeometryInstance3D, key: StringName, value: Variant) -> void:
	if not _needed:
		node.set_instance_shader_parameter(key, value)
		return
	var own := node.material_override as ShaderMaterial
	if not own: return
	if node.get_meta(&"own_look", 0) != own.get_instance_id():
		own = own.duplicate()
		node.material_override = own
		node.set_meta(&"own_look", own.get_instance_id())
	own.set_shader_parameter(key, value)


## All rows of a MultiMesh at once, as `many.buffer = rows`. The simple renderer has a mistake (Godot 4.7) with rows that bring numbers of their own and no colour: it leaves the bits of the
## first two numbers standing where the colour belongs, and what they mean as a colour can be tens of thousands. So there each row gets white as well. tests/anka_browser.gd looks for
## scripts that go around this.
static func pour(many: MultiMesh, rows: PackedFloat32Array) -> void:
	if _needed and many.use_custom_data and many.instance_count and many.transform_format == MultiMesh.TRANSFORM_3D and rows.size() == many.instance_count * 16:
		if not many.use_colors:
			var count := many.instance_count
			var shown := many.visible_instance_count
			many.instance_count = 0
			many.use_colors = true
			many.instance_count = count
			many.visible_instance_count = shown
		rows = whitened(rows)
	many.buffer = rows


## A standard material that takes its colour from the corners of a mesh. The simple renderer reads those numbers as a screen shows them, and they are light: poles, rails and all that is
## painted that way came out several times too dark. There this is a copy that reckons in light; the full renderer gets the material itself. Set everything else on it first.
static func tinted(material: BaseMaterial3D) -> Material:
	if not _needed or not material.vertex_color_use_as_albedo: return material
	var out := Grounding.convert(material, _tints, true)
	if out == null: push_warning("Too dark in the simple renderer: %s (%s)" % [material.resource_name, Grounding.obstacle(material, true)])
	return out if out else material


## A dark print that lets the ground through, such as the soft shade under a car. The simple renderer mixes it with what lies behind as a screen shows both, which made such a shade far too dark,
## too wide and as violet as the rounding in its picture. There this lets as much of the ground through as mixing light would, reckoned for ground of a common brightness. Any other material, and
## every one in the full renderer, comes back as it is.
static func shade(material: BaseMaterial3D) -> Material:
	if not _needed or material.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED or material.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA \
			or material.blend_mode != BaseMaterial3D.BLEND_MODE_MIX or material.albedo_texture == null or not dark(material.albedo_texture): return material
	if _shade == null:
		_shade = Shader.new()
		_shade.code = SHADE
	var out := ShaderMaterial.new()
	out.shader = _shade
	out.resource_name = material.resource_name
	out.render_priority = material.render_priority
	out.set_shader_parameter("print_", material.albedo_texture)
	out.set_shader_parameter("strength", material.albedo_color.a)
	return out


## Whether all that a picture shows is darker than a dark road.
static func dark(picture: Texture2D) -> bool:
	if picture.has_meta(&"dark"): return bool(picture.get_meta(&"dark"))
	var image := image_of(picture)
	if image == null: return false
	if image.is_compressed(): image.decompress()
	for y in 8:
		for x in 8:
			var c := image.get_pixel((2 * x + 1) * image.get_width() / 16, (2 * y + 1) * image.get_height() / 16)
			if c.a > 0.1 and c.srgb_to_linear().get_luminance() > 0.02: return false
	return true


## The image behind a texture. The simple renderer has to stop and ask the graphics card for it, so whoever has just made a texture out of an image may leave it there for a while:
## `texture.set_meta(&"image", image)`.
static func image_of(picture: Texture2D) -> Image:
	return picture.get_meta(&"image") if picture.has_meta(&"image") else picture.get_image()


static var _shade: Shader
const SHADE := """
shader_type spatial;
render_mode unshaded, depth_draw_never, cull_back, shadows_disabled;
#include "res://addons/anka_world/display/simple.gdshaderinc"
uniform sampler2D print_ : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float strength = 1.0;
// Dry road and pavement, as light.
const float GROUND = 0.13;
void fragment() {
	vec4 ink = texture(print_, UV);
	float over = mix(GROUND, dot(anka_to_light(ink.rgb), vec3(0.2126, 0.7152, 0.0722)), ink.a * strength);
	ALBEDO = vec3(0.0);
	ALPHA = 1.0 - anka_to_screen(vec3(over)).g / anka_to_screen(vec3(GROUND)).g;
}
"""


static func whitened(rows: PackedFloat32Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(rows.size() / 16 * 20)
	out.fill(1.0)
	var k := 0
	for i in range(0, rows.size(), 16):
		for n in 12: out[k + n] = rows[i + n]
		for n in 4: out[k + 16 + n] = rows[i + 12 + n]
		k += 20
	return out


static func told(node: GeometryInstance3D, key: StringName) -> Variant:
	return (node.material_override as ShaderMaterial).get_shader_parameter(key) if _needed else node.get_instance_shader_parameter(key)


static func adapt(code: String) -> String:
	return turned(code) if needed() else code


## What functions that take pictures are given, over all of these texts: name -> [true if a colour, for each call].
static func calls(texts: Array) -> Dictionary:
	var out := {}
	for text in texts:
		for f in _takers(text): out.get_or_add(f[0], [])
	for text: String in texts:
		var colours := _marked(text, true)
		for f in out:
			for found in _all("\\b%s\\s*\\(\\s*(\\w+)\\s*," % f, text):
				out[f].append(found.get_string(1) in colours)
	return out


static func turned(code: String, given := {}) -> String:
	if code.contains("OUTPUT_IS_SRGB") or code.contains(HELP): return code
	var kind := RegEx.create_from_string("shader_type\\s+(\\w+)\\s*;").search(code)
	if kind and not kind.get_string(1) in ["spatial", "sky"]: return code
	if given.is_empty(): given = calls([code])
	var before := code
	var pictures := _marked(code, true)
	# Functions first, while the names of what they take still tell the calls apart.
	for f in _takers(code):
		var asked: Array = given.get(f[0], [])
		if asked.is_empty() or asked.has(false): continue
		var span := _body(code, f[2])
		if span.x < 0: continue
		var inside := _around(code.substr(span.x, span.y - span.x), READ % f[1])
		code = code.substr(0, span.x) + inside + code.substr(span.y)
	for name in pictures:
		code = _around(code, READ % name)
		for f in given:
			if given[f].has(false) and given[f].has(true): code = _around(code, "\\b%s\\s*\\(\\s*(%s)\\s*," % [f, name])
	for name in _marked(code, false): code = _named(code, name)
	for f in [["fragment", ["ALBEDO", "EMISSION"]], ["sky", ["COLOR"]]]:
		if f[0] == "fragment" and kind and kind.get_string(1) == "sky": continue
		var head := RegEx.create_from_string("\\bvoid\\s+%s\\s*\\(\\s*\\)" % f[0]).search(code)
		if head == null: continue
		var span := _body(code, head.get_end())
		var body := code.substr(span.x, span.y - span.x)
		var out := ""
		for key in f[1]:
			if RegEx.create_from_string("\\b%s\\b" % key).search(body): out += " %s = anka_to_screen(%s);" % [key, key]
		if out.is_empty(): continue
		body = RegEx.create_from_string("\\breturn\\s*;").sub(body, "{%s return; }" % out, true)
		code = code.substr(0, span.x) + body + out + "\n" + code.substr(span.y)
	if code == before: return code
	# Behind the lines that must come first.
	var at := 0
	for pattern in ["shader_type\\s+\\w+\\s*;", "render_mode[^;]*;", "stencil_mode[^;]*;"]:
		for found in _all(pattern, code): at = maxi(at, found.get_end())
	# A render_mode may stand in one half of an #if, and the other half needs the functions as well.
	var open := _all("(?m)^[ \\t]*#if", code.substr(0, at)).size() - _all("(?m)^[ \\t]*#endif", code.substr(0, at)).size()
	for found in _all("(?m)^[ \\t]*#endif[^\\n]*", code):
		if open <= 0: break
		if found.get_start() < at: continue
		at = found.get_end()
		open -= 1
	return code.insert(at, "\n" + HELP + "\n")


# Uniforms marked source_color: pictures, or plain colours.
static func _marked(code: String, pictures: bool) -> Array:
	var out := []
	for found in _all("uniform\\s+(?:lowp\\s+|mediump\\s+|highp\\s+)?(\\w+)\\s+(\\w+)\\s*(?:\\[[^\\]]*\\])?\\s*:([^;=]*)", code):
		# A name may stand twice, in the two halves of an #if.
		if found.get_string(3).contains("source_color") and found.get_string(1).begins_with("sampler") == pictures and not found.get_string(2) in out: out.append(found.get_string(2))
	return out


# Functions whose first word is a picture: name, that word, where the head ends.
static func _takers(code: String) -> Array:
	var out := []
	for found in _all("\\b(?:void|float|vec[234]|\\w+)\\s+(\\w+)\\s*\\(\\s*sampler2D\\s+(\\w+)[^)]*\\)", code): out.append([found.get_string(1), found.get_string(2), found.get_end()])
	return out


static func _all(pattern: String, code: String) -> Array[RegExMatch]:
	return RegEx.create_from_string(pattern).search_all(code)


# From behind the first brace after this place to its closing one.
static func _body(code: String, from: int) -> Vector2i:
	var start := code.find("{", from)
	if start < 0: return Vector2i(-1, -1)
	var depth := 0
	for i in range(start, code.length()):
		if code[i] == "{": depth += 1
		elif code[i] == "}":
			depth -= 1
			if depth == 0: return Vector2i(start + 1, i)
	return Vector2i(-1, -1)


# Each call that fits, brackets and all, inside anka_to_light(). From the back, so that one inside another is whole when its turn comes.
static func _around(code: String, pattern: String) -> String:
	var found := _all(pattern, code)
	found.reverse()
	for one in found:
		var depth := 0
		var end := code.find("(", one.get_start())
		while end < code.length():
			if code[end] == "(": depth += 1
			elif code[end] == ")":
				depth -= 1
				if depth == 0: break
			end += 1
		code = code.substr(0, one.get_start()) + "anka_to_light(" + code.substr(one.get_start(), end + 1 - one.get_start()) + ")" + code.substr(end + 1)
	return code


# A colour by its name everywhere but where it is declared, in remarks and in the hands of a function that calls something of its own the same.
static func _named(code: String, name: String) -> String:
	var found := _all("(?<![\\w.])%s\\b(\\s*\\[[^\\]]*\\])?" % name, code)
	found.reverse()
	for one in found:
		var line := code.substr(code.rfind("\n", one.get_start()) + 1, one.get_start() - code.rfind("\n", one.get_start()) - 1)
		if line.contains("//") or RegEx.create_from_string("uniform\\b[^;]*$").search(line): continue
		code = code.substr(0, one.get_start()) + "anka_to_light(" + one.get_string() + ")" + code.substr(one.get_end())
	return code
