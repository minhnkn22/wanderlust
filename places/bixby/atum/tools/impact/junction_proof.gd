extends SceneTree
## -- [frame [head|offset|rear|kerb|ramp]] [weight [drop|roof|floor]] [wreck] [pier|coolant] [nose|inside|windshield] [pileup] [squeeze] [old] [mirror] [swap] [low] [high|cabin|dash|shop] [record DIR] [from TICK] [to TICK]
## Capture one frame per draw. For all collision samples use --fixed-fps 60.
const Scene:=preload("junction.gd")
const FrameTrial:=preload("frame_run.gd")
const MassTrial:=preload("weight_run.gd")
const Destruction:=preload("wreck_run.gd")
const Rig:=preload("living_camera.gd")
const DT:=1./60.
var camera:=Rig.new()
const Motorway:=preload("pileup.gd")
var street:Scene
var args:=OS.get_cmdline_user_args()
var folder:=""
var begin:=1
var last:=210
var tick:=0
var done:=false
var trace:=[]
var times:=[]
var prev:=0
var drawing:=[]

func _initialize()->void: start.call_deferred()

func start()->void:
	if args.has("from"): begin=int(args[args.find("from")+1])
	if args.has("to"): last=int(args[args.find("to")+1])
	camera.view=Rig.HIGH if "high" in args else (Rig.BELT if "cabin" in args else Rig.ROAD)
	if "dash" in args: camera.view=Rig.DASH
	if "shop" in args: camera.view=Rig.SHOP
	root.add_child(camera)
	if "frame" in args or "weight" in args or "wreck" in args:
		if "weight" in args or "frame" in args:
			if "frame" in args:
				street=FrameTrial.new()
				street.structural="old" not in args
				if "head" in args: street.trial=FrameTrial.HEAD_ON
				if "offset" in args: street.trial=FrameTrial.OFFSET
				if "rear" in args: street.trial=FrameTrial.REAR_END
				if "kerb" in args: street.trial=FrameTrial.KERB
				if "ramp" in args: street.trial=FrameTrial.RAMP
			else:
				street=MassTrial.new()
				street.modern="old" not in args
			if "drop" in args: street.trial=MassTrial.DROP
			if "roof" in args: street.trial=MassTrial.ROOF
			if "floor" in args: street.trial=MassTrial.FLOOR
		else:
			street=Destruction.new()
			street.enabled="old" not in args
		if "pier" in args: street.trial=Destruction.CABIN
		if "coolant" in args: street.trial=Destruction.DIESEL
		if "windshield" in args: camera.view=Rig.GLASS
		if "nose" in args: camera.view=Rig.NOSE
		if "inside" in args: camera.view=Rig.CABIN
	elif "pileup" in args:
		street=Motorway.new()
		street.squeeze="squeeze" in args
		street.latest="old" not in args
	else:
		street=Scene.new()
		street.revised="old" not in args
	street.swap="swap" in args
	street.mirror="mirror" in args
	street.detail="low" not in args
	street.sounds.enabled=false
	root.add_child(street)
	street.camera_at(camera,camera.view)
	if args.has("record"):
		folder=args[args.find("record")+1]
		DirAccess.make_dir_recursive_absolute(folder)
		RenderingServer.frame_post_draw.connect(snap)
	physics_frame.connect(advance)

func advance()->void:
	if done or tick>=last: return
	var now:=Time.get_ticks_usec()
	if prev: times.append((now-prev)*.001)
	prev=now
	tick+=1
	street.step(DT,camera)
	street.camera_at(camera,camera.view)
	var a=street.player
	var b=street.traffic
	var pair=a.pair
	var row:={"tick":tick,"t":tick*DT,"speed":a.linear_velocity.length(),"flat":a.car.wreck.flat.size(),
		"cars":[reading(a),reading(b)],"pair":pair.hits if pair else 0,
		"steps":pair.ticks if pair else 0,"joules":[pair.work,pair.other_work] if pair else [0.,0.],
		"bag":street.reactions.deployed,"head":street.reactions.travel,
		"glass":street.shop.panes.filter(func(g):return g.shattered).size(),
		"stress":maxf(street.shop.stress.x,street.shop.stress.y),"brakes":street.blocked}
	if street is Motorway:
		row.cars=street.cars.map(reading)
		row.tilt=street.cars.map(func(body):return rad_to_deg(acos(clampf(body.basis.y.y,-1.,1.))))
		row.wear=street.cars.map(func(body):return [body.mechanics.broken.size(),body.mechanics.locked.size(),body.mechanics.drag])
		row.concurrent=street.player.pair.count if street.latest else int(street.player.pair.active)
		row.connections=street.player.pair.peak if street.latest else mini(street.player.pair.hits,1)
		row.energy=street.cars.map(func(body):return body.pair.total_work)
		row.seats=street.reactions.occupants()
		row.peak=rad_to_deg(street.max_tilt)
		row.impacted=street.impacted.size()
		row.swerves=street.swerves
		row.debris=street.loose_hits.hits
	if street is Destruction:
		row.column=street.post_time
		row.striker=street.post_car
		row.at_column=street.post_tilt
		row.damage=street.cars.map(func(c):return [c.panels().size(),c.car.wreck.gone.size(),c.car.wreck.cracks.size()])
		if street.enabled:
			row.steering=street.reactions.column.z*1000.
			row.dash=street.intrusion.dash.x*1000. if street.intrusion else 0.
			row.systems=street.cars.map(func(c):return c.mechanics.cooling.state())
			row.parts=street.cars.map(func(c):return [c.mounts.yielded(),c.mounts.loose.keys()])
			row.panes=street.cars.map(func(c):return [c.car.glazing.stars,c.car.glazing.broken_count,c.car.glazing.bursts])
	if street is MassTrial:
		var car=street.focus_car()
		var com:Vector3=car.to_global(car.center_of_mass)
		row.height=com.y
		row.vy=car.linear_velocity.y
		row.spin=car.angular_velocity.length()
		row.highest=street.apex
		row.air=street.air_time
		row.landed=street.first_touch
		row.down=street.touch_speed
		row.support=car.grounded
		row.mass=car.mass
		row.spring=car.wheels.values().map(func(w):return roundi(w.compression*1000.) if w.load>0. else 0)
		row.loads=car.wheels.values().map(func(w):return roundi(w.load))
		row.roof=car.car.wreck.depth[4]*1000.
		row.floor=car.shell_load.floor_crush*1000. if car.shell_load else 0.
		row.twist=rad_to_deg(car.shell_load.twist) if car.shell_load else 0.
		row.secondary=street.loose_hits.secondary
		row.work=street.loose_hits.work
	if street is FrameTrial:
		row.structure=street.cars.map(structure)
		row.kerb=street.kerb_time
	trace.append(row)
	if folder=="" and tick==last: finish()

