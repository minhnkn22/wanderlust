extends SubViewport
## Signs over shops as one picture, drawn once by the engine's own text: a row for each, eight times as wide as high. fronts.gd asks for it.
##
##   var boards := Boards.new()
##   add_child(boards)
##   var picture := await boards.draw([{"say": "CAFE", "under": "since 1998", "font": "lobster", "look": "box", "tones": ["7a1f1f", "fff4d6"]}, "BAKERY"], fonts)
##
## Whatever an entry does not say is chosen by its place in the list. The picture's alpha says how much of itself a spot shines at night: a box is lit from
## inside, letters shine alone, and a painted board only where a lamp reaches it.

const Threads := preload("../threads.gd")
const HIGH := 128
const WIDE := 1024
## Rows at the most: the picture is then 12,288 lines high, and graphics cards take 16,384. As many trades are in front.gdshaderinc.
const MOST := 96
## A board is rarely longer than this against its height, so writing keeps to the middle of its row.
const LONG := 4.6
const EDGE := 10
const LOOKS := ["box", "letters", "painted", "split", "banner"]
const TONES := [["a4161a", "fff3d9"], ["0b5d3b", "ffffff"], ["f2efe6", "b3161b"], ["123a6b", "ffe08a"], ["20201f", "f4c95d"], ["e9a917", "7a1010"], ["f6f4ee", "14532d"], ["6b2d5c", "fbe9f3"],
	["d9480f", "fff8ec"], ["0f4c5c", "f1faee"], ["ffffff", "1d3f8f"], ["3b2417", "ead7b7"], ["c2255c", "ffffff"], ["2b2d42", "edf2f4"]]


# What makes the sizes of a picture, and the thread that gets it ready.
static var _getting_ready := -1
static var _tools: Array[RID] = []


## Gets ready what draw() needs, on another thread: the first shader of a program takes 70 ms to read, and one that this computer has never seen a few hundred more.
## Whoever knows early that there will be names asks for it early. Else draw() does, and takes that much longer.
static func prepare() -> void:
	if _getting_ready >= 0 or RenderingServer.get_rendering_device() == null: return
	_getting_ready = Threads.loading(func() -> void:
		var card := RenderingServer.get_rendering_device()
		var source := RDShaderSource.new()
		source.source_compute = SIZES
		var code := card.shader_create_from_spirv(card.shader_compile_spirv_from_source(source))
		_tools.assign([code, card.compute_pipeline_create(code)]))


## Gives it back. Fronts do when they leave.
static func forget() -> void:
	if _getting_ready < 0: return
	Threads.finish(_getting_ready)
	_getting_ready = -1
	# The pipeline goes with its shader.
	if _tools: RenderingServer.get_rendering_device().free_rid(_tools[0])
	_tools.clear()


static func fonts(folder: String) -> Dictionary:
	var out := {}
	if not DirAccess.dir_exists_absolute(folder): return out
	for file in DirAccess.get_files_at(folder):
		var part := file.split(".")
		if part.size() != 3 or part[2] != "bin": continue
		var one := FontFile.new()
		one.data = FileAccess.get_file_as_bytes(folder.path_join(file))
		one.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		if not out.has(part[0]): out[part[0]] = {}
		out[part[0]][part[1]] = one
	for name in out:
		var row: Dictionary = out[name]
		# The part with the whole letters of Vietnamese comes first. Asked before it, the plain part sets such a letter together from a loose mark, on top of the other one.
		var first: FontFile = row.get("vietnamese", row.get("latin", row.values()[0]))
		var rest: Array[Font] = []
		for part in row:
			if row[part] != first: rest.append(row[part])
		first.fallbacks = rest
		out[name] = first
	return out


## What an entry becomes once every blank is filled in.
static func filled(entry: Variant, i: int, faces: Array, colours := TONES) -> Dictionary:
	var out: Dictionary = {"say": str(entry)} if entry is String else entry.duplicate()
	var dice := RandomNumberGenerator.new()
	dice.seed = hash([out.get("say", ""), i])
	if not out.has("look"): out.look = LOOKS[dice.randi() % LOOKS.size()]
	if not out.has("tones"): out.tones = colours[dice.randi() % colours.size()]
	if not out.has("font") and faces: out.font = faces[dice.randi() % faces.size()]
	return out


