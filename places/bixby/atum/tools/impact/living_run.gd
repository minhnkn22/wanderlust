extends "trial.gd"
## A continuous drive on the existing Mercado block. The optional driver only
## operates the same three controls as a person. All damage comes from contact.
const EdgePane:=preload("edge_pane.gd")
const SAVE := "user://mercado-7.save"
const Barrier:=preload("barrier7.gd")
var barrier_mode:=0
var barrier:Barrier
const APPROACH := 0
const BACK_OUT := 1
const RETURN := 2
const PARK := 3
var launch_kmh := 120.
var brake_trial := false
var pass_x := .62
var entry_x := -1.22
var phase := APPROACH
var stopped := 0.
var trapped := false
var _held := 0.
var _tries := 0
var _rock := 0.
var reached := 0.
var withdrew := 0.
var shorted := false
var short_at := Vector3.ZERO
var stock := []
var lead:Chassis
var commuters := []
var blocked := 0
var first_heat := -1.
var closed := false
var cover:=preload("street_cover.gd").new(heat)

func _ready() -> void:
	mode="fuel"
	generation5=true
	living=true
	reactions.sight=true
	heat.scaled=true
	sounds.transmission=cover.transmission
	super._ready()
	shop.bay_failed.connect(func(_side,at): record("wing",at))
	for body in crowd:
		body.stumbled.connect(func(_by): record("stumble",body.who.position))
		body.fell.connect(func(): record("down",body.who.position))
	for light in street.get_children():
		if light is DirectionalLight3D:
			light.rotation_degrees=Vector3(-34.,24.,0.)
			light.light_color=Color("ffddaf")
			light.light_energy=1.55
		if light is WorldEnvironment:
			light.environment.ambient_light_color=Color("c3dcfa")
			light.environment.ambient_light_energy=.67
			light.environment.fog_density=.004
			light.environment.fog_light_color=Color("efc99d")
			light.environment.sky.sky_material.sky_top_color=Color("37689c")

func _fuel_scene() -> void:
	if barrier_mode:
		player=vehicle(RED,Vector3(entry_x,0.,58.),0.,launch_kmh/3.6,MODEL,2163.5)
		barrier=Barrier.new()
		barrier.position=Vector3(entry_x,0.,48.)
		barrier.build(barrier_mode,player.car.sheet.size[1])
		add_child(barrier)
	else:
		player=vehicle(RED,Vector3(entry_x,0.,58.),0.,launch_kmh/3.6)
	lead=vehicle("2e5879",Vector3(pass_x,0.,28.6),-.008,8.8)
	# The run-in is a T junction. Two drivers approaching from the left
	# can see the closing gap and each other. Their lane crosses the player.
	traffic=vehicle("dab779",Vector3(-34.,0.,6.62),-PI*.5,11.,VOLVO,2040.)
	commuters.append(traffic)
	commuters.append(vehicle("456556",Vector3(-48.,0.,6.62),-PI*.5,12.,ROVER,2350.))
	drum.position=Vector3(-2.86,.572,.89)
	add_child(drum)
	drum.ruptured.connect(detonate)
	heat.register(drum,"drum")
	second=preload("drum.gd").new()
	second.position=Vector3(-5.7,.575,1.18)
	second.freeze=true
	add_child(second)
	heat.register(second,"drum")
	# Shelved packing material against the fixed wall, alongside the loose
	# shelf. Heat can cross the gap from the damaged refrigeration unit.
	for xyz in [Vector3(-1.36,.46,-6.05),Vector3(-3.54,.24,-4.04),Vector3(-3.54,.24,-1.67)]:
		var rack:=Node3D.new()
		add_child(rack)
		rack.position=xyz
		stock.append(rack)
		heat.register(rack,"stock")
		if stock.size()>1:
			for j in 2:
				var p:Vector3=xyz+Vector3(0.,.43*j,0.)
				shop._mesh(rack,p-xyz,Vector3(.49,.41,.72),"ae7243" if not j else "cb995a")
				shop._mesh(rack,p-xyz+Vector3(.247,0.,0.),Vector3(.01,.21,.24),"e7d1ae")
				shop._shape(shop._casing,p,Vector3(.49,.41,.72))
	person("m01",Vector3(-4.81,.01,1.73))
	person("f01",Vector3(4.16,.01,1.86))
	person("f01",Vector3(5.85,.13,19.))

