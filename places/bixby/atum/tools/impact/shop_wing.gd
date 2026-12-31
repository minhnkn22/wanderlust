extends "urban_front.gd"
## Mercado's short coffee and bakery spans. Each bears on one inner column
## and the fixed outer return. A common floor ties each to the main lintel.
## The four courses use Breakable. The two decks, parapet and trim are
## pre-built Jolt bodies so losing a support requires no new deck meshes.
## Dimensions come from Store's existing shell. Resistances, load sharing,
## staged joint travel and secondary velocities are gameplay estimates.

const WIDTH:=2.37 # metres between side bearings
const PRESSURE_LIMIT:=280000. # J/m²
const CAR_WORK:=320000. # J of normal work on the wider masonry
const RESERVE:=1.74 # capacity relative to a single, healthy side reaction
const MIDDLE_SHARE:=.42 # fraction of centre reaction carried through slab ties
const FLOW:=2.5 # overload strain per second
var index:int
var side:float
var damage:=0.
var failed:=false
var stage:=0
var decks:Array[RigidBody3D]=[]
var _shop:Node3D
var _drop:=0.
var _speed:=0.
var _pulse:=Vector3.ZERO
var _tint:StandardMaterial3D

func _init(shop:Node3D, i:int) -> void:
	_shop=shop
	index=i
	side=2.*i-1.
	var blocks:=[]
	for j in 4:
		blocks.append(shop._part(Vector3(side*3.10,.375+.75*j,-.16),Vector3(.68,.75,.32)))
	super("brick",blocks,529+i)
	bearing_x=3.10
	bearing_half=.35
	bearing_hit=_hit
	layer=4|8 # car probes and solid-cover/handhold queries
	mask=shop.MASK
	fixed=func(p): return p.y<.006
	_tint=shop._mat("c77951").duplicate()
	skin=_tint
	inside=shop._mat("af7351")
	broke.connect(shop._broke)

# Positions are in the unrotated shop's frame. Leave assembly clearances
# between floor, wall, outer return, sign and existing centre masonry.
func assemble() -> void:
	var lower:=_section(3.93,3.57,-.155,2.37,1.12,.30,"c47b55")
	_detail(lower,4.27,4.12,.096,1.76,.137,.28,_shop.STONE)
	_detail(lower,4.26,3.84,.11,2.39,.092,.26,_shop.STONE)
	# Fascia, suspended shop light and glazing bars follow their lintels.
	_detail(lower,4.27,2.76,.044,1.82,.072,.12,_shop.JADE)
	_detail(lower,4.27,1.56,.044,.047,2.4,.13,_shop.INK)
	_detail(lower,3.41,1.5,.018,.088,2.48,.17,_shop.JADE)
	_detail(lower,4.25,2.40,-.46,1.19,.15,.086,"+ffc26b")
	for x in [3.76,4.74]:
		_detail(lower,x,2.715,-.46,.032,.51,.024,_shop.INK)
	_shop._word(lower,Vector3(side*4.25,2.02,-.46)-lower.position,
		"COFFEE" if side<0 else "BAKERY",.218,"ffcf74")
	_section(3.93,3.31,-1.67,2.37,.21,2.68,"c4ad92")
	var jamb:=_section(3.10,4.965,-.155,.68,1.64,.30,"c77951")
	for j in 3: _detail(jamb,3.10,4.4+j*.46,.025,.686,.024,.07,"975136")
	_detail(jamb,3.41,5.,.018,.10,1.61,.17,_shop.INK)
	var crown:=_section(3.93,6.36,-.155,2.37,1.12,.30,"bf724d")
	_detail(crown,4.27,5.82,.096,1.76,.137,.28,_shop.STONE)
	_detail(crown,3.93,6.98,-.032,2.40,.24,.42,_shop.STONE)
	_detail(crown,3.93,6.69,.041,2.40,.097,.21,_shop.STONE)
	_detail(crown,4.27,5.55,.044,1.82,.072,.12,_shop.JADE)
	_detail(crown,4.27,4.98,.044,.047,1.62,.13,_shop.INK)
	for j in 5:
		_detail(crown,4.72+j*.085,4.97,-.24,.062,1.61,.10,"d8c196" if j%2 else "bda884")
	_section(3.93,6.78,-1.67,2.37,.23,2.68,"8d8178")

func _section(x:float,y:float,z:float,w:float,h:float,d:float,tint:String) -> RigidBody3D:
	var slab:=d>1.
	var kg:=w*h*d*(2150. if slab else 1420.)
	var panel:RigidBody3D=_shop._body(Vector3(side*x,y,z),Vector3(w,h,d),tint,kg,true)
	panel.set_meta("surface","concrete" if slab else "brick")
	panel.collision_layer=8
	panel.angular_damp=.8
	decks.append(panel)
	return panel

