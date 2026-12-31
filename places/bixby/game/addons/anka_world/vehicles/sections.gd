extends RefCounted
## Reduced frame model. Two crush rails in each end feed the stronger
## left/right members of the safety cell. All loads are body-local.
## Estimate parameters and derivation in sections.md. SI throughout.
const END_A := 145000. # N per front rail
const END_B := 2370000. # N/m
const CELL_A := 435000.
const CELL_B := 4610000.
const MAX_END := .232
const MAX_CELL := .105
const MAX_SHEAR := .168
const SPAN := .76 # rail separation, fraction of body width

var front := 0.
var rear := 0.
var cabin := 0.
var twist := 0.
var work := 0. # joules spent here, excludes the existing vertical solver
var _origin: Vector3
var _size: Vector3
# Each pair is left then right. Front, rear and shared safety cell.
var _axial := PackedFloat64Array()
var _shear := PackedFloat64Array()
var _bend := Vector4.ZERO
var _rails := Vector4.ZERO
var _cell_front := Vector2.ZERO # share of centre shortening from nose loads
var _ends := PackedVector3Array()
var _cell := PackedVector3Array()


func _init(form: Dictionary) -> void:
	_origin = form.from
	_size = form.size
	_axial.resize(6)
	_shear.resize(6)
	_ends.resize(4)
	_cell.resize(4)


func clear() -> void:
	_axial.fill(0.)
	_shear.fill(0.)
	_bend = Vector4.ZERO
	_rails = Vector4.ZERO
	_cell_front = Vector2.ZERO
	work = 0.
	_refresh()


func state() -> Dictionary:
	return {"axial":_axial.duplicate(), "shear":_shear.duplicate(), "bend":_bend, "near":_cell_front, "work":work}


func restore(data: Dictionary, rails: Vector4) -> void:
	if data.get("axial",[]).size()==6 and data.get("shear",[]).size()==6:
		for i in 6:
			_axial[i] = clampf(data.axial[i], 0., MAX_CELL if i>=4 else MAX_END)
			_shear[i] = clampf(data.shear[i], 0., MAX_SHEAR)
		_bend = data.get("bend", Vector4.ZERO)
		_cell_front = data.get("near", Vector2.ZERO)
		work = data.get("work", 0.)
	floor_load(rails)


func floor_load(rails: Vector4) -> void:
	# ShellLoad pays for this stroke. Use its four displacements directly.
	_rails = rails
	_refresh()


# Two hardening members in series. Subject to the same peak force, the
# weaker one yields first. The other takes some stroke once it too yields.
# The force that exhausts E joules solves E = sum((F² - Fi²) / (2 Bi))
# for members which have yielded and have remaining travel.
func _shorten(i: int, energy: float, lever: float) -> float:
	if energy <= 0.: return 0.
	var c := 4 + i%2
	var rate := END_B if i<2 else 1.42*END_B
	var base := END_A if i<2 else 1.18*END_A
	var f := base + rate*_axial[i]
	var g := CELL_A + CELL_B*_axial[c]
	var fm := base + rate*MAX_END
	var gm := CELL_A + CELL_B*MAX_CELL
	var room := maxf(0., (fm*fm - f*f)/(2.*rate))
	var safe := maxf(0., (gm*gm - g*g)/(2.*CELL_B))
	var paid := minf(energy, room+safe)
	if paid <= 0.: return 0.
	var both := (2.*paid + f*f/rate + g*g/CELL_B) / (1./rate + 1./CELL_B)
	var split := (both-f*f)/(2.*rate)
	var first := clampf(split, maxf(0.,paid-safe), minf(paid,room))
	var stroke := (sqrt(f*f + 2.*first*rate)-f)/rate
	var middle := (sqrt(g*g + 2.*(paid-first)*CELL_B)-g)/CELL_B
	_axial[i] += stroke
	_axial[c] += middle
	if i<2: _cell_front[i] += middle
	# Off-height compression leaves a hinge rotation at the bulkhead.
	_bend[i] += stroke*lever
	return paid


func _side(i: int, energy: float, lever: float) -> float:
	if energy <= 0.: return 0.
	var rate := 2.15e6 if i>=4 else 1.14e6
	var base := 128e3 if i>=4 else 68e3
	var force := base+rate*_shear[i]
	var peak := base+rate*MAX_SHEAR
	var paid := minf(energy,maxf(0.,(peak*peak-force*force)/(2.*rate)))
	var stroke := (sqrt(force*force+2.*rate*paid)-force)/rate
	_shear[i] += stroke
	if i<4: _bend[i] += stroke*lever
	return paid


