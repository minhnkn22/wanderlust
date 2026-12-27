extends RefCounted
# World +Y up. Route +X is inland and -Z is increasing station.
# Deck +Z points seaward. Frames rotate around Y in both engines.
var home: Home
const Home = preload("home.gd")
var data: Dictionary
var points := PackedVector3Array()
var _yaw := PackedFloat32Array()
var _lim_pos := PackedFloat32Array()
var _lim_neg := PackedFloat32Array()
var _rail := PackedByteArray()
var walls := {}
var posts: Array[Vector4] = []
# The posts within four metres of any point of a square of sixteen: more than a car reaches from its middle.
var _posts_near := {}
var beaches := []
var footing := {}
# From the kerb to what lies behind the pavement.
const PAVEMENT := 2.75
const RISE := 1.0 # half of the way on which a car's middle comes up a kerb
const SOLE := 0.019 # shoe clearance above the surface it stands on
const FOOTING_TOLERANCE := 0.02 # paint and plates thinner than this keep the rule
var shelter := preload("res://addons/anka_world/weather/shelter.gd").new()
var shop: Transform3D
# From the middle of the road to its kerb, to a guard rail if there is one, and how far the forecourt stands inland of its recipe.
var kerb: float
var rail: float
var frontage: float
# Those who parked along the kerb: solid from the start, drawn once main.gd says so.
const Parked := preload("res://addons/anka_world/streets/lot_cars.gd")
var kerbside: Parked
# The car park beside the pier and the yards before the shops across the road, if there are any: lot.gd and yards.gd. Their ground counts from the start. main.gd gives them a picture, cars and posts.
var lot
var yards
var lots := []
# Gutter, kerb and pavement, where the road has them. A game takes it into its tree and main.gd draws it.
const Kerb := preload("res://addons/anka_world/streets/kerb.gd")
var kerbs: Kerb
var deck: Transform3D
var shop_s: float
var pier_s: float


func _init(route: Dictionary):
	data = route
	if FileAccess.file_exists("res://data/beaches.json"):
		beaches = JSON.parse_string(FileAccess.get_file_as_string("res://data/beaches.json"))
		for band in beaches:
			band.samples = FileAccess.get_file_as_bytes("res://data/" + band.file)
	if FileAccess.file_exists("res://data/footing.json"):
		footing = JSON.parse_string(FileAccess.get_file_as_string("res://data/footing.json"))
		footing.samples = FileAccess.get_file_as_bytes("res://data/" + footing.file)
	if FileAccess.file_exists("res://data/kerb.json"):
		kerbs = Kerb.new()
		kerbs.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/kerb.json")))
	lot = _lot("res://lot.gd", data.kerb + 0.3)
	yards = _lot("res://yards.gd", data.kerb + PAVEMENT)
	if yards: yards.start = data.kerb - 0.6
	for row in data.samples:
		points.append(Vector3(row[0], 0, row[1]))
		_yaw.append(float(row[2]))
		_lim_pos.append(float(row[3]))
		_lim_neg.append(float(row[4]))
		_rail.append(1 if row[5] else 0)
	for post in data.get("posts", []):
		var center := pose(post.station,post.offset).origin
		posts.append(Vector4(center.x,center.z,post.radius,post.top))
		for x in range(floori((center.x - 4.0) / 16.0), floori((center.x + 4.0) / 16.0) + 1):
			for z in range(floori((center.z - 4.0) / 16.0), floori((center.z + 4.0) / 16.0) + 1):
				var key := Vector2i(x, z)
				if not _posts_near.has(key): _posts_near[key] = []
				_posts_near[key].append(posts[-1])
	kerb = data.kerb
	rail = kerb + 0.28
	frontage = data.frontage
	if FileAccess.file_exists("res://data/highway.json"): _park(JSON.parse_string(FileAccess.get_file_as_string("res://data/highway.json")).parked)
	shop_s = data.destinations.shop.s
	pier_s = data.destinations.pier.s
	home = Home.new(self,route.home)
	shop = frame(shop_s).translated_local(Vector3(frontage, 0, 0))
	for roof in data.shop.get("roofs",{}).values():
		var box: Array = roof.box
		var base := shop.translated_local(Vector3(box[0],0.,box[2]))
		shelter.add(base, Vector2(box[3],box[5]), box[1]-box[4]*.5, roof.strength)
	shelter.add(home.frame,Vector2(home.ROOF.x,home.ROOF.z),home.ROOF_Y-home.ROOF.y*.5,.92)
	deck = Transform3D(Basis(Vector3.UP, data.deck.yaw), vector(data.deck.origin))
	for wall in data.walls:
		var p := vector(wall[0])
		var radius := Vector2(wall[2], wall[3]).length() + 2.0
		for i in range(floori((p.x - radius) / 32), floori((p.x + radius) / 32) + 1):
			if not walls.has(i):
				walls[i] = []
			walls[i].append([Transform3D(Basis(Vector3.UP, wall[1]), p), wall[2], wall[3]])
	# All that is asked for is unpacked above. A page has little room and makes one road only; elsewhere the plan stays whole, for a second one.
	if OS.has_feature("web"): for part in ["walls", "posts", "samples"]: data.erase(part)


