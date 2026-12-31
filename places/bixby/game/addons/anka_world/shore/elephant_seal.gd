extends RefCounted
## Northern elephant seal in local metres. +X runs from paired hind flippers to nose.
## See README for the measured specimen and the estimated sections between landmarks.
const SIDES := 16
const GUT := 8
const NECK := 18
const LENGTH := 4.40
const HALF_SPAN := 2.54  # includes .68 m of hind flipper
var _v := PackedVector3Array()
var _n := PackedVector3Array()
var _ink := PackedColorArray()
var _joint := PackedVector2Array()
var _indices := PackedInt32Array()


static func build(bull: bool) -> ArrayMesh:
	var form := load("res://addons/anka_world/shore/elephant_seal.gd").new() as RefCounted
	return form._draw(bull)


func _draw(bull: bool) -> ArrayMesh:
	# Stations [length, elevation, vertical radius, horizontal radius, lateral offset].
	# The underside enters the sand a few centimetres at rest.
	_sweep([
		[-1.86,.12,.045,.08], [-1.8,.13,.086,.135], [-1.71,.135,.113,.159],
		[-1.57,.15,.14,.20], [-1.32,.19,.21,.28], [-1.04,.26,.29,.36],
		[-.65,.334,.366,.448], [-.22,.371,.405,.508], [.15,.378,.421,.531],
		[.48,.373,.413,.522], [.78,.365,.393,.51], [1.02,.356,.374,.472],
		[1.14,.344,.355,.446], [1.23,.331,.321,.414], [1.28,.323,.321,.416],
		[1.39,.313,.29,.364], [1.44,.308,.295,.372], [1.535,.296,.248,.313],
		[1.62,.283,.236,.298], [1.72,.277,.239,.29], [1.83,.27,.25,.286],
		[1.95,.261,.24,.275], [2.05,.247,.211,.25], [2.15,.225,.17,.221],
		[2.26,.2,.145,.183], [2.38,.2,.119,.139], [2.455,.21,.077,.092],
		[2.48,.21,.029,.034]
	], SIDES, 1.0)
	if bull:
		# The trunk folds over the upper lip.
		_sweep([[1.99,.391,.084,.13], [2.1,.424,.116,.156], [2.2,.449,.131,.152],
			[2.28,.443,.13,.136], [2.34,.421,.104,.117], [2.38,.397,.121,.13],
			[2.421,.35,.135,.125], [2.456,.29,.141,.123], [2.503,.241,.115,.112],
			[2.54,.201,.067,.089]], 12, .73)
	else:
		_sweep([[2.22,.26,.074,.129], [2.355,.26,.088,.132],
			[2.462,.263,.073,.1], [2.53,.268,.043,.069]], 10, .78)
	for s: float in [-1.,1.]:
		# Paired lobes of each web extend beyond its shorter middle digits.
		_sweep([[-2.358,.077,.025,.121,.212*s], [-2.177,.095,.042,.15,.185*s],
			[-1.965,.119,.067,.128,.13*s], [-1.79,.126,.075,.106,.105*s],
			[-1.63,.14,.063,.077,.102*s]], 10, .55, 1.)
		for i in 5:
			var z := (.093 + .059 * i) * s
			var x := -2.387 - .038 * pow(i - 2, 2)
			_sweep([[x,.078,.012,.013,z], [x+.055,.08,.026,.034,z],
				[-2.302,.082,.028,.04,z*.965], [-2.19,.093,.018,.031,z*.91]], 6, .48, 1.)
		# Fore flippers trail back from the shoulder, with a slight fold at the wrist.
		_sweep([[.56,.069,.027,.026,.596*s], [.602,.084,.05,.056,.589*s],
			[.773,.121,.103,.078,.563*s], [.893,.169,.119,.078,.523*s],
			[.955,.209,.108,.071,.484*s], [1.031,.234,.112,.083,.433*s],
			[1.084,.24,.084,.075,.383*s]], 10, .59, 2.)
		# Whisker pads, eye sockets, dark eyes and crescent nostrils.
		_pad(Vector3(2.281,.206,.109*s), Vector3(.168,.105,.093), 1.12)
		_pad(Vector3(2.081,.309,.221*s), Vector3(.092,.066,.035), .54)
		_pad(Vector3(2.109,.315,.243*s), Vector3(.043,.029,.018), .045)
		_pad(Vector3(2.528,.194 if bull else .277,.049*s), Vector3(.018,.034,.019), .075)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _v
	arrays[Mesh.ARRAY_NORMAL] = _n
	arrays[Mesh.ARRAY_COLOR] = _ink
	arrays[Mesh.ARRAY_TEX_UV] = _joint
	arrays[Mesh.ARRAY_INDEX] = _indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _pad(p: Vector3, r: Vector3, tone: float) -> void:
	var stations := []
	for j in 5:
		var x := cos(2.91 - j * .67)
		var scale := sqrt(1 - x*x)
		stations.append([p.x + r.x*x, p.y, r.y*scale, r.z*scale, p.z])
	_sweep(stations, 8, tone)


func _sweep(rows: Array, sides: int, tone: float, joint := 0.) -> void:
	var base := _v.size()
	for row: Array in rows:
		var z: float = row[4] if row.size() > 4 else 0.
		for i in sides:
			var theta := TAU * i / sides
			var h := sin(theta)
			_v.append(Vector3(row[0], row[1] + h*row[2], z + cos(theta)*row[3]))
			var tint := tone * (.86 + .11 * h)
			_ink.append(Color(tint, tint, tint))
			_joint.append(Vector2(joint, 0.))
	for j in rows.size():
		for i in sides:
			var start := base + j*sides
			var a := start + i
			var d := start + (i + 1) % sides
			var along := _v[a if j+1 == rows.size() else a+sides] - _v[a if j == 0 else a-sides]
			var around := _v[d] - _v[start + (i + sides - 1) % sides]
			_n.append(along.cross(around).normalized())
			if j > 0: _indices.append_array([a-sides,d-sides,a, d-sides,d,a])
	for end: int in [0, rows.size()-1]:
		# Separate flat cap normals keep the extremities rounded.
		var offset := _v.size()
		for i in sides:
			var j := base + end*sides + i
			_v.append(_v[j])
			_n.append(Vector3.LEFT if end == 0 else Vector3.RIGHT)
			_ink.append(_ink[j])
			_joint.append(_joint[j])
			if i < 2: continue
			if end == 0: _indices.append_array([offset, offset+i, offset+i-1])
			else: _indices.append_array([offset, offset+i-1, offset+i])