## Names that are set in one frame. Where each of their letters goes is known then and the letters are cut: see _plan().
const AT_ONCE := 2
## Letters of names are cut in these sizes and drawn smaller. A size of its own for each of ninety names took 430 MB on the card. A font's textures are as wide as eight letters, rounded
## up to a power of two, and these fill them.
const CUT := [16, 32, 64, 96]
## So many times the picture is halved. A board is then one line high, and in smaller ones it would run into its neighbours.
const SMALLER := 7
# Puts how the boards of one strip look and how much they shine together, or halves the size before.
const SIZES := """#version 450
layout(local_size_x = 8, local_size_y = 8) in;
layout(set = 0, binding = 0) uniform sampler2D looks;
layout(set = 0, binding = 1) uniform sampler2D shines;
layout(set = 0, binding = 2, rgba8) uniform restrict writeonly image2D made;
layout(push_constant, std430) uniform Said { ivec2 strip; ivec2 whole; int start; int first; ivec2 none; } said;
void main() {
	ivec2 at = ivec2(gl_GlobalInvocationID.xy);
	if (any(greaterThanEqual(at, said.strip))) return;
	ivec2 there = at + ivec2(0, said.start);
	if (there.y >= said.whole.y) return;
	vec4 one;
	if (said.first == 1) one = vec4(texelFetch(looks, at, 0).rgb, texelFetch(shines, at, 0).r);
	else one = textureLod(looks, (vec2(there) + 0.5) / vec2(said.whole), 0.0);
	imageStore(made, there, one);
}"""

var tones: Array = TONES
# Between these two heights the ink of a board has to stay; menus have no such border.
var _room := Vector2(-INF, INF)
var _task := -1
## Through main memory, as where there is no RenderingDevice.
var by_hand := RenderingServer.get_rendering_device() == null
# Each has textures of its letters in every size that they were cut in.
var _faces := {}
var _drawing := false
var _leave := false
# The second sheet, where the same pieces are as bright as they shine. Menus have none.
var _shines: SubViewport
# Whether boards are laid out, whose letters come in the sizes of CUT, or menus.
var _shared := false
# What the two sheets get, in this order: [Rect2, colour, how much it shines] for a plain patch, or what _word() wants.
var _list: Array[Array] = []


## The names are set a few in a frame, on two sheets: how the boards look, and how much each spot of them shines. The sheets are as large as those few, and move on along the list one
## frame behind, so that no frame has much to do. With Forward+ and Mobile all of it stays on the card: nothing is asked back and nothing is handed over, which for a long list made pictures
## of a tenth of a second. Keep this node as long as the picture: its two small sheets, and the letters that its fonts have cut, are given back at the price of a wait for the card: see let_go(). Without a RenderingDevice, as in a browser, it goes through main memory.
func draw(rows: Array, faces: Dictionary) -> Texture2D:
	_faces = faces
	_drawing = true
	var large := Vector2i(WIDE, HIGH * rows.size())
	var out := open(rows.size())
	var strip := HIGH * AT_ONCE
	# What stands where, and every letter in every size: a third of a second for ninety names, on another thread. Cut in the frames that set them, two names made a picture up to 20 ms longer, and
	# each new letter sent its whole sheet to the card once more.
	_shared = true
	var plans: Array[Array] = []
	_task = Threads.loading(func() -> void:
		for i: int in rows.size():
			_list = []
			_board(filled(rows[i], i, faces.keys(), tones), i * HIGH, faces)
			plans.append(_list))
	size = Vector2i(WIDE, strip)
	disable_3d = true
	render_target_update_mode = UPDATE_DISABLED
	_shines = SubViewport.new()
	_shines.size = size
	_shines.disable_3d = true
	_shines.render_target_update_mode = UPDATE_DISABLED
	add_child(_shines)
	_put([Rect2(0, 0, WIDE, large.y + strip), Color.BLACK, 0.0])
	var card := not by_hand
	var pictures: Array[Image] = []
	while card and (_getting_ready < 0 or not WorkerThreadPool.is_task_completed(_getting_ready)):
		prepare()
		await get_tree().process_frame
	while _task >= 0 and not WorkerThreadPool.is_task_completed(_task): await get_tree().process_frame
	_wait()
	# What this frame sets, and what the one before did.
	var ahead: Array[Node] = []
	for start in range(0, large.y + strip, strip):
		var done := ahead
		var had := [get_child_count(), _shines.get_child_count()]
		for i in range(start / HIGH, mini(start / HIGH + AT_ONCE, rows.size())):
			for one: Array in plans[i]: _put(one)
		ahead = get_children().slice(had[0]) + _shines.get_children().slice(had[1])
		if start:
			# What was set a frame ago is on the canvas by now, whoever asks for this picture.
			for one: SubViewport in [self, _shines]:
				one.canvas_transform = Transform2D(0.0, Vector2(0, strip - start))
				one.render_target_update_mode = UPDATE_ONCE
			await RenderingServer.frame_post_draw
			if card: RenderingServer.call_on_render_thread(_take.bind(get_texture().get_rid(), _shines.get_texture().get_rid(), start - strip, large))
			else: for one: SubViewport in [self, _shines]: pictures.append(one.get_texture().get_image())
			for one in done: one.queue_free()
		await get_tree().process_frame
	_drawing = false
	if _leave: _faces = {}
	return out if card else await _by_hand(pictures, large)