# None where a build has no such ground.
func _lot(script: String, edge: float):
	if not ResourceLoader.exists(script): return null
	var made = load(script).new()
	if not FileAccess.file_exists(made.data):
		made.free()
		return null
	made.read(made.data)
	made.edge = edge
	lots.append(made)
	return made


# A game takes the car park into its tree. A road on its own has to clear it away itself.
func _notification(what: int):
	if what != NOTIFICATION_PREDELETE: return
	for thing in lots + [kerbside, kerbs]:
		if is_instance_valid(thing) and thing.get_parent() == null: thing.free()


func _park(rows: Array):
	var stand := []
	var kinds := []
	for row in rows:
		stand.append({"at": Transform3D(Basis(Vector3.UP, row.yaw), Vector3(row.at[0], 0, row.at[1])), "model": kinds.size(), "stall": row.stall})
		kinds.append({"folder": "res://data/cars/" + row.car, "paint": row.paint})
	kerbside = Parked.new()
	kerbside.place(stand, kinds)


# Where one stops: some stops have a side of their own, others are at the kerb of whoever comes.
static func bay(stop: Dictionary, direction: int) -> float:
	return stop.x * direction if stop.get("kerb", false) else stop.x


static func vector(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


static func local_point(frame_at: Transform3D, pair: Array) -> Vector3:
	return frame_at * Vector3(pair[0], 0, pair[1])


func frame(s: float) -> Transform3D:
	var x := clampf(s - data.start, 0, points.size() - 1)
	var i := mini(floori(x), points.size() - 2)
	var yaw := lerp_angle(_yaw[i], _yaw[i + 1], x - i)
	return Transform3D(Basis(Vector3.UP, yaw), points[i].lerp(points[i + 1], x - i))


func pose(s: float, offset: float, direction := 1) -> Transform3D:
	var t := frame(s)
	t.origin += t.basis.x * offset
	if direction < 0:
		t.basis = t.basis.rotated(Vector3.UP, PI)
	return t


# Newton refinement against the rounded centreline. The fast path seeds
# from the previous step. A fresh pose or a distant camera gets a coarse scan.
func project(p: Vector3, hint := 0.0) -> float:
	var i := clampi(roundi(hint - data.start), 0, points.size() - 1)
	if hint == 0 or points[i].distance_squared_to(p) > 900:
		var best := INF
		for j in range(0, points.size(), 16):
			var d := points[j].distance_squared_to(p)
			if d < best:
				best = d
				i = j
	var t := float(i)
	for j in 4:
		i = clampi(floori(t), 0, points.size() - 2)
		var edge := points[i + 1] - points[i]
		var u := clampf(i + edge.dot(p - points[i]) / edge.length_squared(), 0, points.size() - 1)
		if absf(u - t) < 0.001:
			return data.start + u
		t = u
	return data.start + t


func limit(s: float, direction: int, wet: float) -> float:
	var i := clampi(roundi(s - data.start), 0, points.size() - 1)
	return sqrt((_lim_pos[i] if direction > 0 else _lim_neg[i]) * (1.0 - 0.31 * wet))


# services.kiosk uses the same inflated rectangles for car and player.
func kiosk(p: Vector3, r: float) -> bool:
	var u := p.x
	var v := absf(p.z)
	if u < 6 or v > 16:
		return false
	if absf(u - 10.89) < 0.48 + r and absf(v - data.shop.chargerZ) < 0.69 + r:
		return true
	if absf(u - 11.24) < 0.74 + r and absf(v - data.shop.pumpZ) < 1.84 + r:
		return true
	if absf(u - 9) < 0.15 + r and absf(v - 12) < 0.15 + r:
		return true
	if r > 0.5:
		return u > 13.1 and v < data.shop.apronHalfLength + 0.1
	if p.z < -7 and u > 14.58 - r and p.z > -13.95 - r:
		var offset := absf(p.z + 10.42)
		return offset > 3.21 - r or (u < 15.05 + r and offset > 1.24 - r) or u > 18.46 - r
	if u < 14.55 - r or v > 7 + r:
		return false
	return (
		(u < 15.03 + r and v > 1.32 - r)
		or v > 6.71 - r
		or u > 19.57 - r
		or (u > 18.38 - r and v < 2.89 + r)
		or (absf(u - 16) < 0.56 + r and (absf(v - 2.8) < 1.13 + r or absf(v - 5.5) < 1.13 + r))
	)


# Bench centres from the pier's axis. Keep in step with rows.offset in
# regions/malibu_waterfront.json; waterfront.mjs stops the build if they differ.
const BENCH_OFFSET := 3.85
# How far back from the middle of the bench a sitter's hips go.
const LEAN := 0.08


func deck_blocked(p: Vector3, r: float) -> bool:
	var u := absf(p.x)
	var v := p.z
	var edge := 16.0 if v < 22 else (17.0 if v > 180 else 5.6)
	if v > 222 - r or u > edge - r - 0.19 or (r > 0.5 and v > -4):
		return true
	var layout: Dictionary = data.deck
	for box in layout.solids:
		if absf(p.x - box[0]) < box[2] + r and absf(v - box[1]) < box[3] + r:
			return true
	if v <= 180:
		for row in layout.rows:
			if absf(u - BENCH_OFFSET) < 0.36 + r and absf(v - row) < 1.29 + r:
				return true
		return false
	if absf(p.x - layout.outfitter.x) < 0.52 + r and absf(v - layout.outfitter.z) < 2.7 + r:
		return true
	if (
		p.x < layout.cafe.x + 0.36 + r
		and p.x > layout.cafe.x - 1
		and absf(v - layout.cafe.z) < 3 + r
	):
		return true
	for light in [181, 207, 220]:
		if Vector2(u - 13.85, v - light).length() < 0.104 + r:
			return true
	if absf(u - 9) < 2.53 + r and absf(absf(v - 196) - 8.93) < 0.25 + r:
		return true
	if absf(absf(u - 9) - 4.25) < 0.36 + r and absf(absf(v - 196) - 9.12) < 0.36 + r:
		return true
	for a in layout.tables:
		var dx := absf(a.x - p.x)
		var dz := absf(a.z - v)
		if (dx < 0.77 + r and dz < 0.77 + r) or (dx < 0.4 + r and dz < 1.53 + r):
			return true
	for a in layout.benches:
		if absf(a.x - p.x) < 0.42 + r and absf(a.z - v) < 1.28 + r:
			return true
	return false


# Same half-metre coastal samples and exclusion mask as the browser export.
# Interpolate only across valid ground. Keep masked footprints impassable.
func beach_y(s: float, lateral: float) -> float:
	for band in beaches:
		if s < band.start or s > band.end: continue
		var u: float = (s - band.start) * 2.0
		var v := (-lateral - 7.0) * 2.0
		if v < 0 or v >= band.width - 1: return INF
		var w := int(band.width)
		var row := mini(floori(u), int(band.end - band.start) * 2 - 1)
		var col := floori(v)
		var n := (row * w + col) * 2
		var samples: PackedByteArray = band.samples
		var a := samples.decode_s16(n)
		var b := samples.decode_s16(n+2)
		var c := samples.decode_s16(n+2*w)
		var d := samples.decode_s16(n+2*w+2)
		if mini(mini(a,b),mini(c,d)) == -32768: return INF
		return lerpf(lerpf(a,b,v-col),lerpf(c,d,v-col),u-row)*0.001
	return INF

# How high the sand lies that one sees there. INF on the road, which has covered some of it.
func bare_sand(s: float, lateral: float) -> float:
	return beach_y(s, lateral) if lateral < -kerb else INF


func rail_at(p: Vector3,hint: float) -> bool:
	var s:=project(p,hint)
	return absf((p*frame(s)).x+rail)<.14 and bool(_rail[floori(s-data.start)]) and not on_deck(p)

# Vertical fixtures are independent of the deck and bay opening rules.
# A walker loaded inside a newly introduced fixture may step away.
func blocked(p: Vector3, r: float, hint := 0.0, over_rail := false, previous := Vector3.INF, check_posts := true) -> bool:
	if check_posts:
		for post in _near(p):
			if p.y > post.w: continue
			var center := Vector2(post.x,post.y)
			var d := center.distance_squared_to(Vector2(p.x,p.z))
			if d < (post.z+r)*(post.z+r) and d <= center.distance_squared_to(Vector2(previous.x,previous.z)):
				return true
	if home.blocked(p,r): return true
	var local := p * deck
	if local.z >= -7 and absf(local.x) < 19:
		return deck_blocked(local, r)
	var s := project(p, hint)
	var t := frame(s)
	local = p * t
	if (s <= data.start and local.z > 0) or (s >= data.end and local.z < 0):
		return true
	var x := local.x
	if kerbside and kerbside.blocked(p, r, previous): return true
	for one in lots:
		if x * one.side + r < one.start or not one.near(p, r + 0.5): continue
		var may: int = one.allows(p, r, t, previous)
		if may == one.UNKNOWN: continue
		# Yards lie between houses, trees and poles, and nobody goes through those. The car park has its own.
		return may == one.CLOSED or (one == yards and _walled(p, r, previous))
	var forecourt := absf(s - shop_s) < 18
	var pier := absf(s - pier_s) < 24
	if x < -rail - r and pier and local.x > -kerb - 3.0:
		return false
	if not over_rail and absf(x + rail) < r + 0.11 and _rail[floori(s - data.start)]:
		return true
	if absf(x) > kerb - 0.5:
		if forecourt and kiosk(p * shop, r):
			return true
		if _walled(p, r, previous): return true
	if r <= 0.5 and x < -kerb - 0.5 and is_finite(beach_y(s,x)):
		return false
	# Keep the unsurveyed edges and the deep-water boundary closed.
	return x > ((23.0 + frontage) if forecourt else kerb + 2.7) - r or x < -(kerb + (3.0 if pier else 2.7)) + r


# Whether a circle is in a house, a trunk or a pole. Who is in one already may go away from its middle.
func _walled(p: Vector3, r: float, previous := Vector3.INF) -> bool:
	for wall in walls.get(floori(p.x / 32), []):
		var q: Vector3 = p * wall[0]
		if absf(q.x) >= wall[1] + r or absf(q.z) >= wall[2] + r: continue
		if previous.is_finite():
			var old: Vector3 = previous * wall[0]
			if absf(old.x) < wall[1] + r and absf(old.z) < wall[2] + r and q.length_squared() > old.length_squared(): continue
		return true
	return false


func on_deck(p: Vector3) -> bool:
	var q := p * deck
	return q.z >= -7 and absf(q.x) <= 19


# The highest drawn surface under a corridor point, baked from the section
# meshes by godot/footing.gd. NAN outside the grid or in a build without it.
func footing_y(s: float, lateral: float) -> float:
	if footing.is_empty(): return NAN
	var row := roundi((s - footing.start) / footing.step)
	var col := roundi((lateral - footing.lateral) / footing.pitch)
	if row < 0 or row >= footing.rows or col < 0 or col >= footing.width: return NAN
	var width:=int(footing.width)
	var index:=(row*width+col)*2
	var mm: int = footing.samples.decode_s16(index)
	# Ignore a one-sample expansion seam between raised slabs.
	if col>0 and col+1<width and mm<0:
		var lip:=mini(footing.samples.decode_s16(index-2),footing.samples.decode_s16(index+2))
		if lip>=0: mm=lip
	return NAN if mm == -32768 else mm * 0.001


func floor_y(p: Vector3, hint: float) -> float:
	if home.floor_at(p): return home.frame.origin.y
	if on_deck(p):
		return 0.019
	var s := project(p, hint)
	var x := (p * frame(s)).x
	# Before the yards, whose ways in lie below the pavement that is drawn over them.
	if kerbs and absf(x) > kerb - 0.7:
		var stone := kerbs.height(p.x, p.z)
		# The road ends over the first metres of a gutter.
		if not is_nan(stone): return maxf(stone, footing_y(s, x) if stone < 0.0 and not is_nan(footing_y(s, x)) else stone) + SOLE
	if lots:
		var paved: float = lot_y(p)
		if not is_nan(paved): return paved + SOLE
	if absf(s - shop_s) < 16 and (p * shop).x > 14.7:
		return 0.066
	# Stand on the slab, kerb or shoulder that is drawn. The browser rules
	# below remain the answer wherever they agree with it, and wherever no
	# footing was baked. Comparisons with NAN are false, so they fall through.
	var drawn := footing_y(s, x) + SOLE
	if x < -kerb - 0.5:
		var sand := beach_y(s,x)
		if is_finite(sand): return drawn if drawn > sand + FOOTING_TOLERANCE else sand
	var rule := 0.019
	if s > 15480 and absf(x) > kerb + 0.15 and absf(x) < kerb + 2.7 and not (x < 0 and absf(s - pier_s) < 24):
		rule = 0.071
	return drawn if absf(drawn - rule) > FOOTING_TOLERANCE else rule


# Behind the pavement, among the parked cars.
func in_lot(p: Vector3) -> bool:
	return lots.any(func(one): return one.drives(p.x, p.z) and (p * frame(project(p))).x * one.side > 14.0)


# The car park's ground, NAN beside it. Where it lies within a centimetre of the road it counts as the road, so that nobody stumbles over the seam between them.
func lot_y(p: Vector3) -> float:
	var paved := NAN
	for one in lots:
		paved = one.height(p.x, p.z)
		if not is_nan(paved): break
	return paved * smoothstep(0.0101, 0.04, absf(paved))


# Where a car's wheels stand: the road is flat, the car park beside it is not. Over a kerb its two sides, or its axles, go up one after the other, and its middle with them all the while,
# and likewise where a kerb ends. `hint` is a station near by, for who has one.
func car_y(p: Vector3, hint := 0.0) -> float:
	var paved := lot_y(p)
	if is_nan(paved): paved = 0.0
	if not kerbs: return paved
	var s := project(p, hint)
	var x := (p * frame(s)).x
	if absf(x) < kerb - RISE: return paved
	var run := []
	var inside := -RISE
	for one in kerbs.plan.sides["left" if x < 0.0 else "right"].runs:
		var deep := minf(s - one[0], one[1] - s)
		if deep > inside:
			inside = deep
			run = one
	if run.is_empty(): return paved
	# The kerb's own stations, which are a hand's breadth off ours after three kilometres.
	var over := kerbs.at(clampf(s, run[0] + 0.1, run[1] - 0.1), -signf(x) * maxf(absf(x), kerb + RISE + 0.4))
	var top := kerbs.height(over.x, over.y)
	if is_nan(top): return paved
	if inside > -0.2 and inside < RISE:
		# What lies beyond the end, for a car park may begin right there, or a hand's breadth further.
		paved = lot_y(frame(run[0] - 0.2 if s - run[0] < run[1] - s else run[1] + 0.2) * Vector3(x, 0, 0))
		if is_nan(paved): paved = 0.0
	return lerpf(paved, maxf(top, 0.0) * smoothstep(kerb - RISE, kerb + RISE, absf(x)), smoothstep(-RISE, RISE, inside))


# Circle versus the same body rectangle used by traffic. Use a signed
# distance so a previously overlapping save can back out of contact.
func post_gap(car: Transform3D, post: Vector4) -> float:
	var local := Vector3(post.x,0,post.y)*car
	var q := Vector2(absf(local.x)-1.02,absf(local.z)-2.4)
	return q.max(Vector2.ZERO).length()+minf(0.,maxf(q.x,q.y))-post.z


func _near(p: Vector3) -> Array:
	return _posts_near.get(Vector2i(floori(p.x / 16.0), floori(p.z / 16.0)), [])


func hits_post(car: Transform3D, previous = null) -> bool:
	for post in _near(car.origin):
		var gap := post_gap(car,post)
		if gap >= 0.: continue
		if previous == null: return true
		# An old save can place a shaft inside the car. Permit only
		# outward motion, including along a flat side of the rectangle.
		var old_gap := post_gap(previous,post)
		if gap > old_gap: continue
		var base := Vector3(post.x,0,post.y)
		# Allow sub-millimetre roundoff along a flank only for an existing overlap.
		if old_gap < 0. and gap >= old_gap - .0003 and car.origin.distance_squared_to(base) > previous.origin.distance_squared_to(base):
			continue
		return true
	return false


func body_clear(car: Transform3D, s: float, previous = null) -> bool:
	if hits_post(car,previous): return false
	for z in [0.0, 1.38, -1.38]:
		if blocked(car.origin + car.basis.z * z, 1.02, s, false, Vector3.INF, false):
			return false
	return true


func seat_at(pos: Vector3) -> Dictionary:
	var p := pos * deck
	var yaw: float = data.deck.yaw
	if absf(p.x) >= BENCH_OFFSET - 0.95 and absf(p.x) <= BENCH_OFFSET + 1.3:
		for row in data.deck.rows:
			if absf(p.z - row) <= 1.61:
				var side := signf(p.x)
				var z: float = row + (0.61 if p.z > row else -0.61)
				# Backs to the walkway, faces to the sea.
				return {
					"at": deck * Vector3(side * (BENCH_OFFSET - LEAN), 0, z),
					"facing": yaw - side * PI / 2,
					"cam": yaw - side * PI / 2 + 0.42
				}
	for a in data.deck.benches:
		if p.x > a.x + 0.4 and p.x < a.x + 1.67 and absf(p.z - a.z) < 1.36:
			var z: float = a.z + (0.61 if p.z > a.z else -0.61)
			return {"at": deck * Vector3(a.x + LEAN, 0, z), "facing": yaw + PI / 2, "cam": yaw + PI / 2}
	for a in data.deck.tables:
		for side: float in a.seats:
			var z: float = a.z + side * 1.12
			if Vector2(p.x - a.x, p.z - z).length() < 1.22:
				return {
					"at": deck * Vector3(a.x, 0, z),
					"facing": yaw + (PI if side < 0 else 0),
					"cam": yaw + 1.48
				}
	p = pos * shop
	if p.x >= 15 and p.x <= 16.62 and absf(p.z) <= 6.59:
		for table in [-5.5, -2.8, 2.8, 5.5]:
			var side := signf(p.z - table)
			if table == 2.8 and side > 0:
				continue  # Occupied by the Moonbucks regular.
			var z: float = table + 0.87 * side
			if Vector2(p.x - 16, p.z - z).length() < 1.12:
				yaw = shop.basis.get_euler().y
				return {
					"at": shop * Vector3(16, 0.066, z),
					"facing": yaw + (0 if side > 0 else PI),
					"cam": yaw + PI / 2
				}
	return {}
