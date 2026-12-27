extends RefCounted
## Several repeating pictures drawn from one place at the graphics card.
##
## A browser and the simple renderer give a shader sixteen pictures, and the sun's shadow, the sky and the lamps take some of them. A ground of sand, rock, grass and path wants more.
## lean() puts pictures of a material into one layered picture and rewrites its shader to read them there. The lines that read them stay as they are written in the shader:
##
##     Stack.lean(ground, ["stone", "grass", "path"], ["sandNormal", "shellNormal"])
##
## The first list holds colours, the second directions and other numbers. Call it once the pictures are set. They must repeat, be read with texture(), textureLod() or textureGrad(), and
## not be handed to a function. All layers get the size of the largest, or `most` if that is less. What stands in a file the shader includes stays outside.

const Simple := preload("simple.gd")


static func lean(material: ShaderMaterial, colours: Array, plain := [], most := 1024) -> bool:
	var code := material.shader.code
	var layers := {}
	for list in [colours, plain]:
		var name := "anka_stack_colour" if list == colours else "anka_stack_plain"
		if list.is_empty(): continue
		var made := layered(list.map(func(key): return material.get_shader_parameter(key)), most)
		if made == null: return false
		var first := true
		for i in list.size():
			var line := RegEx.create_from_string("uniform\\s+(?:lowp |mediump |highp )?sampler2D\\s+%s\\s*(:[^;]*)?;" % list[i]).search(code)
			if line == null: return false
			var hints := line.get_string(1)
			code = code.replace(line.get_string(), "uniform sampler2DArray %s %s;" % [name, hints] if first else "")
			first = false
			code = moved(code, list[i], name, i)
		layers[name] = made
	var shader := Shader.new()
	shader.code = code
	material.shader = shader
	for key in colours + plain: material.set_shader_parameter(key, null)
	for name in layers: material.set_shader_parameter(name, layers[name])
	return true


## Reads of one picture, turned into reads of a layer.
static func moved(code: String, from: String, to: String, layer: int) -> String:
	var read := RegEx.create_from_string("\\btexture(?:Lod|Grad)?\\s*\\(\\s*(%s)\\s*," % from)
	var at := 0
	while true:
		var found := read.search(code, at)
		if found == null: return code
		# The place in the picture ends at the next comma or bracket of the same depth.
		var end := found.get_end()
		var depth := 0
		while end < code.length():
			var c := code[end]
			if c == "(" or c == "[": depth += 1
			elif c == ")" or c == "]":
				if depth == 0: break
				depth -= 1
			elif c == "," and depth == 0: break
			end += 1
		var place := code.substr(found.get_end(), end - found.get_end())
		# A place may read the same picture again, so go on inside it.
		var head := code.substr(0, found.get_start(1)) + to + ", vec3("
		code = head + place + ", %d.0)" % layer + code.substr(end)
		at = head.length()
	return code


static func layered(pictures: Array, most: int) -> Texture2DArray:
	var images: Array[Image] = []
	var side := Vector2i.ZERO
	var kind := Image.FORMAT_RGB8
	for picture in pictures:
		if picture == null: return null
		var image := Simple.image_of(picture)
		if image == null: return null
		image = image.duplicate()
		if image.is_compressed(): image.decompress()
		if image.detect_alpha() != Image.ALPHA_NONE: kind = Image.FORMAT_RGBA8
		side = side.max(image.get_size())
		images.append(image)
	side = side.min(Vector2i(most, most))
	for image in images:
		image.clear_mipmaps()
		image.convert(kind)
		if image.get_size() != side: image.resize(side.x, side.y, Image.INTERPOLATE_LANCZOS)
		image.generate_mipmaps()
	var out := Texture2DArray.new()
	return out if out.create_from_images(images) == OK else null