## Gives the letters back, 70 MB for ninety names, or as soon as all are drawn. On Metal one picture then waits for the card, so the time for it is a cut to somewhere else.
func let_go() -> void:
	_leave = true
	if not _drawing: _faces = {}


## The picture for so many names before anything is on it, and draw() then fills this one. Whoever hangs it early changes no texture later: a material that gets another one waits for
## the card on Metal, as below. Nothing comes back where it goes through main memory.
func open(rows: int) -> Texture2D:
	if by_hand or _picture: return _picture
	_lay_out(Vector2i(WIDE, HIGH * rows))
	_picture = OnCard.new()
	_picture.parts = _sizes
	_picture.texture_rd_rid = _sizes[0]
	return _picture


var _picture: OnCard
# The picture, a view of each of its sizes, how they are read, and what binds them for each step.
# None of it is given back while the game goes on: on Metal that waits for the card, and one picture took 45 ms longer. It goes with the picture.
var _sizes: Array[RID] = []


func _lay_out(large: Vector2i) -> void:
	var card := RenderingServer.get_rendering_device()
	var how := RDTextureFormat.new()
	how.width = large.x
	how.height = large.y
	how.mipmaps = SMALLER + 1
	how.format = RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM
	how.usage_bits = RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT | RenderingDevice.TEXTURE_USAGE_STORAGE_BIT | RenderingDevice.TEXTURE_USAGE_CAN_COPY_FROM_BIT
	# Shaders read colours of it as they look.
	for format in [RenderingDevice.DATA_FORMAT_R8G8B8A8_UNORM, RenderingDevice.DATA_FORMAT_R8G8B8A8_SRGB]: how.add_shareable_format(format)
	var smooth := RDSamplerState.new()
	smooth.min_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	smooth.mag_filter = RenderingDevice.SAMPLER_FILTER_LINEAR
	_sizes.append(card.texture_create(how, RDTextureView.new()))
	for k in SMALLER + 1: _sizes.append(card.texture_create_shared_from_slice(RDTextureView.new(), _sizes[0], 0, k))
	_sizes.append(card.sampler_create(smooth))


# One strip into the picture, and each smaller size of it from the one before.
func _take(looks: RID, shines: RID, start: int, large: Vector2i) -> void:
	var card := RenderingServer.get_rendering_device()
	var shine := RenderingServer.texture_get_rd_texture(shines)
	var from := RenderingServer.texture_get_rd_texture(looks)
	for k in SMALLER + 1:
		if start: break
		var parts: Array[RDUniform] = []
		for i in 3:
			var one := RDUniform.new()
			one.binding = i
			one.uniform_type = RenderingDevice.UNIFORM_TYPE_IMAGE if i == 2 else RenderingDevice.UNIFORM_TYPE_SAMPLER_WITH_TEXTURE
			if i < 2: one.add_id(_sizes[SMALLER + 2])
			one.add_id([from, shine, _sizes[k + 1]][i])
			parts.append(one)
		_sizes.append(card.uniform_set_create(parts, _tools[0], 0))
		from = _sizes[k + 1]
	for k in SMALLER + 1:
		var strip := Vector2i(large.x >> k, (HIGH * AT_ONCE) >> k)
		var list := card.compute_list_begin()
		card.compute_list_bind_compute_pipeline(list, _tools[1])
		card.compute_list_bind_uniform_set(list, _sizes[SMALLER + 3 + k], 0)
		card.compute_list_set_push_constant(list, PackedInt32Array([strip.x, strip.y, large.x >> k, large.y >> k, start >> k, int(k == 0), 0, 0]).to_byte_array(), 32)
		card.compute_list_dispatch(list, ceili(strip.x / 8.0), ceili(strip.y / 8.0), 1)
		card.compute_list_end()


