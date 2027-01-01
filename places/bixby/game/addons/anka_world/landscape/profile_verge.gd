extends RefCounted
## A ground-cover observation is a patch, not an individual tree. Regional
## recipes estimate species and size within it. Only accepted roots are stored.
const CELL := 48.
const PATCH := 384.
const STRIDE := 8
const Terrain := preload("profile_terrain.gd")

var patches := {}
var _names := []
var _pinned := {}
var _kinds := {}
var _cells := {}
var _bounds := Rect2()


func _init(settings: Dictionary) -> void:
	var kinds: Array = settings.get("kinds",[])
	_names = kinds
	var cover: Dictionary = settings.get("cover",{})
	for code: String in cover:
		if code.length() != 1: continue
		var rule: Dictionary = cover[code]
		var use: Array = rule.get("pick",[rule.get("kind","")])
		var which := PackedInt32Array()
		for name: String in use:
			var kind := kinds.find(name)
			if kind >= 0: which.append(kind)
		if which.is_empty(): continue
		var h: Array = rule.get("height",[1.,1.])
		var w: Array = rule.get("breadth",[1.,1.])
		if h.size() != 2 or w.size() != 2 or minf(h[0],w[0]) <= 0. or h[1] < h[0] or w[1] < w[0]: continue
		_kinds[code.unicode_at(0)] = {"use":which,"h":Vector2(h[0],h[1]),"w":Vector2(w[0],w[1]),
				"green":rule.get("green",false),"clearance":maxf(0.,rule.get("clearance",1.5)),
				"scatter":maxf(0.,rule.get("scatter",0.)),
				"rate":clampf(rule.get("rate",1.),0.,1.)}


## Break up visible survey rows without crossing a cover boundary. Displace
## estimated roots only, on the same 1/32 m grid as the two resident surveys.
func scatter(code: int, p: Vector3, cell: Vector3i, spacing: float, terrain: Terrain) -> Vector3:
	if not _kinds.has(code): return Vector3.INF
	var radius := minf(_kinds[code].scatter,.4*spacing)
	if radius <= 0.: return p
	var seed := hash(Vector3i(cell.z,cell.y*13,cell.x))
	var delta := Vector2(float(seed & 65535),float((seed >> 16) & 65535))/32767.5 - Vector2.ONE
	var xz := Vector2(p.x,p.z) + (delta.limit_length() * (radius*32.)).round() / 32.
	var sample := terrain.ground.sample(xz.x,xz.y)
	var row := int(sample.y)
	if row < 0 or terrain.cover[row] != code or terrain.ground.normals[row].y < .55: return Vector3.INF
	return Vector3(xz.x,sample.x,xz.y)


# Whether the crown of a surveyed tree is there.
func _measured(p: Vector3) -> bool:
	var at := Vector2(p.x,p.z)
	for root: Vector3 in _pinned.get(Vector2i((at/CELL).floor()),[]):
		if at.distance_squared_to(Vector2(root.x,root.z)) < root.y: return true
	return false


func accepts(code: int, colour: Color, p: Vector3, cell: Vector3i, road: Object) -> bool:
	if not _kinds.has(code): return false
	if _measured(p): return false
	var spec: Dictionary = _kinds[code]
	# Developed ground can still contain planted strips. Use this optional
	# gate only where colour was sampled, and keep grey surfaces bare.
	if spec.green and (colour.g < colour.r*.97 or colour.g < colour.b*1.15): return false
	if float(hash(cell) & 65535) >= spec.rate * 65536.: return false
	var gap: float = spec.clearance
	if gap <= 0. or road.empty_cell(Vector2(p.x,p.z),gap): return true
	return (not is_finite(road.sample(p.x+gap,p.z).x) and not is_finite(road.sample(p.x-gap,p.z).x)
			and not is_finite(road.sample(p.x,p.z+gap).x) and not is_finite(road.sample(p.x,p.z-gap).x))


