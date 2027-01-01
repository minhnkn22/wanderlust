extends RefCounted
## One road section, measured ground, buildings and contacts. No global origin, camera or scene state.
const Survey := preload("profile.gd")
const Terrain := preload("profile_terrain.gd")
const Surface := preload("profile_surface.gd")
const Ground := preload("ground.gd")
const Walking := preload("../walking/ground.gd")
const Contact := preload("../vehicles/contact.gd")
const Bits := preload("../display/bits.gd")
const RoadLook := preload("profile_road.gdshader")
const WornLook := preload("profile_worn.gdshader")
const Worn := preload("worn.gd")
const HouseLook := preload("profile_house.gdshader")
const Detail := preload("profile_detail.gd")
const DetailLook := preload("profile_detail.gdshader")
const Verge := preload("profile_verge.gd")
const Apron := preload("profile_apron.gd")
const SIZE := 48.0

var profile: Survey
var blocks := {}
var walls := [] # x,z end points and vertical limits for Footing.add_walls
var foliage := {} # cover code -> local candidate positions at ground height
var growth: Verge
var materials: Array[ShaderMaterial] = []
var sea_level := 0.0
var ready := false
var _bits := Bits.new()
var _terrain: Terrain
## Only the section's own sampled ground accepts a photographic overlay.
## A caller-supplied terrain material can be shared between sections.
var sampled_ground: ShaderMaterial
var _road := Surface.new()
var _concrete := Surface.new()
var _wall := Surface.new()
var _roof := Surface.new()
var _detail: Detail
var _yard := {}
var _apron: Apron
var _occupied := {}
var _places := {}
var _options := {}
var _cover := {}
var _trees := {}
var _gain := {}
var _half := PackedFloat32Array()
var _across := PackedVector3Array()
var _station := 0.0
var _span := 0.0
var _odd_side := 1


## Prepare without a scene. A chapter has one owner. Use a new object for the next section.
func begin(source: Survey, options := {}) -> bool:
	if profile != null or source.s.size() < 2 or not options.has("land"): return false
	var data: PackedByteArray = FileAccess.get_file_as_bytes(options.land) if options.land is String else options.land
	var terrain := Terrain.new()
	if not terrain.load_bytes(source, data, _bits): return false
	profile = source
	_terrain = terrain
	var greens: Dictionary = options.get("green", {"T": 1.0, "G": .55, "A": .55})
	for code: String in greens:
		if code.length() == 1: _terrain.green[code.unicode_at(0)] = float(greens[code])
	sea_level = _terrain.level
	_options = options.duplicate()
	_options.erase("land")
	_half = _terrain.half
	var fronts: Dictionary = options.get("fronts",{})
	if not source.buildings.is_empty() and not fronts.get("styles",[]).is_empty():
		_detail = Detail.new(source,terrain.ground,_wall,_roof,fronts)
	var plants: Dictionary = options.get("plants", {})
	if options.has("growth"): growth = Verge.new(options.growth)
	for letter: String in plants:
		var metres := float(plants[letter])
		if metres < 1.0 or letter.length() != 1: continue
		_cover[letter.unicode_at(0)] = metres
		_trees[letter.unicode_at(0)] = PackedVector3Array()
	var paint: Dictionary = options.get("paint", {})
	var stripe: Dictionary = paint.get("line_lane", {})
	_span = maxf(.01, float(stripe.get("dash", 3.0)) + float(stripe.get("gap", 9.0)))
	_station = floorf(source.s[0] / _span) * _span
	_odd_side = -1 if options.get("odd_lane", options.get("side","right")) == "left" else 1
	for i in range(0, profile.s.size(), 24): _bits.add(_pavement.bind(i))
	for i in range(0, profile.buildings.size(), 6 * 8): _bits.add(_houses.bind(i))
	var marks: Dictionary = options.get("aprons",{}).get(source.id,{})
	if not marks.is_empty():
		_apron = Apron.new()
		_bits.add(_apron.prepare.bind(terrain.ground,marks,_bits))
	if growth:
		var fixed: Array = options.growth.get("fixed",{}).get(source.id,[])
		for i in range(0,fixed.size(),16): _bits.add(_fixed.bind(fixed.slice(i,i+16)))
	# What people have planted around their houses. Every lot is known by then.
	_yard = options.get("growth",{}).get("yards",{})
	if growth and not _yard.is_empty():
		for i in range(0, profile.buildings.size(), 6 * 8): _bits.add(_yards.bind(i))
	if not _trees.is_empty():
		for i in range(0, terrain.cover.size(), 64): _bits.add(_plant.bind(i))
	# Keep the original observations until any species selection is done.
	for code: String in options.get("reflectance",{}):
		var rgb = options.reflectance[code]
		if code.length() != 1 or not rgb is Array or rgb.size() != 3: continue
		var gain := Vector3(rgb[0],rgb[1],rgb[2])
		if not gain.is_finite() or gain[gain.min_axis_index()] < 0.: continue
		_gain[code.unicode_at(0)] = Color(gain.x,gain.y,gain.z)
	if not _gain.is_empty():
		for i in range(0, terrain.cover.size(), 256): _bits.add(_shade.bind(i))
	_bits.add(_complete)
	return true


