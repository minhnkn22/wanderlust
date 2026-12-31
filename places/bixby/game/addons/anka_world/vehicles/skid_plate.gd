extends RefCounted
## Bent shields behind the front hubs and ahead of the rear hubs. Compression
## pulls the outer fastener through the plate. Each strip pivots at the inner
## end. Only a supported tip sliding on a static road can dissipate energy.
const LENGTH := .63
const WIDTH := .25
const HEIGHT := .185
var strips := []
var drag := 0. # N, sum of tangential forces
var work := 0. # J dissipated since spawn/restore
var point := Vector3.ZERO # world point of strongest contact
var loaded := 0
var _ray := PhysicsRayQueryParameters3D.new()
var _dirty := false
var _material: StandardMaterial3D

func bind(shell: RigidBody3D, wreck, axle: float, track: float, mask: int) -> void:
	_ray.collision_mask = mask
	_ray.exclude = [shell.get_rid()]
	for end in [-1.,1.]:
		for side in [-1.,1.]:
			var p := Vector3(side*track*.335, HEIGHT, end*(axle*.5-LENGTH*.68))
			strips.append({"at":p, "end":end, "sag":0., "root":p, "tip":p, "mesh":null})
	wreck.changed.connect(mark)
	mark()

func mark() -> void:
	_dirty = true

func sample(wreck) -> void:
	if not wreck or not wreck.sections or wreck.whole():
		if loaded:
			for strip in strips:
				if strip.mesh: strip.mesh.visible = false
		loaded = 0
		drag = 0.
		work = 0.
		_dirty = false
		return
	if not _dirty: return
	_dirty = false
	loaded = 0
	for strip in strips:
		var pin: Vector3 = strip.at
		var toe: Vector3 = pin + Vector3.BACK*strip.end*LENGTH
		var bend: Vector3 = wreck.sections.offset(toe)
		var shift: Vector3 = wreck.sections.offset(pin)
		var shortening := maxf(0., (shift.z-bend.z)*strip.end)
		var shear := absf(shift.x-bend.x)
		var rise := absf(bend.y-shift.y)
		# A retained strip is rigid until its clips tear. A bent attachment
		# then lets the loose end hang. Rates are gameplay estimates.
		var strain := shortening + .66*shear + .85*rise
		var sag := .36*smoothstep(.026,.113,strain)
		strip.sag = sag
		strip.root = pin+shift
		if sag>.001: loaded += 1
		elif strip.mesh: strip.mesh.visible = false

static func friction(speed: float, flex: float, inverse: float, dt: float) -> float:
	if speed<.02 or flex<=0. or dt<=0. or inverse<=0.: return 0.
	# One quarter of the effective stopping impulse per strip. Even four
	# coincident contacts cannot reverse local slip in one step.
	return minf(.48*minf(950., 8100.*flex), .25*speed/(dt*inverse))

func solve(state: PhysicsDirectBodyState3D, wreck) -> void:
	sample(wreck)
	drag = 0.
	if not loaded: return
	var t := state.transform
	var centre := t * state.center_of_mass_local
	var strongest := 0.
	for strip in strips:
		var sag: float = strip.sag
		if sag<=.001: continue
		var pin: Vector3 = strip.root
		var horizontal := sqrt(LENGTH*LENGTH-sag*sag)
		var foot: Vector3 = pin + Vector3.BACK*strip.end*horizontal
		strip.tip = foot - Vector3.UP*sag
		if t.basis.y.y<.48: continue
		_ray.from = t * (foot + Vector3.UP*.14)
		_ray.to = t * strip.tip
		var hit := state.get_space_state().intersect_ray(_ray)
		if not hit or not hit.collider is StaticBody3D or hit.normal.dot(t.basis.y)<.6: continue
		var flex := minf(sag, _ray.to.distance_to(hit.position))
		strip.tip = foot - Vector3.UP*(sag-flex)
		var arm: Vector3 = hit.position-centre
		var slip: Vector3 = (state.linear_velocity+state.angular_velocity.cross(arm)).slide(hit.normal)
		var speed := slip.length()
		var direction := slip.normalized()
		var r := arm.cross(direction)
		var inverse := state.inverse_mass+r.dot(state.inverse_inertia_tensor*r)
		var force := friction(speed,flex,inverse,state.step)
		if force<=0.: continue
		state.apply_force(-direction*force,hit.position-t.origin)
		drag += force
		work += force*speed*state.step
		if force>strongest:
			strongest = force
			point = hit.position

func place(shell: RigidBody3D) -> void:
	if not loaded: return
	for strip in strips:
		if strip.sag<=.001: continue
		var part: MeshInstance3D = strip.mesh
		if not part:
			if not _material:
				_material = StandardMaterial3D.new()
				_material.albedo_color = Color("555860")
				_material.metallic = .72
				_material.roughness = .48
			part = MeshInstance3D.new()
			part.mesh = BoxMesh.new()
			part.material_override = _material
			shell.add_child(part)
			strip.mesh = part
		part.visible = true
		var axis: Vector3 = strip.tip-strip.root
		part.position = (strip.tip+strip.root)*.5
		part.rotation.x = atan2(-axis.y*strip.end,absf(axis.z))
		part.scale = Vector3(WIDTH,.018,maxf(.01,axis.length()))
