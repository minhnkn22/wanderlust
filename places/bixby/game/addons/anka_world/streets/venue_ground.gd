extends "footing.gd"
## A shoreline or inland foreground on a Land grid. Decks and steps share the same walls as the terrain.
## height_at returns bare ground. base and floor_height_at include the deck. Coordinates are local metres.

var heights: RefCounted
var _land
var _bounds := Rect2()
var _deck := PackedVector2Array()
var _deck_y := 0.0
var _ramp := {}
var _stairs := {}
var _solid := {}


func setup(land, plan: Dictionary) -> void:
	_land = land
	heights = land.heights
	cell = 0.24
	add_walls(plan.walls)
	add_posts(plan.posts)
	if plan.has("deck"):
		_deck = _ring(plan.deck.ring)
		_deck_y = plan.deck.y
		_bounds = _box(_deck)
		if plan.deck.ramp:
			var r: Dictionary = plan.deck.ramp
			_ramp = _rise(Vector2(r.from[0], r.from[1]), Vector2(r.to[0], r.to[1]), r.y, _deck_y)
	if plan.has("steps"):
		var a: Array = plan.steps.top
		var b: Array = plan.steps.bottom
		_stairs = _rise(Vector2(a[0], a[2]), Vector2(b[0], b[2]), a[1], b[1])
		_stairs.half = plan.steps.width_m * 0.5
	for row: Array in plan.get("solid", []):
		var ring := _ring(row)
		var box := _box(ring)
		for i in range(floori(box.position.x / BLOCK), floori(box.end.x / BLOCK) + 1):
			for j in range(floori(box.position.y / BLOCK), floori(box.end.y / BLOCK) + 1):
				var key := Vector2i(i, j)
				if not _solid.has(key): _solid[key] = []
				_solid[key].append(ring)


static func _ring(ps: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Array in ps: out.append(Vector2(p[0], p[1]))
	return out


static func _box(ring: PackedVector2Array) -> Rect2:
	var rect := Rect2(ring[0], Vector2.ZERO)
	for p: Vector2 in ring: rect = rect.expand(p)
	return rect.grow(0.002)


static func _rise(a: Vector2, b: Vector2, start: float, end: float) -> Dictionary:
	return {"at": a, "along": (b - a).normalized(), "length": a.distance_to(b), "start": start, "end": end}


func knows(x: float, z: float) -> bool:
	return is_instance_valid(_land) and _land.inside(x, z)


func height_at(x: float, z: float) -> float:
	return heights.height_at(x, z)


func _surface(p: Vector2) -> float:
	if _stairs:
		var local: Vector2 = p - _stairs.at
		var metres := local.dot(_stairs.along)
		if metres >= -0.002 and metres <= _stairs.length + 0.002 and absf(local.cross(_stairs.along)) <= _stairs.half:
			return lerpf(_stairs.start, _stairs.end, metres / _stairs.length)
	if not _deck.is_empty() and _bounds.has_point(p) and Geometry2D.is_point_in_polygon(p, _deck):
		if _ramp:
			var t := clampf((p - _ramp.at).dot(_ramp.along) / _ramp.length, 0.0, 1.0)
			return lerpf(_ramp.start, _ramp.end, t)
		return _deck_y
	return NAN


func base(x: float, z: float) -> float:
	if places:
		var own := _place(x, z)
		if own: return own.height.call(x, z)
	var over := _surface(Vector2(x, z))
	return height_at(x, z) if is_nan(over) else over


func kind(x: float, z: float) -> int:
	if not knows(x, z): return NOTHING
	var p := Vector2(x, z)
	for ring: PackedVector2Array in _solid.get(Vector2i(floori(x / BLOCK), floori(z / BLOCK)), []):
		if Geometry2D.is_point_in_polygon(p, ring): return HOUSE
	if not is_nan(_surface(p)): return FLUSH
	return WET if is_nan(_land.floor_at(x, z)) else FLUSH


func floor_at(x: float, z: float) -> float:
	return base(x, z) if kind(x, z) == FLUSH else NAN