## True when no work remains. Check ready before putting the result in a scene.
func advance(budget_usec := 4000) -> bool:
	return not _bits.more(maxi(budget_usec, 1) * .001)


func cancel() -> void:
	_bits.drop()


func _shade(start: int) -> void:
	for i in range(start,mini(_terrain.cover.size(),start+256)):
		var code := _terrain.cover[i]
		if _gain.has(code):
			_terrain.ground.colors[i] *= _gain[code]


func build(source: Survey, options := {}) -> bool:
	if not begin(source, options): return false
	_bits.all()
	return ready


func _complete() -> void:
	for code in _trees: foliage[String.chr(code)] = _trees[code]
	_trees.clear()
	_occupied.clear()
	ready = _terrain.valid


func has_sea() -> bool:
	return _terrain != null and not _terrain.bed.is_empty()


## For water/sea.gd. Pass the frame translated by this section's x,z in the sea's world.
func picture() -> Texture2D:
	if not has_sea(): return null
	var shape := _terrain.shape
	return ImageTexture.create_from_image(Image.create_from_data(shape.x, shape.y, false, Image.FORMAT_RH, _terrain.bed))


func frame() -> Rect2:
	return _terrain.frame


func _pavement(start: int) -> void:
	if not _terrain.valid: return
	for i in range(start, mini(start + 24, profile.s.size())):
		var p := profile.points[i]
		var forward := profile.forward(i)
		var side := forward.cross(Vector3.UP)
		_across.append(side)
		var lo := maxi(0, i - 1)
		var hi := mini(i + 1, profile.s.size() - 1)
		var grade := (profile.points[hi].y - profile.points[lo].y) / (profile.s[hi] - profile.s[lo])
		var normal := (Vector3.UP - grade * forward).normalized()
		var first := _road.points.size()
		# At an odd lane count the two halves have different integer counts.
		# Their average at the centre lets each side round to its own count.
		var total := profile.lanes[i]
		var extra := _odd_side * (total & 1)
		for j in range(-1, 2):
			var offset := j * _half[i]
			_road.points.append(p + side * offset)
			_road.normals.append(normal)
			_road.colors.append(Color(.5, .5, .5))
			_road.uv.append(Vector2(profile.s[i] - _station, offset))
			_road.uv2.append(Vector2(_travel(i), (total + j * extra) * .5))
		if i == 0: continue
		for k in [first - 3, first - 2]:
			# The middle is an actual edge. One broad quad could cut the corner above or below it.
			if not _road.add(k, k + 3, k + 4) or not _road.add(k, k + 4, k + 1):
				_terrain.valid = false
				return
		_edges(i)


func _travel(i: int) -> float:
	return _half[i] * profile.width[i] / (profile.width[i] + 2.0 * profile.shoulder[i])