func fracture(at:Vector3,kind:String,energy:float,count:int,id:="") -> void:
	super.fracture(at,kind,energy,count,id)
	# Only an actual failure in the cold case lining can short the wiring.
	if not shorted and kind=="concrete" and energy>750. and at.z< -6. and at.x<0.:
		short_at=at

func ignite_secondary(at:Vector3) -> void:
	if is_instance_valid(drum) and drum.is_queued_for_deletion() and not spent:
		detonate(at)
	else: super.ignite_secondary(at)

func detonate(at:Vector3) -> void:
	if spent: return
	spent=true
	if is_instance_valid(drum) and not drum.is_queued_for_deletion(): drum.queue_free()
	var axis:=Vector3(.21,0.,-1.)
	burst(at,axis,8.6e6)
	heat.ignite(at,3.5,axis)

func respond(dt:float) -> void:
	var sash:EdgePane=shop.panes[0]
	if sash.shattered:
		for car in cars:
			if absf(car.position.z)<3.2 and absf(car.position.x)<5.5:
				sash.press(car,dt)
	if short_at!=Vector3.ZERO and not shorted:
		shorted=true
		first_heat=clock
		record("short",short_at)
		residue.arc(short_at,Vector3.BACK*2.,25)
		heat.ignite(stock[0].position+Vector3.UP*.8,1.)
	for car in commuters:
		_commute(car,dt)
	if player.position.z<lead.position.z+1. or impacted.has(lead):
		var aim:=clampf((lead.position.x-2.9)*.31,-.34,.31)
		lead.steering=move_toward(lead.steering,clampf(aim-lead.rotation.y*1.2,-.42,.42),dt*1.55)
	if lead.position.z<13.4 or lead.position.x>3.9:
		lead.brake=.95
		lead.drive_force=0.
	elif lead.linear_velocity.length()<8.8:
		lead.drive_force=2400.

func _commute(car:Chassis,dt:float) -> void:
	# Look for a body crossing the lane, a queue ahead or a fire in the
	# intersection. Retain a time gap under braking, then recheck before moving.
	var v:=maxf(0.,car.linear_velocity.x)
	var room:=31.-car.position.x
	for other in cars:
		if car==other: continue
		var delta:Vector3=other.position-car.position
		if delta.x<0. or delta.x>36.: continue
		var ahead:=clampf(delta.x/maxf(3.,v),0.,1.9)
		var dz:=delta.z+other.linear_velocity.z*ahead
		if absf(delta.z)<2.9 or absf(dz)<3.5: room=minf(room,delta.x-5.1)
	if car.position.x<0. and (shorted or spent or shop.collapsed or emergency or closed):
		room=minf(room,-6.8-car.position.x)
	var stop:=room<v*v/13.+v*.38+(3. if evasive.has(car) else 1.4)
	if stop:
		if not evasive.has(car):
			evasive[car]=clock
			blocked+=1
			record("brake",car.position,minf(1.,v/11.))
		car.drive_force=0.
		car.brake=1. if clock-evasive[car]>.21 or room<2.6 else .06
	else:
		if room>v*v/13.+v*.38+3.: evasive.erase(car)
		car.brake=0.
		car.drive_force=clampf((11.-v)*1800.,0.,5700.)
	var target:=clampf((car.position.z-6.62)*.10,-.25,.25)
	var correction:=wrapf(-PI*.5-car.rotation.y,-PI,PI)+target
	car.steering=move_toward(car.steering,clampf(correction,-.2,.2),dt*.8)