func add(code: int, p: Vector3, cell: Vector3i) -> void:
	var recipe: Dictionary = _kinds[code]
	var seed := hash(cell)
	var twist := hash(Vector3i(cell.z,cell.x,cell.y))
	var kind: int = recipe.use[posmod(twist,recipe.use.size())]
	var height := lerpf(recipe.h.x,recipe.h.y,float((seed>>16)&65535)/65535.)
	var breadth := lerpf(recipe.w.x,recipe.w.y,float((twist>>16)&65535)/65535.)
	var turn := TAU * float(twist & 65535) / 65536.
	_store(kind,p,turn,height,breadth)


## One that somebody has planted beside a house. Neighbours of another survey leave it its place.
func garden(rule: Dictionary, shrub: bool, p: Vector3, seed: int) -> void:
	var use: Array = rule.get("shrubs" if shrub else "trees",[])
	if use.is_empty() or _measured(p): return
	var twist := hash(Vector2i(seed,31))
	var kind := _names.find(use[posmod(twist,use.size())])
	if kind < 0: return
	var tall: Array = rule.get("low" if shrub else "height",[1.,2.])
	var wide: Array = rule.get("low_breadth" if shrub else "breadth",[1.,2.])
	_store(kind,p,TAU*float(twist & 65535)/65536.,lerpf(tall[0],tall[1],float((seed>>4)&4095)/4095.),lerpf(wide[0],wide[1],float((twist>>12)&4095)/4095.))


## Measured roots take precedence over estimates in the area of the crown.
func fix(species: String, p: Vector3, turn: float, height: float, breadth: float) -> void:
	var kind := _names.find(species)
	if kind < 0 or minf(height,breadth) <= 0.: return
	var gap := clampf(breadth*.46,.5,CELL)
	for x in range(floori((p.x-gap)/CELL),floori((p.x+gap)/CELL)+1):
		for z in range(floori((p.z-gap)/CELL),floori((p.z+gap)/CELL)+1):
			_pinned.get_or_add(Vector2i(x,z),[]).append(Vector3(p.x,gap*gap,p.z))
	_store(kind,p,turn,height,breadth)


func _store(kind: int, p: Vector3, turn: float, height: float, breadth: float) -> void:
	var pos := Vector2(p.x,p.z)
	var key := Vector2i((pos/CELL).floor())
	var rows: PackedFloat32Array = _cells.get_or_add(key,PackedFloat32Array())
	rows.append_array(PackedFloat32Array([kind,p.x,p.y,p.z,turn,height,breadth,-1.]))
	var patch := Vector2i((pos/PATCH).floor())
	patches[patch] = true
	var area := Rect2(Vector2(key)*CELL,Vector2.ONE*CELL)
	_bounds = area if not _bounds.has_area() else _bounds.merge(area)


func _append(rect: Rect2, by: Vector2, seen: Dictionary, out: PackedFloat32Array) -> void:
	var area := Rect2(rect.position-by,rect.size).intersection(_bounds)
	if not area.has_area(): return
	for x in range(floori(area.position.x/CELL),ceili(area.end.x/CELL)):
		for z in range(floori(area.position.y/CELL),ceili(area.end.y/CELL)):
			var key := Vector2i(x,z)
			if not _cells.has(key): continue
			var rows: PackedFloat32Array = _cells[key]
			for i in range(0,rows.size(),STRIDE):
				var local := Vector2(rows[i+1],rows[i+3])
				if not area.has_point(local): continue
				var world := local + by
				# The two resident surveys share their end row and sometimes
				# a patch of grid around it. Never draw a trunk twice.
				if seen.has(world): continue
				seen[world] = true
				out.append_array(PackedFloat32Array([rows[i],world.x,rows[i+2],world.y,
						rows[i+4],rows[i+5],rows[i+6],rows[i+7]]))


## Immutable snapshot for planting/Thicket. No callers need a scene node
## or its transforms to stay alive while they prepare a tile.
class View:
	var parts := {}

	func rows(rect: Rect2) -> PackedFloat32Array:
		var seen := {}
		var out := PackedFloat32Array()
		for part: Array in parts.values():
			part[0]._append(rect,part[1],seen,out)
		return out