func half_at(distance_m: float, shoulder := true) -> float:
	var i := profile.interval(distance_m)
	var t := clampf(inverse_lerp(profile.s[i], profile.s[i + 1], distance_m), 0.0, 1.0)
	return lerpf(_half[i], _half[i + 1], t) if shoulder else lerpf(_travel(i), _travel(i + 1), t)


## X and Z follow the surveyed station and lateral offset. The floor is the triangle under that point.
func deck(distance_m: float, offset_m := 0.0) -> Vector3:
	var i := profile.interval(distance_m)
	var t := clampf(inverse_lerp(profile.s[i], profile.s[i + 1], distance_m), 0.0, 1.0)
	var p := profile.points[i].lerp(profile.points[i + 1], t)
	if not offset_m: return p
	p += _across[i].lerp(_across[i + 1], t) * offset_m
	var y := _road.sample(p.x, p.z, p.y).x
	if is_finite(y): p.y = y
	return p


# A paved edge is closed down to the bank. Under a bridge it is the outside face of a deck.
func _edges(i: int) -> void:
	var ends := _road.points
	var k := 3 * i
	var bridge := bool(profile.flags[i - 1] & 1)
	var tunnel := bool(profile.flags[i - 1] & 2)
	var down := Vector3.DOWN * (float(_options.get("slab", .8)) if bridge else .22)
	var roof := Vector3.UP * float(_options.get("clearance", 5.0))
	for j: int in [0, 2]:
		var face := _across[i] * (j - 1)
		var a := ends[k + j - 3]
		var b := ends[k + j]
		_concrete.panel(a, b, b + down, a + down, face)
		if tunnel:
			_concrete.panel(a, b, b + roof, a + roof, -face)
			walls.append([a.x, a.z, b.x, b.z, maxf(a.y, b.y) + roof.y, minf(a.y, b.y) - .1])
		if bridge:
			var rail := Vector3.UP * float(_options.get("rail", .82))
			walls.append([a.x, a.z, b.x, b.z, maxf(a.y, b.y) + rail.y, minf(a.y, b.y) - .1])
			_concrete.panel(a, b, b + rail, a + rail, -face)
			_concrete.panel(a, b, b + rail, a + rail, face)
	if bridge or tunnel:
		var top := down if bridge else roof
		_concrete.panel(ends[k-3] + top, ends[k-1] + top, ends[k+2] + top, ends[k] + top, Vector3.DOWN)
		if tunnel:
			_concrete.panel(ends[k-3] + top, ends[k-1] + top, ends[k+2] + top, ends[k] + top, Vector3.UP)
			# A tunnel remains open at both ends.
			for j: int in [0, 2]:
				_concrete.panel(ends[k+j-3], ends[k+j], ends[k+j] + top, ends[k+j-3] + top, _across[i] * (j-1))


func _houses(start: int) -> void:
	if not _terrain.valid: return
	var lots := profile.buildings
	for i in range(start, mini(start + 48, lots.size()), 6):
		var center := Vector3(lots[i], 0.0, lots[i + 1])
		var angle := -deg_to_rad(lots[i + 4])
		var axis := Basis(Vector3.UP, angle)
		var across := .5 * lots[i + 3] * axis.x
		var back := .5 * lots[i + 2] * axis.z
		var foot := [center - back - across, center - back + across, center + back + across, center + back - across]
		var low := INF
		var high := -INF
		var grades := PackedFloat32Array()
		for p: Vector3 in foot:
			var y := _terrain.ground.sample(p.x, p.z).x
			if _detail: grades.append(y)
			if is_finite(y):
				low = minf(y, low)
				high = maxf(y, high)
		if not is_finite(high): continue
		low -= .25
		var name := "%s_%d" % [profile.id, i / 6]
		high = _detail.ridge(name,i,high) if _detail else high + lots[i + 5]
		var box := {"at": center + Vector3.UP * ((high + low) * .5), "size": Vector3(lots[i + 3], high - low, lots[i + 2]),
				"rotation": angle, "low": low - 2.0, "high": high}
		blocks[name] = box
		_index(name, center, across.abs() + back.abs())
		if _detail:
			_detail.house(name,i,foot,grades,center,low,high)
			continue
		var bottom := Vector3.UP * low
		var roof := Vector3.UP * high
		var tint := (absi(hash(name)) % 251) / 250.0
		for j in 4:
			var a: Vector3 = foot[j]
			var b: Vector3 = foot[(j + 1) % 4]
			_wall.panel(a + bottom, b + bottom, b + roof, a + roof, a + b - 2 * center)
			var width := a.distance_to(b)
			var pitch := width / maxf(1.0, roundf(width / (2.7 + tint)))
			for corner in 4:
				_wall.uv2.append(Vector2(pitch, lots[i + 5]))
				_wall.colors.append(Color(tint, tint, tint))
		_roof.panel(foot[0] + roof, foot[1] + roof, foot[2] + roof, foot[3] + roof, Vector3.UP)