## A picture that never was in main memory. Whoever forgets it frees the card of it as well.
class OnCard extends Texture2DRD:
	var parts: Array[RID] = []

	func _notification(what: int) -> void:
		if what != NOTIFICATION_PREDELETE or not parts: return
		texture_rd_rid = RID()
		RenderingServer.call_on_render_thread(free_all.bind(parts))

	# What binds the sheets has gone already if they have. On the thread that draws.
	static func free_all(of: Array[RID]) -> void:
		var card := RenderingServer.get_rendering_device()
		for i in range(of.size() - 1, -1, -1): if i < SMALLER + 3 or card.uniform_set_is_valid(of[i]): card.free_rid(of[i])


func _by_hand(pictures: Array[Image], large: Vector2i) -> ImageTexture:
	# Twelve million spots and 60 MB for the longest list, so the game goes on meanwhile.
	var out: Array[ImageTexture] = [null]
	_task = WorkerThreadPool.add_task(func() -> void:
		var whole: Array[Image] = []
		for k in 2:
			whole.append(Image.create_empty(large.x, large.y, false, pictures[k].get_format()))
			for i in range(k, pictures.size(), 2): whole[k].blit_rect(pictures[i], Rect2i(Vector2i.ZERO, pictures[i].get_size()), Vector2i(0, i / 2 * pictures[i].get_height()))
		out[0] = _shining(whole[0], whole[1]))
	while _task >= 0 and not WorkerThreadPool.is_task_completed(_task): await RenderingServer.frame_post_draw
	_wait()
	return out[0]


# How a board looks, and in its alpha how much each spot of it shines.
static func _shining(looks: Image, shines: Image) -> ImageTexture:
	looks.convert(Image.FORMAT_RGBA8)
	shines.convert(Image.FORMAT_R8)
	var data := looks.get_data()
	var shine := shines.get_data()
	for i: int in shine.size(): data[i * 4 + 3] = shine[i]
	var whole := Image.create_from_data(looks.get_width(), looks.get_height(), false, Image.FORMAT_RGBA8, data)
	whole.generate_mipmaps()
	return ImageTexture.create_from_image(whole)


func _wait() -> void:
	if _task >= 0: Threads.finish(_task)
	_task = -1


func _exit_tree() -> void:
	_wait()


## Menus and price lists, upright, below each other: {"title": "Menu", "lines": [["Coffee", "2.50"], ...], "tones": [ground, ink], "font": name}.
func menus(rows: Array, faces: Dictionary) -> ImageTexture:
	var tall := 480
	size = Vector2i(308, tall * rows.size())
	disable_3d = true
	render_target_update_mode = UPDATE_ALWAYS
	_room = Vector2(-INF, INF)
	_shared = false
	_list = []
	var plain: Font = faces.get("be-vietnam-pro")
	for i in rows.size():
		var row: Dictionary = rows[i]
		var tones: Array = row.get("tones", [["26302a", "f3efe2"], ["f5f0e1", "8a1f17"], ["fbfaf5", "1d3f63"], ["7a1712", "ffe7a3"]][i % 4])
		var ink := Color(tones[1])
		_patch(Rect2(0, i * tall, 308, tall), Color(tones[0]))
		_write(row.title, Rect2(20, i * tall + 14, 268, 62), faces.get(row.get("font", faces.keys()[(i * 3 + 2) % faces.size()] if faces else "")), ink, 0.0)
		_patch(Rect2(20, i * tall + 82, 268, 3), ink)
		var step := minf(56.0, 380.0 / maxf(row.lines.size(), 1.0))
		for k in row.lines.size():
			var y: float = i * tall + 94 + k * step
			_write(row.lines[k][0], Rect2(20, y, 178, step * 0.8), plain, ink, 0.0, Color(0, 0, 0, 0), HORIZONTAL_ALIGNMENT_LEFT)
			_write(row.lines[k][1], Rect2(204, y, 84, step * 0.8), plain, ink, 0.0, Color(0, 0, 0, 0), HORIZONTAL_ALIGNMENT_RIGHT)
	for one: Array in _list: _put(one)
	for k in 2: await RenderingServer.frame_post_draw
	render_target_update_mode = UPDATE_DISABLED
	var image := get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	image.generate_mipmaps()
	return ImageTexture.create_from_image(image)