func pilot(dt:float) -> void:
	if barrier_mode:
		apply_controls(dt,0.,0.,1. if clock>1.85 else 0.)
		return
	if brake_trial:
		apply_controls(dt,0.,0.,1.)
		return
	var p:=player.position
	var velocity:=player.linear_velocity
	var speed:=velocity.length()
	var brake:=0.
	var power:=0.
	var goal:=entry_x
	var reverse:=false
	if phase==APPROACH:
		if p.z<41.: brake=.72
		if p.z<1.: brake=1.
		if p.z<0. and speed<1.2: stopped+=dt
		if stopped>.38:
			phase=BACK_OUT
			record("reverse",p)
	elif phase==BACK_OUT:
		reverse=true
		if p.z>5.: goal=-1.54
		if p.z<38.-speed*speed/13.: power=-.56
		else: brake=1.
		# A shelf can catch a wheel on a different approach. Rock free
		# with the pedals and steering, without moving the car by hand.
		var rear:=p+player.global_basis.z*2.5
		# The opening is 4.76 m wide. Leave 10 cm beside each jamb.
		var pinch:=p.z<0. and absf(rear.x)+float(player.car.sheet.size[1])*.5>2.28
		if pinch: goal=0.
		if p.z<4.:
			_held=_held+dt if speed<.35 and _rock<=0. else 0.
			if _held>1.3:
				_held=0.
				if _tries>=2 or player.mechanics.power<.01:
					trapped=true
					driving=false
					apply_controls(dt,0.,0.,1.)
					record("stuck",p)
					return
				_tries+=1
				_rock=.42
				record("rock",p)
			if _rock>0.:
				_rock-=dt
				var counter:=-signf(rear.x) if pinch else (1. if _tries==1 else -1.)
				apply_controls(dt,.64,.5*counter,0.)
				return
		if p.z>33. and speed<.45:
			phase=RETURN
			record("return",p)
	elif phase==RETURN:
		goal=-1.64
		if p.z>14.+speed*speed/12.: power=1. if speed<10. else 0.
		else: brake=1.
		if p.z<17. and speed<.45:
			phase=PARK
			record("park",p)
	else: brake=1.
	var steer:=0.
	var heading:=wrapf(player.rotation.y,-PI,PI)
	if phase!=PARK:
		var scale:=maxf(4.,speed*.52)
		var target:=clampf((p.x-goal)/scale,-.26,.26)
		steer=target-heading*(1.22 if not reverse else -1.22)
		steer-=player.angular_velocity.y*(.23 if not reverse else -.23)
	apply_controls(dt,power,steer,brake)

func apply_controls(dt:float,power:float,turn:float,braking:float) -> void:
	var speed:=player.linear_velocity.length()
	var limit:=clampf(4.7/(speed+2.),.13,.55)
	player.drive_force=clampf(power,-.56,1.)*13200. if speed<35. else 0.
	player.steering=move_toward(player.steering,clampf(turn,-limit,limit),dt*1.6)
	player.brake=clampf(braking,0.,1.)

func step(dt:float,camera:Camera3D) -> void:
	heat.observer=camera.position
	heat.reduced=not detail
	super.step(dt,camera)
	reached=minf(reached,player.position.z)
	if reached< -1.: withdrew=maxf(withdrew,player.position.z-reached)

func escape_velocity(walker:Body) -> Vector3:
	var desired:=super.escape_velocity(walker)
	if desired.is_zero_approx() or walker.state!=Body.STANDS: return desired
	return cover.route(walker.who.global_position,desired,alerted[walker])

func incident_state() -> Dictionary:
	return {"barrier":barrier_mode,"short":shorted,"closed":closed or emergency or shop.collapsed,
		"alerted":crowd.map(func(w): return alerted.has(w))}

func restore_incident(data:Dictionary) -> void:
	shorted=data.get("short",false)
	closed=data.get("closed",false)
	for i in mini(crowd.size(),data.get("alerted",[]).size()):
		if data.alerted[i]: alerted[crowd[i]]=crowd[i].who.position
