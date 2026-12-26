extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	quit(1)
	var g=preload("res://game.gd").new()
	g.capture=true
	root.add_child(g)
	var route=JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json"))
	# A shaft close to the right rear corner of a car, as the pier's mast was before the road had its true width.
	const CORNER:=Vector3(1.023,0.,3.985)
	var lane_s:=16500.
	var real:int=route.posts.size()
	route.posts.append({"station":lane_s-CORNER.z,"offset":route.mainLane+CORNER.x,"radius":.099,"top":6.12})
	g.setup(route)
	var beside:=func():
		g.preset(3)
		g.flow.density=0
		g.flow.place(g)
		g.station=lane_s
		g.car.transform=g.road.pose(lane_s,route.mainLane)
		g.heading=g.car.rotation.y
	beside.call()
	assert(real>90 and g.road.posts.size()==real+1)
	# Every mast that lights.json has from the photograph is solid where it stands.
	var masts:Array=JSON.parse_string(FileAccess.get_file_as_string("res://data/lights.json")).masts
	for mast in masts:
		var foot:Vector3=g.road.pose(mast.s,mast.u).origin
		assert(g.road.posts.any(func(p:Vector4): return Vector2(p.x-foot.x,p.y-foot.z).length()<.025))
	print("Masts that are solid ",masts.size()," of ",real," posts")
	var post:Vector4=g.road.posts[real]
	for i in g.road.posts.size():
		var item:Vector4=g.road.posts[i]
		var s:float=route.posts[i].station
		var center:=Vector3(item.x,0,item.y)
		assert(g.road.blocked(center,.245,s))
		assert(not g.road.body_clear(Transform3D(Basis.IDENTITY,center),s))
		assert(g.road.blocked(center,.245,s,true))
		# Who is in one may go away from it, unless something else is there.
		if i==real: assert(not g.road.blocked(center+Vector3.RIGHT*.1,.245,s,false,center))
	g.driving=true
	g.heading=g.car.rotation.y
	g.speed=-2.4
	g.steer=-1.
	var start:Vector3=g.car.position
	for i in 60:
		g.drive(1./60.,-.24,-1.,false,100.)
		assert(g.road.post_gap(g.car.transform,post)>=0.)
	print("Reverse travel ",start.distance_to(g.car.position)," clearance ",g.road.post_gap(g.car.transform,post)," speed ",g.speed)
	# The post turns the car round itself instead of holding it.
	assert(start.distance_to(g.car.position)>.5)
	for i in 60: g.drive(1./60.,1.,0.,false,100.)
	assert(g.speed>1. and g.road.post_gap(g.car.transform,post)>.1)
	# Earlier versions could save the car just inside the post after
	# reversing straight back. Escape through the normal throttle path.
	for hz in [30,60]:
		beside.call()
		g.car.translate_object_local(Vector3.BACK*2.5)
		g.station=g.road.project(g.car.position,g.station)
		g.heading=g.car.rotation.y
		var initial:float=g.road.post_gap(g.car.transform,post)
		assert(initial<-.08 and initial>-.12)
		for i in hz: g.drive(1./hz,1.,0.,false,100.)
		var final:float=g.road.post_gap(g.car.transform,post)
		print("Flank escape Hz ",hz," initial ",initial," final ",final)
		assert(final>0. and g.speed>1.)
	var moved=route.duplicate(true)
	moved.posts=[{"station":16800.0,"offset":4.5,"radius":.14,"top":5.}]
	var other=g.Road.new(moved)
	var at:Transform3D=other.pose(16800.,4.5)
	assert(other.blocked(at.origin,.245,16800.))
	assert(not other.blocked(at*Vector3(.4,0,0),.245,16800.))
	assert(not other.body_clear(at,16800.))
	var escape:=at.translated_local(Vector3(0,0,.2))
	assert(other.body_clear(escape,16800.,at))
	assert(not other.body_clear(at,16800.,escape))
	assert(other.body_clear(at.translated_local(Vector3(1.2,0,0)),16800.))
	# A person walking forward into a lamp on the pavement must stop at its rim.
	g.driving=false
	var pole:int=range(real).filter(func(i): return route.posts[i].offset>0.).reduce(func(a,b): return b if absf(route.posts[b].station-17694.)<absf(route.posts[a].station-17694.) else a)
	g.foot_s=route.posts[pole].station
	var lane:Transform3D=g.road.pose(g.foot_s,route.posts[pole].offset)
	g.yaw=lane.basis.get_euler().y
	g.facing=g.yaw
	g.feet=lane*Vector3.BACK
	g.foot.reset()
	for i in 90: g.walk(1./60.,1.,0.,true)
	var stop:Vector3=g.feet*lane
	print("Running clearance to shaft center ",stop.z)
	var rim:float=.245+route.posts[pole].radius
	assert(stop.z>=rim-.03 and stop.z<rim+.06)
	for i in 45: g.walk(1./60.,-1.,0.,false)
	assert((g.feet*lane).z>1.)
	moved.erase("posts")
	assert(g.Road.new(moved).posts.is_empty())
	g.free()
	print("Post contact passed")
	quit(0)