func _patch(at: Rect2, tone: Color, shines := 0.0) -> void: _list.append([at, tone, shines])


# Finds the place and the size of a line, and cuts its letters. Runs on any thread, and leaves all that stands in the tree alone.
func _write(text: String, at: Rect2, face: Font, tone: Color, shines: float, edge := Color(0, 0, 0, 0), side := HORIZONTAL_ALIGNMENT_CENTER) -> void:
	if text == "": return
	var own := face != null
	if not own: face = ThemeDB.fallback_font
	var tall := int(at.size.y * 0.86)
	var wide := face.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, _cut(tall)).x * tall / _cut(tall)
	var high := maxi(8, int(tall * minf(1.0, at.size.x / maxf(wide, 1.0))))
	# A mark on a mark or a dot below can leave the row, and the next row covers it. Such writing is moved, and made smaller only if it is higher than the row.
	var room := _room + Vector2(EDGE, -EDGE) * (0.5 if edge.a > 0.0 else 0.0)
	# Each width of an edge is a size of its own too, so there is one for each cut, and it grows and shrinks a little with the letters.
	var border := 0 if edge.a <= 0.0 else EDGE + 2 if _shared else EDGE
	var ink := _ink(text, face, high, _cut(high), border)
	while ink.y - ink.x > room.y - room.x and high > 8:
		high = mini(high - 1, int(high * (room.y - room.x) / (ink.y - ink.x)))
		ink = _ink(text, face, high, _cut(high), border)
	var cut := _cut(high)
	var less := float(high) / cut
	ink += Vector2.ONE * (at.position.y + maxf(0.0, at.size.y - face.get_height(cut) * less) * 0.5)
	var place := at.position + Vector2(0.0, clampf(0.0, room.x - ink.x, maxf(room.x - ink.x, room.y - ink.y)))
	_list.append([text, face if own else null, cut, less, place, at.size, tone, shines, edge, border, side])


# Puts a piece of the list on the sheets.
func _put(one: Array) -> void:
	var made: Control = _word(one) if one[0] is String else ColorRect.new()
	if one[0] is Rect2:
		made.position = one[0].position
		made.size = one[0].size
		made.color = one[1]
	add_child(made)
	if not _shines: return
	var shines: float = one[2] if one[0] is Rect2 else one[7]
	made = made.duplicate()
	if made is ColorRect: made.color = Color(shines, shines, shines)
	else: for of in ["font_color", "font_outline_color"]: if made.has_theme_color_override(of): made.add_theme_color_override(of, Color(shines, shines, shines))
	_shines.add_child(made)


func _word(said: Array) -> Label:
	var one := Label.new()
	one.text = said[0]
	if said[1]: one.add_theme_font_override("font", said[1])
	one.add_theme_font_size_override("font_size", said[2])
	one.add_theme_color_override("font_color", said[6])
	if said[9]:
		one.add_theme_constant_override("outline_size", said[9])
		one.add_theme_color_override("font_outline_color", said[8])
	one.horizontal_alignment = said[10]
	one.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	one.position = said[4]
	one.size = said[5] / said[3]
	one.scale = Vector2.ONE * said[3]
	return one


# The size that letters so high are cut in. Menus are few, and each of their lines has its own.
func _cut(high: int) -> int:
	if not _shared: return high
	for step: int in CUT: if step >= high: return step
	return CUT[-1]