func _index(id: String, p: Vector3, radius: Vector3) -> void:
	for x in range(floori((p.x - radius.x) / SIZE), floori((p.x + radius.x) / SIZE) + 1):
		for z in range(floori((p.z - radius.z) / SIZE), floori((p.z + radius.z) / SIZE) + 1):
			_places.get_or_add(Vector2i(x,z), []).append(id)


func _near(a: Vector3, b: Vector3, radius: float) -> Dictionary:
	var found := {}
	for x in range(floori((minf(a.x, b.x) - radius) / SIZE), floori((maxf(a.x, b.x) + radius) / SIZE) + 1):
		for z in range(floori((minf(a.z, b.z) - radius) / SIZE), floori((maxf(a.z, b.z) + radius) / SIZE) + 1):
			for id in _places.get(Vector2i(x,z), []): found[id] = blocks[id]
	return found




func _fixed(rows: Array) -> void:
	for row: Array in rows:
		if row.size()!=6: continue
		var p := Vector3(row[1],0.,row[2])
		p.y = _walkable(p.x,p.z)
		if not is_finite(p.y) or is_finite(road_height(p.x,p.z)) or _paved(p.x,p.z): continue
		if not body_clear(Transform3D(Basis.IDENTITY,p),Vector2.ONE*.5): continue
		growth.fix(row[0],p,row[3],row[4],row[5])


# Trees and shrubs at the walls of a house, `near` to `far` metres out, one for every `every` metres of wall: {trees, shrubs: kinds, height, breadth, low, low_breadth,
# share: of the places that are planted, shrubby: of those with a shrub, reach: metres from the road}. None stands on a road, a pavement or in another house.
func _yards(start: int) -> void:
	if not _terrain.valid: return
	var lots := profile.buildings
	var reach: float = _yard.get("reach",200.)
	for i in range(start,mini(start+48,lots.size()),6):
		var middle := Vector3(lots[i],0.,lots[i+1])
		if _detail == null or _detail._towards(middle).length() > reach: continue
		var axis := Basis(Vector3.UP,-deg_to_rad(lots[i+4]))
		var half := Vector2(lots[i+3],lots[i+2])*.5
		for j in 4:
			var out: Vector3 = [-axis.z,axis.x,axis.z,-axis.x][j]
			var along: Vector3 = [axis.x,axis.z,-axis.x,-axis.z][j]
			var wall := half.x if j%2 == 0 else half.y
			var away := half.y if j%2 == 0 else half.x
			var many := clampi(roundi(2.*wall/float(_yard.get("every",9.))),1,6)
			for k in many:
				var seed := hash(Vector4i(roundi(lots[i]*10),roundi(lots[i+1]*10),j,k))
				var turn := hash(Vector2i(seed,7))
				if float(seed & 1023)/1024. >= float(_yard.get("share",.6)): continue
				var shrub := float((seed >> 10) & 1023)/1024. < float(_yard.get("shrubby",.5))
				var off := lerpf(_yard.get("near",1.6),_yard.get("far",5.5),float(turn & 1023)/1024.) * (.55 if shrub else 1.)
				var p := middle + out*(away+off) + along*(wall*((k+.2+.6*float((turn >> 10) & 1023)/1024.)/many*2.-1.))
				p.y = _walkable(p.x,p.z)
				if not is_finite(p.y) or _paved(p.x,p.z) or not _off_road(p,2. if shrub else 4.): continue
				if not body_clear(Transform3D(Basis.IDENTITY,p),Vector2.ONE*.6): continue
				growth.garden(_yard,shrub,p,seed)