func structure(car)->Dictionary:
	var frame=car.car.wreck.sections
	var engine=car.power_mounts
	var wheel:Dictionary=car.wheels["wheel-fl"]
	return {"front":frame.front*1000. if frame else 0.,"cabin":frame.cabin*1000. if frame else 0.,
		"rear":frame.rear*1000. if frame else 0., "twist":rad_to_deg(frame.twist) if frame else 0.,
		"work":frame.work if frame else 0., "mounts":engine.failed if engine else 0,
		"shift":engine.offset.length()*1000. if engine else 0., "transmission":car.mechanics.transmission,
		"stops":car.wheel_load.stops if car.wheel_load else 0, "deflection":wheel.get("deflection",0.)*1000.,
		"travel":wheel.travel*1000., "load":wheel.load, "hub":wheel.get("hub_speed",0.),
		"plates":car.skid_plate.loaded if car.skid_plate else 0,
		"drag":car.skid_plate.drag if car.skid_plate else 0., "scrape_work":car.skid_plate.work if car.skid_plate else 0.,
		"vertical":car.linear_velocity.y,"pitch":rad_to_deg(car.global_rotation.x)}

func reading(car)->Array:
	var p:Vector3=car.position
	var v:Vector3=car.linear_velocity
	return [p.x,p.z,v.x,v.z,rad_to_deg(car.rotation.y),Array(car.car.wreck.depth).max()*1000.,
		car.mechanics.power,car.mechanics.damage.values().max(),car.mechanics.loose.size()]

func snap()->void:
	if done or tick<begin: return
	var img:=root.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	if img.save_jpg(folder+"/%04d.jpg"%tick,.969)!=OK:
		done=true
		quit(1)
		return
	drawing.append(tick)
	if tick>=last: finish()

func finish()->void:
	done=true
	times.sort()
	var stats:=[times[times.size()/2],times[floori(times.size()*.95)],times.back()] if times else []
	var data:={"frames":trace,"fps":60,"view":camera.view,"version":8 if street.revised else 7,
		"events":street.events,"ticks":drawing,"contacts":street.contacts,"timings":stats}
	if street is Motorway: data.version=9 if street.latest else 8
	if street is Destruction: data.version=10 if street.enabled else 9
	if street is MassTrial:
		data.version=11 if street.modern else 10
		data.trial=street.trial
	if street is FrameTrial: data.version=12 if street.structural else 11
	if folder or "log" in args:
		if not folder:
			folder=args[args.find("log")+1]
			DirAccess.make_dir_recursive_absolute(folder)
		var file:=FileAccess.open(folder+"/trace.json",FileAccess.WRITE)
		file.store_string(JSON.stringify(data))
		file.close()
	print("JUNCTION ",JSON.stringify(trace.back())," timing ",stats)
	var ok:=last<66 or street.first>0.
	if street is MassTrial and street.trial>=MassTrial.DROP: ok=last<66 or street.first_touch>0.
	if street is FrameTrial and street.trial>=FrameTrial.HEAD_ON:
		ok=last<66 or (street.kerb_time>0. if street.trial==FrameTrial.KERB else street.first>0.)
	if street is FrameTrial and street.trial==FrameTrial.RAMP: ok=last<80 or street.max_tilt>.4
	if ok: print("ANKA JUNCTION OK")
	quit(int(not ok))
