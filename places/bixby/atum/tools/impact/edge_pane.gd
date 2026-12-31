extends "res://addons/anka_world/breaking/pane.gd"
## Shop sash. Reuse the radial cuts and seams in Pane. After initial failure only
## pieces that still touch the frame can remain. No extra shapes or visual shell.
## The grip of the glazing bead and clearance below are gameplay estimates.
const GRIP := 24. # J to tear out one remaining shard
const CLEARANCE := 1.16 # half-width of the opening swept by a vehicle
const HEADROOM := 1.85
const EDGE := .005

func _init(size := Vector2(1.5, 1.), seed := 0) -> void:
	super(size, seed)
	immediate_opening = true


func _shake(plans: Array, chunk: Node, spot: Vector3, into: float, reach: float, push: Vector3, energy: float, from) -> bool:
	var intact:=not shattered
	var hit:=super._shake(plans,chunk,spot,into,reach,push,energy,from)
	if not hit or not intact or not shattered or not chunk.held: return hit
	# Pane has cut every bond and queued separation for the next physics step.
	# Preserve only small edge pieces, outside the footprint of the blow.
	var span:Vector3=parts[0].size
	for i in chunk.bits:
		var bit:=bits[i]
		var b:=bit.box
		var top:=b.end.y>=span.y-EDGE
		var jamb:=maxf(absf(b.position.x),absf(b.end.x))>=span.x*.5-EDGE
		if not top and not jamb: continue
		if b.size.length()>1.72: continue
		var gap:=absf(clampf(spot.x,b.position.x,b.end.x)-spot.x)
		if gap<CLEARANCE and b.position.y<HEADROOM: continue
		if b.grow(.32).has_point(spot): continue
		bit.fixed=true
	# Fine granules near the impact travel as a single cluster until
	# disturbed. Preserve the mass, edges and every convex collision cell.
	# No edge fragment may attach a moving chip to a standing jamb.
	for link in bonds:
		var a:=bits[link.a]
		var b:=bits[link.b]
		if a.fixed or b.fixed: continue
		if maxf(a.box.size.length(),b.box.size.length())<.135:
			link.harm=0.
	return true

func _harm(chunk: Node, at: Vector3, into: float, reach: float, push: Vector3, energy: float, from = null) -> bool:
	if not shattered or not chunk.held:
		return super._harm(chunk,at,into,reach,push,energy,from)
	if energy<GRIP: return false
	return dislodge(at,reach,push,energy)

# One release per held shard. Previously fallen pieces keep their velocity.
func dislodge(at:Vector3,reach:float,push:Vector3,energy:float) -> bool:
	if not shattered or energy<GRIP: return false
	var count:=0
	for piece in chunks:
		if not is_instance_valid(piece) or not piece.held: continue
		if piece.nearest(at).distance_to(at)>reach: continue
		for i in piece.bits:
			if not bits[i].fixed: continue
			bits[i].fixed=false
			count+=1
			_blows[piece]=[[at,push,reach,null]]
	if count: broke.emit(at,"glass",energy,count)
	return count>0

# Bumper sweeps miss low corners of glass caught under a wheel. Use the
# actual manifold to load the bead, even as the driver starts from rest.
# A 1 cm yield distance converts the normal load into estimated work.
func press(body:RigidBody3D,dt:float) -> void:
	if not shattered or not chunks or dt<=0.: return
	var state:=PhysicsServer3D.body_get_direct_state(body.get_rid())
	if not state: return
	for i in state.get_contact_count():
		var chip:=state.get_contact_collider_object(i) as Chunk
		if not chip or chip.thing!=self or not chip.held: continue
		var normal:=state.get_contact_local_normal(i)
		var impulse:=absf(state.get_contact_impulse(i).dot(normal))
		var work:=impulse*.01/dt
		if work>=GRIP and dislodge(state.get_contact_local_position(i),.14,-normal*minf(impulse,24.),work):
			return

func lose_frame() -> void:
	if not shattered: strike(to_global(parts[0].place.origin),Vector3.DOWN,release_energy)
	dislodge(to_global(parts[0].place.origin),6.,Vector3.DOWN,110.)

func remnant() -> Dictionary:
	var kept:=[]
	for i in range(1,bits.size()):
		if bits[i].fixed: kept.append(i)
	if kept.is_empty(): return {}
	return {"point":get_meta("first_crack"),"held":kept}

# Recut deterministically from the original point and seed. A save contains
# IDs only. The already fallen pieces belong to the inert scatter.
func restore_remnant(record:Dictionary) -> void:
	var raw=chunks[0]
	strike(to_global(record.point),-global_basis.z,crack_energy)
	shattered=true
	_blows.clear()
	for link in bonds: link.harm=INF
	for i in raw.bits: bits[i].fixed=i in record.held
	raw.bits.assign(raw.bits.filter(func(i): return bits[i].fixed))
	if raw.bits.is_empty():
		chunks.clear()
		raw.free()
	else:
		_part(raw,[])