func _off_road(p: Vector3, gap: float) -> bool:
	if _road.empty_cell(Vector2(p.x,p.z),gap): return true
	for by: Vector2 in [Vector2.ZERO,Vector2(gap,0),Vector2(-gap,0),Vector2(0,gap),Vector2(0,-gap)]:
		if is_finite(_road.sample(p.x+by.x,p.z+by.y).x): return false
	return true


func _paved(x: float, z: float) -> bool:
	return _apron != null and (is_finite(_apron.paving.sample(x,z).x) or is_finite(_apron.walks.sample(x,z).x))


func _plant(start: int) -> void:
	for i in range(start, mini(start + 64, _terrain.cover.size())):
		var code := _terrain.cover[i]
		if not _cover.has(code) or _terrain.ground.normals[i].y < .55: continue
		var p := _terrain.ground.points[i]
		var spacing: float = _cover[code]
		var cell := Vector3i(floori((p.x + profile.base_x) / spacing), code, floori((p.z + profile.base_z) / spacing))
		if _occupied.has(cell): continue
		if growth:
			p = growth.scatter(code,p,cell,spacing,_terrain)
			if not p.is_finite(): continue
		if is_finite(_road.sample(p.x, p.z).x) or _paved(p.x,p.z): continue
		if growth and not growth.accepts(code,_terrain.ground.colors[i],p,cell,_road): continue
		if not body_clear(Transform3D(Basis.IDENTITY, p), Vector2.ONE * .5): continue
		_occupied[cell] = true
		_trees[code].append(p)
		if growth: growth.add(code,p,cell)


func inside(x: float, z: float) -> bool:
	return is_finite(_road.sample(x,z).x) or is_finite(_terrain.ground.sample(x,z).x)


func knows(x: float, z: float) -> bool:
	return inside(x,z)


## The bare ground, including the seabed. NAN outside this section so a neighbour can answer.
func terrain_height(x: float, z: float) -> float:
	return _terrain.ground.sample(x,z).x


## Plants can also ask past the edge of this section.
func height_at(x: float, z: float) -> float:
	var y := terrain_height(x,z)
	if is_finite(y): return y
	var street := _road.sample(x,z).x
	return street if is_finite(street) else sea_level


func kind_at(x: float, z: float) -> String:
	if is_finite(_road.sample(x,z).x): return "road"
	if _apron:
		if is_finite(_apron.paving.sample(x,z).x): return "lot"
		if is_finite(_apron.walks.sample(x,z).x): return "pavement"
	var row := int(_terrain.ground.sample(x,z).y)
	return String.chr(_terrain.cover[row]) if row >= 0 else ""


func _walkable(x: float, z: float) -> float:
	var sample := _terrain.ground.sample(x,z)
	var n := int(sample.y)
	if n < 0 or _terrain.ground.normals[n].y < .55: return NAN
	var wet: String = _options.get("water", "OW")
	return NAN if wet.contains(String.chr(_terrain.cover[n])) else sample.x


## The actual pavement. At joins another section may carry the deck over this section's ground.
func road_height(x: float, z: float, near_y := NAN) -> float:
	return _road.sample(x,z,near_y).x


func base(x: float, z: float, near_y := NAN) -> float:
	var on_road := road_height(x,z,near_y)
	return on_road if is_finite(on_road) else _walkable(x,z)


func floor_at(x: float, z: float) -> float:
	return base(x,z)


func floor_height_at(p: Vector3) -> float:
	var on_road := road_height(p.x, p.z, p.y)
	if is_finite(on_road) and (p.y > on_road - 2.5 or height_at(p.x, p.z) > on_road - 2.5):
		return on_road
	return _walkable(p.x, p.z)


