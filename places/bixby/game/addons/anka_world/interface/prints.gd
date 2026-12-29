extends RefCounted
## A local album beside a save. The oldest loose picture makes room first.
## A nonempty stamp marks a unique picture which is never evicted.
## pages has captions in chronological order. Only image(i) decodes a picture.

const Keep := preload("keep.gd")
const BYTES := 96 * 1024
const CAPACITY := 32
const FIELDS := ["title", "caption", "stamp", "date", "clock"]

var pages: Array[Dictionary] = []
var _free: Array[String] = []
var _keep: Keep
var _serial := 0


func _init(prefix: String, capacity := CAPACITY) -> void:
	_keep = Keep.new(prefix + ".prints")
	for i in capacity:
		var slot := str(i)
		if not _keep.has(slot):
			_free.append(slot)
			continue
		# A file from a different version may be much larger. Leave it alone.
		if not _fits(slot): continue
		var row := _keep.read(slot)
		if not _valid(row): continue
		_serial = maxi(_serial, row.serial)
		row.erase("jpg")
		row.slot = slot
		pages.append(row)
	pages.sort_custom(func(a, b): return a.serial < b.serial)


func _fits(slot: String) -> bool:
	for name in [_keep.file(slot), _keep.file(slot) + ".old"]:
		if not FileAccess.file_exists(name): continue
		var file := FileAccess.open(name, FileAccess.READ)
		if not file or file.get_length() > BYTES + 8192: return false
	return true


static func _valid(row: Dictionary) -> bool:
	if not row.get("serial") is int or not row.get("jpg") is PackedByteArray: return false
	if row.jpg.is_empty() or row.jpg.size() > BYTES: return false
	for field in FIELDS:
		if not row.get(field) is String: return false
	return true


func has(stamp: String) -> bool:
	if stamp == "": return false
	for row in pages:
		if row.stamp == stamp: return true
	return false


## details may have title, caption, stamp, date and clock, all strings.
## False if already stamped, out of room, or no intact picture could be saved.
func add(source: Image, details: Dictionary) -> bool:
	if not source or source.is_empty(): return false
	var row := {"serial": _serial + 1}
	for key in FIELDS: row[key] = str(details.get(key, "")).left(240)
	if has(row.stamp): return false
	var slot := ""
	var replace := -1
	if _free.is_empty():
		for i in pages.size():
			if pages[i].stamp == "":
				replace = i
				slot = pages[i].slot
				break
		if replace == -1: return false
	else:
		slot = _free.front()
	# Bound both decoded dimensions and the compressed file, even for foliage
	# or grain that compresses poorly. Preserve the original aspect ratio.
	var picture := source.duplicate() as Image
	var scale := minf(1.0, minf(960.0 / picture.get_width(), 540.0 / picture.get_height()))
	if scale < 1.0: _resize(picture, scale)
	picture.convert(Image.FORMAT_RGB8)
	var jpg := picture.save_jpg_to_buffer(0.82)
	while jpg.size() > BYTES:
		_resize(picture, 0.75)
		jpg = picture.save_jpg_to_buffer(0.78)
	if jpg.is_empty() or not _fits(slot) or not _keep.write(slot, row.merged({"jpg": jpg})): return false
	if replace >= 0: pages.remove_at(replace)
	else: _free.pop_front()
	row.slot = slot
	pages.append(row)
	_serial += 1
	return true


static func _resize(picture: Image, scale: float) -> void:
	picture.resize(maxi(1, roundi(picture.get_width() * scale)), maxi(1, roundi(picture.get_height() * scale)), Image.INTERPOLATE_BILINEAR)


func image(index: int) -> Image:
	if index < 0 or index >= pages.size(): return null
	var page := pages[index]
	if not _fits(page.slot): return null
	var row := _keep.read(page.slot)
	if not _valid(row) or page.serial != row.serial: return null
	var picture := Image.new()
	return picture if picture.load_jpg_from_buffer(row.jpg) == OK else null