func _detail(body:RigidBody3D,x:float,y:float,z:float,w:float,h:float,d:float,tint:String) -> void:
	_shop._mesh(body,Vector3(side*x,y,z)-body.position,Vector3(w,h,d),tint)

func _hit(_i:int,at:Vector3,work:float) -> bool:
	if work>=CAR_WORK*.04 and not failed:
		_load(work/CAR_WORK,at,-global_basis.z*minf(3.,sqrt(work/CAR_WORK)))
		_shop._broke(at,"brick",work*.025,0)
	# No extra press on the car here. The solver still meets the surviving
	# column or its released courses and exchanges momentum at contact.
	return false

func pressure(at:Vector3,radius:float,energy:float,exposure:Callable) -> void:
	if failed: return
	# End the cover query just outside the column on the incident face.
	var local:=to_local(at)
	var nearest:=local.clamp(Vector3(side*3.1-.34,0.,-.32),Vector3(side*3.1+.34,3.,0.))
	var here:=to_global(nearest)
	var ray:=here-at
	var incident:float=_shop._pressure(energy,radius,ray)*_shop._exposure(exposure,here-ray.normalized()*.012)
	if incident<.15*PRESSURE_LIMIT: return
	_load(incident/PRESSURE_LIMIT,here,ray.normalized()*minf(4.,sqrt(incident*.000008)))

func _load(amount:float,at:Vector3,kick:Vector3) -> void:
	damage=minf(1.,damage+amount)
	_colour()
	if damage<1.: return
	failed=true
	layer=16
	loosen(func(_b): return true)
	_pulse=kick
	_shop._broke(at,"brick",2450.,4)
	_shop.bay_failed.emit(index,at)
	# Losing this bearing transfers a portion of the short span reaction
	# onto its neighbour before the lower slab separates.
	if not _shop.collapsed and _shop.stress[index]<1.:
		var neighbour:=to_global(Vector3(side*2.55,1.25,-.18))
		_shop._bearing_hit(index,neighbour,_shop.CAR_LIMIT*MIDDLE_SHARE*WIDTH/5.1)
	if _shop.collapsed: _shop._tear()

func _colour() -> void:
	_tint.albedo_color=Color("c77951").darkened(.34*damage)

func advance(dt:float) -> void:
	if stage>=3: return
	if not failed:
		# Reaction is proportional to tributary span under uniform load.
		# On loss of the adjoining pier part of the centre reaction passes
		# through the shared deck. Integrate only actual overload.
		var reaction:=1.
		if _shop.stress[index]>=1.: reaction+=MIDDLE_SHARE*5.1/WIDTH
		var excess:=reaction-RESERVE*(1.-damage)
		if excess>0.:
			_load(excess*FLOW*dt,to_global(Vector3(side*3.1,2.95,-.16)),global_basis.z*.92)
		return
	# Integrate the free drop of the lost bearing. Once the assumed
	# connection clearances run out the pieces move only under Jolt.
	_speed+=9.81*dt
	_drop+=_speed*dt
	if stage==0 and _drop>=.018:
		for course in chunks:
			if is_instance_valid(course) and not course.held:
				# The second course at bumper height takes the largest share.
				var y:=to_local(course.middle()).y
				var scale_by:=1.9 if absf(y-1.125)<.35 else .42
				course.apply_central_impulse(_pulse*course.mass*scale_by)
		_release(0,2)
		_shop.panes[1+index*2].loosen(func(_b): return true)
		for board in _shop.boards.slice(index*3,index*3+3): board.freeze=false
		_shop.shades[index].freeze=false
		stage=1
	if stage==1 and _drop>=.14:
		_release(2,3)
		_shop.panes[2+index*2].loosen(func(_b): return true)
		stage=2
	if stage==2 and _drop>=.52:
		_release(3,5)
		stage=3

func _release(first:int,end:int) -> void:
	for j in range(first,end):
		var body:=decks[j]
		body.collision_layer=16
		body.freeze=false
		# More of the inner end's bearing is lost. Apply a small eccentric
		# downward impulse allowing the near end to pitch into the opening.
		var arm:=global_basis*Vector3(-side*.28,0.,.04)
		var start:=Vector3.DOWN*minf(.58,_speed*.26)+_pulse*.18
		body.apply_impulse(body.mass*start,arm)
	_shop._broke(decks[first].global_position,"brick",1800.,end-first)

func snapshot() -> Dictionary:
	return {"damage":damage,"stage":stage,"drop":_drop,"speed":_speed,"pulse":_pulse,"support":_shop._groups(self)}

func restore_span(data:Dictionary) -> void:
	damage=data.damage
	failed=damage>=1.
	stage=data.stage
	_drop=data.drop
	_speed=data.speed
	_pulse=data.pulse
	_colour()
	if failed: layer=16
	_shop._restore_wall(self,data.support)
	if failed: loosen(func(_b): return true)
	for body in decks:
		if not body.freeze: body.collision_layer=16