func opens(from: Vector3, to: Vector3, radius: float, step: float, without := []) -> bool:
	var count := maxi(1, ceili(from.distance_to(to) / .35))
	var last := floor_height_at(from)
	if not is_finite(last): return false
	for i in range(1, count + 1):
		var p := from.lerp(to, i / float(count))
		p.y = last
		var y := floor_height_at(p)
		if not is_finite(y) or absf(y - last) > step + .0001: return false
		last = y
	return Walking.passes(_near(from, to, radius), from, to, radius, without)


func body_clear(pose: Transform3D, half: Vector2) -> bool:
	var p := pose.origin
	for b: Dictionary in _near(p, p, half.length()).values():
		if p.y < b.low or p.y > b.high: continue
		var other := Transform3D(Basis(Vector3.UP, b.rotation), b.at)
		if Contact.overlap(pose, other, half, Vector2(b.size.x, b.size.z) * .5).depth > 0.0: return false
	return true


static func _plain(hex: String) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(hex)
	mat.roughness = .9
	return mat


func _ground_finish(look: Dictionary) -> Material:
	if look.has("terrain"): return look.terrain
	if look.has_all(["scans", "ground"]) and look.scans and look.ground.has_all(["plants", "soil", "rock", "cliff"]):
		var finish := Ground.surface(look.scans, null, Rect2(0,0,1,1), look.ground)
		finish.set_shader_parameter("sampled_colours", true)
		var scrub = look.ground.get("scrub")
		if scrub is Array and scrub.size() == 2 and scrub[0] > 0 and scrub[1] > 0:
			finish.set_shader_parameter("scrub", Vector2(scrub[0],scrub[1]))
		sampled_ground = finish
		if has_sea(): finish.set_shader_parameter("water", sea_level)
		return finish
	var plain := _plain("ffffff")
	plain.vertex_color_use_as_albedo = true
	plain.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	return plain


static func _tint(material: Material, fallback: Color) -> Color:
	if material is StandardMaterial3D: return material.albedo_color
	if material is ShaderMaterial:
		var value = material.get_shader_parameter("albedo")
		if value is Color: return value
	return fallback


func _road_finish(look: Dictionary) -> Material:
	if look.has("asphalt"): return look.asphalt
	var finishes: Dictionary = look.get("finishes", {})
	var scan: Material = finishes.get("road")
	var mat := ShaderMaterial.new()
	var wear: Worn = look.get("road_wear")
	if wear and wear.sheet and float(wear.facts.long) > 0.0:
		mat.shader = WornLook
		wear.bind(mat,clampf(look.get("wear_strength",1.0),0.,2.))
		# Keep the large subtraction in doubles. A float at the far end
		# of a 700 km road would round the detail in 6 cm steps.
		var phase := fposmod(_station - float(look.get("wear_start",0.)),2. * float(wear.facts.long))
		mat.set_shader_parameter("wear_shift",phase)
	else:
		mat.shader = RoadLook
	mat.set_shader_parameter("colour", _tint(scan, Color("5e5e5c")))
	mat.set_shader_parameter("centre_tint", _tint(finishes.get("line_centre"), Color("dbd9d1")))
	mat.set_shader_parameter("edge_tint", _tint(finishes.get("line_edge"), Color("dbd9d1")))
	var paint: Dictionary = _options.get("paint", {})
	var centre: Dictionary = paint.get("line_centre", {})
	var edge: Dictionary = paint.get("line_edge", {})
	var stripe: Dictionary = paint.get("line_lane", {})
	mat.set_shader_parameter("centre_edge", Vector4(centre.get("width", .15), centre.get("apart", .08), edge.get("width", .15), edge.get("in", .2)))
	mat.set_shader_parameter("lane_dashes", Vector3(stripe.get("width", .15), stripe.get("dash", 3.0), _span))
	var picture: Texture2D
	var normal: Texture2D
	var repeats := 1.0
	if scan is ShaderMaterial:
		picture = scan.get_shader_parameter("texture_albedo")
		normal = scan.get_shader_parameter("texture_normal")
		var scale = scan.get_shader_parameter("repeats")
		if scale is Vector3: repeats = scale.x
	elif scan is StandardMaterial3D:
		picture = scan.albedo_texture
		normal = scan.normal_texture
		repeats = scan.uv1_scale.x
	if picture:
		mat.set_shader_parameter("grain", picture)
		mat.set_shader_parameter("metres", 1.0 / maxf(repeats, .01))
	if normal: mat.set_shader_parameter("relief", normal)
	else: mat.set_shader_parameter("depth", 0.0)
	# The years, by aged.gdshaderinc: {age, rough, marks, bleach, dust}.
	var aged: Dictionary = look.get("road_age", {})
	if aged:
		mat.set_shader_parameter("anka_age", aged.get("age", 1.0))
		# Every 30 km it starts again, a whole number of the lengths in aged.gdshaderinc: larger numbers would leave a crack no precision.
		mat.set_shader_parameter("anka_age_shift", fposmod(_station, 30272.0))
		mat.set_shader_parameter("rough", aged.get("rough", 0.72))
		for word: String in ["marks", "bleach", "dust"]:
			if aged.has(word): mat.set_shader_parameter("anka_age_" + word, aged[word])
	return mat