## Return the work to deduct from this press. Only the horizontal part of
## a structural impact loads these members. The skin receives all overflow.
func absorb(at: Vector3, way: Vector3, half_width: float, energy: float) -> float:
	if energy<=0. or not is_finite(energy): return 0.
	var uv := (at-_origin)/_size
	var n := way.normalized()
	var budget := energy * .25
	var paid := 0.
	var lever := clampf((at.y-.44)*.84,-.31,.39)
	if absf(n.z)>.001:
		var end := 0 if n.z>0. else 2
		# Centroid of the clipped contact span relative to both rails.
		var radius := half_width/_size.x
		var centre := .5*(clampf(uv.x-radius,0.,1.)+clampf(uv.x+radius,0.,1.))
		var right := lerpf(.065,.935,smoothstep(.12,.88,centre))
		var axial := budget*n.z*n.z
		paid += _shorten(end,axial*(1.-right),lever)
		paid += _shorten(end+1,axial*right,lever)
	if absf(n.x)>.001:
		var side := 0 if n.x>0. else 1
		var radius := half_width/_size.z if absf(n.x)>absf(n.z) else 0.
		var centre := .5*(clampf(uv.z-radius,0.,1.)+clampf(uv.z+radius,0.,1.))
		var nose := 1.-smoothstep(.12,.42,centre)
		var tail := smoothstep(.58,.88,centre)
		var lateral := .48*budget*n.x*n.x
		paid += _side(side,lateral*nose,lever)
		paid += _side(side+2,lateral*tail,lever)
		paid += _side(side+4,lateral*(1.-nose-tail),lever)
	if paid>0.:
		work += paid
		_refresh()
	return paid


func _refresh() -> void:
	var rise := _bend+_rails
	twist = atan2(rise.y-rise.x,SPAN*_size.x)-atan2(rise.w-rise.z,SPAN*_size.x)
	front = 0.
	rear = 0.
	cabin = 0.
	for i in 4:
		var side := i%2
		var sign_x := 1. if side==0 else -1.
		var sign_z := 1. if i<2 else -1.
		var c := 4+side
		var shift := _cell_front[side] if i<2 else (_cell_front[side]-_axial[c])
		_cell[i] = Vector3(_shear[c]*sign_x,.16*rise[i],shift)
		var stroke := Vector3(_shear[i]*sign_x,rise[i],_axial[i]*sign_z)
		_ends[i] = stroke+Vector3(_cell[i].x*.35,0.,shift)
		if i<2: front = maxf(front,stroke.length())
		else: rear = maxf(rear,stroke.length())
		cabin = maxf(cabin,Vector2(_axial[c],_shear[c]).length())


# Interpolate the two stations bracketing a longitudinal sample. The
# underfloor is connected through the two cell sills at 30 and 70%.
func _station(z: float, side: int) -> Vector3:
	if z<.30: return _ends[side].lerp(_cell[side],maxf(z-.13,0.)/.17)
	if z>.70: return _cell[side+2].lerp(_ends[side+2],minf(1.,(z-.70)/.22))
	return _cell[side].lerp(_cell[side+2],(z-.30)/.40)


# Horizontal crush transfers across the sill, then fades into the pillars.
func transfer(y: float) -> float:
	return 1. - .88 * smoothstep(.78,1.31,y)


## Local displacement, including vertical rail loads. Already in Wreck.at().
func offset(at: Vector3) -> Vector3:
	var uv := (at-_origin)/_size
	var result := _station(uv.z,0).lerp(_station(uv.z,1),clampf((uv.x-.12)/SPAN,0.,1.))
	var scale := transfer(at.y)
	return result*Vector3(scale,1.,scale)


## The structural displacement acts on each whole transverse slice. This
## preserves cabin height while the independent roof load reduces headroom.
func apply_field(field: PackedFloat32Array, n: Vector3i) -> void:
	var scale := PackedFloat32Array()
	for iy in n.y: scale.append(transfer(_origin.y+_size.y*float(iy)/(n.y-1)))
	for iz in n.z:
		var z := float(iz)/(n.z-1)
		var left := _station(z,0)
		var right := _station(z,1)
		if left==Vector3.ZERO and right==Vector3.ZERO: continue
		for ix in n.x:
			var v := left.lerp(right,clampf((float(ix)/(n.x-1)-.12)/SPAN,0.,1.))
			var k := 4*(ix + iz*n.y*n.x)
			for iy in n.y:
				field[k] += v.x*scale[iy]
				field[k+1] += v.y
				field[k+2] += v.z*scale[iy]
				k += 4*n.x