# The highest and the lowest spot of a line's ink, from the top of the line. What a face says of its own height does not hold for marks.
# Asking how large a letter is cuts it, and with a `border` its edge is cut here as well. Small letters come in four forms, each a quarter of a point further on, of which the line picks one where it stands.
static func _ink(text: String, face: Font, high: int, cut: int, border := 0) -> Vector2:
	var line := TextLine.new()
	line.add_string(text, face, cut)
	var server := TextServerManager.get_primary_interface()
	var out := Vector2(INF, -INF)
	for one in server.shaped_text_get_glyphs(line.get_rid()):
		if not one.font_rid.is_valid(): continue
		for k: int in 4 if cut <= TextServer.SUBPIXEL_POSITIONING_ONE_HALF_MAX_SIZE else 1:
			for edge: int in [0, border] if border else [0]: server.font_render_glyph(one.font_rid, Vector2i(one.font_size, edge), int(one.index) & 0xffffff | k << 27)
		var tall: float = server.font_get_glyph_size(one.font_rid, Vector2i(one.font_size, 0), one.index).y
		if tall <= 0.0: continue
		var top: float = one.offset.y + server.font_get_glyph_offset(one.font_rid, Vector2i(one.font_size, 0), one.index).y
		out = Vector2(minf(out.x, top), maxf(out.y, top + tall))
	return (out + Vector2.ONE * line.get_line_ascent()) * high / cut if out.x < out.y else Vector2.ZERO


func _board(row: Dictionary, y: float, faces: Dictionary) -> void:
	var ground := Color(row.tones[0])
	var ink := Color(row.tones[1])
	var face: Font = faces.get(row.get("font", ""))
	var half := HIGH * LONG * 0.5
	var middle := Rect2(WIDE * 0.5 - half + 14, y + 8, half * 2 - 28, HIGH - 16)
	var under: String = row.get("under", "")
	var main := Rect2(middle.position, Vector2(middle.size.x, middle.size.y * (0.68 if under else 1.0)))
	var small := Rect2(middle.position + Vector2(0, middle.size.y * 0.69), Vector2(middle.size.x, middle.size.y * 0.29))
	var plain: Font = faces.get("be-vietnam-pro")
	# The wall shows a row from the fourth line to the fourth from the end (front.gdshaderinc), and a painted board has a stripe above and below.
	_room = Vector2(y, y + HIGH) + Vector2(1, -1) * (10.0 if row.look == "painted" else 4.0)
	match row.look:
		"box":
			_patch(Rect2(0, y, WIDE, HIGH), ground, 0.55)
			_patch(Rect2(0, y, WIDE, 5), ground.darkened(0.45), 0.1)
			_patch(Rect2(0, y + HIGH - 5, WIDE, 5), ground.darkened(0.45), 0.1)
			_write(row.say, main, face, ink, 1.0)
			_write(under, small, plain, ink, 0.9)
		"letters":
			_patch(Rect2(0, y, WIDE, HIGH), ground, 0.03)
			_write(row.say, main, face, ink, 1.0, ground.darkened(0.5))
			_write(under, small, plain, ink.darkened(0.15), 0.25)
		"painted":
			_patch(Rect2(0, y, WIDE, HIGH), ground, 0.0)
			_patch(Rect2(0, y + 5, WIDE, 4), ink, 0.0)
			_patch(Rect2(0, y + HIGH - 9, WIDE, 4), ink, 0.0)
			_write(row.say, main, face, ink, 0.0)
			_write(under, small, plain, ink, 0.0)
		"split":
			var wide := HIGH * 0.95
			_patch(Rect2(0, y, WIDE, HIGH), ground, 0.4)
			_patch(Rect2(0, y, WIDE * 0.5 - half + wide, HIGH), ink, 0.55)
			_write(str(row.say).left(1), Rect2(WIDE * 0.5 - half, y + 4, wide, HIGH - 8), face, ground, 0.8)
			_write(row.say, Rect2(main.position + Vector2(wide, 0), main.size - Vector2(wide, 0)), face, ink, 0.9)
			_write(under, Rect2(small.position + Vector2(wide, 0), small.size - Vector2(wide, 0)), plain, ink, 0.7)
		_:
			_patch(Rect2(0, y, WIDE, HIGH), ground, 0.02)
			_patch(Rect2(0, y + HIGH * 0.72, WIDE, HIGH * 0.28), ink, 0.02)
			_write(row.say, Rect2(middle.position - Vector2(0, 4), Vector2(middle.size.x, HIGH * 0.68)), face, ink, 0.02, ground.darkened(0.35))
			_write(under, Rect2(Vector2(middle.position.x, y + HIGH * 0.74), Vector2(middle.size.x, HIGH * 0.24)), plain, ground, 0.02)
