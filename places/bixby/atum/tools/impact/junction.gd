extends "living_run.gd"
## Two drivers meet at the T junction. Launch poses and reaction times are
## test inputs. Every subsequent change to the vehicles comes from physics.
var revised:=true
var mirror:=false
var swap:=false
var lane:=-1.
var offset:=1.85 # how far ahead of the crossing car's centre we aim
var distance:=6.62
var delay:=.92
var approach:=22.2
var across:=9.
var aftermath:=false
var first:=-1.
var contacts:=[]
var debris_watch:=preload("flying_debris.gd").new()

func _ready() -> void:
	pair_response=revised
	front_seats=true
	reactions.advanced=revised
	super._ready()
	mode="junction"
	if revised: reactions.attach_other(traffic)

func _fuel_scene() -> void:
	drum.free()
	var dir:=-1. if mirror else 1.
	var x:=lane*dir
	var meet_z:=distance+3.38
	var side_x:=x-dir*(offset+across*delay)
	player=vehicle("d35d32",Vector3(x,0.,meet_z+approach*delay),0.,approach,
		VOLVO if swap else ROVER,2040. if swap else 2350.)
	traffic=vehicle("498bae",Vector3(side_x,0.,distance),-dir*PI*.5,across,
		ROVER if swap else VOLVO,2350. if swap else 2040.)
	lead=vehicle("ecd9b6",Vector3(side_x-17.*dir,0.,distance),-dir*PI*.5,12.5)
	commuters.append(lead)
	commuters.append(vehicle("506152",Vector3(side_x-30.*dir,0.,distance),-dir*PI*.5,12.))
	person("m01",Vector3(-4.58,.02,1.58))
	person("f01",Vector3(4.21,.02,1.86))
	person("f01",Vector3(5.93,.125,13.5))

func pilot(dt:float) -> void:
	apply_controls(dt,0.,0.,1. if (first>=0. and clock-first>.24) or clock>1.55 else 0.)

func crash(at:Vector3,speed:float,energy:float,shell:Chassis) -> void:
	if energy>500.:
		contacts.append([clock,cars.find(shell),energy,at.x,at.z])
		if first<0. and energy>4000.: first=clock
	super.crash(at,speed,energy,shell)

func respond(dt:float) -> void:
	var sash:EdgePane=shop.panes[0]
	if sash.shattered:
		for car in cars:
			if absf(car.position.z)<3.2 and absf(car.position.x)<5.5:
				sash.press(car,dt)
	if revised: debris_watch.tick(self,dt)
	if aftermath:
		for car in cars:
			if car!=player: car.brake=1.
		return
	if (first>=0. and clock-first>.35) or absf(traffic.position.x)>15.:
		traffic.brake=1.
	for car in commuters:
		_follow(car,dt)

func _follow(car:Chassis,dt:float) -> void:
	var way:=-car.global_basis.z
	var speed:=maxf(0.,way.dot(car.linear_velocity))
	var margin:=speed*.46+speed*speed/13.+1.1
	var gap:=40.
	for other in cars:
		if other==car: continue
		var delta:Vector3=other.position-car.position
		var ahead:=way.dot(delta)
		if ahead<=0. or ahead>40.: continue
		var side:=car.global_basis.x
		var range_now:=absf(delta.dot(side))
		var range_later:=absf((delta+other.linear_velocity*clampf(ahead/maxf(speed,2.),0.,1.4)).dot(side))
		if minf(range_now,range_later)>2.7: continue
		var coast:=maxf(0.,other.linear_velocity.dot(way))
		gap=minf(gap,ahead-5.+coast*coast/16.)
	if gap<margin or (first>=0. and car.position.distance_to(player.position)<26.):
		if not evasive.has(car):
			evasive[car]=clock
			blocked+=1
			record("brake",car.position,minf(1.,speed/11.))
		car.drive_force=0.
		car.brake=1. if clock-evasive[car]>.22 or gap<2.1 else .08
	else:
		if gap>margin+3.: evasive.erase(car)
		car.brake=0.
		car.drive_force=clampf((11.-speed)*1500.,0.,5100.)

func incident_state() -> Dictionary:
	var data:=super.incident_state()
	data.merge({"junction":true,"revised":revised,"mirror":mirror,"swap":swap,"seats":reactions.occupants()})
	return data

func restore_incident(data:Dictionary) -> void:
	super.restore_incident(data)
	aftermath=true
	reactions.restore_bags(data.get("seats",[]))

# Three matched views use the same framing rules in both versions. World
# axes keep rotation legible even when a damaged wheel catches on a curb.
func camera_at(camera:Camera3D,view:int) -> void:
	if view==6:
		var eyes:Vector3=player.car.driver.global_position
		var middle:=eyes-player.global_basis.x*player.car.driver.position.x
		camera.position=middle+player.global_basis*Vector3(0.,.025,-.835)
		camera.fov=76.
		camera.look_at(middle+player.global_basis*Vector3(0.,-.12,-.014),player.global_basis.y)
		return
	if view==3:
		camera.position=Vector3(2.12 if not mirror else -2.12,1.86,-3.78)
		camera.fov=59.
		camera.look_at(Vector3(-.8 if not mirror else .8,1.,.45))
		return
	if view==4:
		reactions.cabin(camera,player)
		return
	var centre:=player.position.lerp(traffic.position,.48)+Vector3.UP*.93
	var width:=player.position.distance_to(traffic.position)
	var left:=-1. if mirror else 1.
	var eye:=Vector3.ZERO
	if view==2:
		eye=centre+Vector3(.28,13.3+maxf(0.,width-6.)*.48,4.4)
		camera.fov=50.
	else:
		centre.y=maxf(1.,centre.y)
		var reach:=maxf(0.,centre.z-8.)
		var sweep:=smoothstep(1.,2.3,clock)
		# Start inside the line of palms so the approaching car stays visible.
		var curb:=lerpf(5.1,8.3,smoothstep(.015,.42,clock))
		eye=Vector3(left*curb,3.03+reach*.15+sweep*1.44,8.81+sweep*1.22)
		centre=centre.lerp(player.position+Vector3.UP*.91,smoothstep(8.,17.,width)*.95)
		centre=centre.lerp(Vector3(0.,1.15,1.8),sweep*.22)
		camera.fov=39.+clampf(width-4.,0.,9.)*.80
	camera.position=eye
	camera.look_at(centre)