func _wall_finish(look: Dictionary) -> Material:
	if look.has("facade"): return look.facade
	var finishes: Dictionary = look.get("finishes", {})
	var scan: Material = finishes.get("wall")
	var mat := ShaderMaterial.new()
	if _detail:
		mat.shader = DetailLook
		_detail.finish(mat,look.get("bridges",{}).get("concrete"))
	else:
		mat.shader = HouseLook
		mat.set_shader_parameter("albedo", _tint(scan, Color("c9c3b8")))
	mat.set_shader_parameter("window_light", maxf(0.0, float(_options.get("window_light", 0.0))))
	mat.set_shader_parameter("puddles", 0.0)
	if scan is ShaderMaterial:
		mat.set_shader_parameter("cladding", scan.get_shader_parameter("texture_albedo"))
		var scale = scan.get_shader_parameter("repeats")
		if scale is Vector3: mat.set_shader_parameter("repeats", Vector2(scale.x, scale.y))
	elif scan is StandardMaterial3D:
		mat.set_shader_parameter("cladding", scan.albedo_texture)
		mat.set_shader_parameter("repeats", Vector2(scan.uv1_scale.x, scan.uv1_scale.y))
	return mat


func _show(node: Node3D, surface: Surface, mat: Material, label: String, bind: Callable) -> void:
	var mesh := surface.mesh()
	if not mesh: return
	var body := MeshInstance3D.new()
	body.name = label
	body.mesh = mesh
	body.material_override = mat
	if mat is ShaderMaterial and mat not in materials:
		materials.append(mat)
		if bind.is_valid():
			bind.call(mat)
			mat.set_shader_parameter("anka_air_share", 1.0)
	node.add_child(body)


## Add local scenery. The caller places the result, lights it, and owns its lifetime.
func draw(parent: Node3D, look := {}) -> Node3D:
	if not ready: return null
	var section := Node3D.new()
	section.name = profile.id
	var bind: Callable = look.get("bind", Callable())
	var finishes: Dictionary = look.get("finishes", {})
	var bridges: Dictionary = look.get("bridges", {})
	_show(section, _terrain.ground, _ground_finish(look), "Ground", bind)
	_show(section, _road, _road_finish(look), "Road", bind)
	_show(section, _concrete, bridges.get("concrete", _plain("aaa49b")), "Structures", bind)
	if _apron:
		_show(section, _apron.paving, finishes.get("road", _plain("676764")), "Aprons", bind)
		_show(section, _apron.paint, finishes.get("line_edge", _plain("dbd9d1")), "Markings", bind)
		_show(section, _apron.walks, finishes.get("pavement", _plain("aaa69d")), "Footways", bind)
	var walls_look := _wall_finish(look)
	_show(section, _wall, walls_look, "Walls", bind)
	_show(section, _roof, walls_look if _detail else finishes.get("roof", _plain("777168")), "Roofs", bind)
	parent.add_child(section)
	return section
