extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var g=preload("res://game.gd").new()
	g.capture=true
	root.add_child(g)
	var route=JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json"))
	g.setup(route)
	g.preset(4)
	g.flow.density=0
	g.flow.place(g)
	assert(g.road.posts.size()==2)
	# Independent measurement of the shaft in the retained r61 export.
	var shaft:Vector3=g.car.to_global(Vector3(1.023,0.,3.985))
	var post:Vector4=g.road.posts[0]
	var gap:=shaft.distance_to(Vector3(post.x,0,post.y))
	print("Pier shaft alignment m ",gap)
	assert(gap<.025)
	for item in g.road.posts:
		var center:=Vector3(item.x,0,item.y)
		assert(g.road.blocked(center,.245,g.station))
		assert(not g.road.body_clear(Transform3D(Basis.IDENTITY,center),g.station))
		assert(g.road.blocked(center,.245,g.station,true))
		assert(not g.road.blocked(center+Vector3.RIGHT*.1,.245,g.station,false,center))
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
		g.preset(4)
		g.flow.density=0
		g.flow.place(g)
		g.driving=true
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
	# A person walking forward into the inland post must stop at its rim.
	g.driving=false
	g.foot_s=route.posts[1].station
	var lane:Transform3D=g.road.pose(g.foot_s,route.posts[1].offset)
	g.yaw=lane.basis.get_euler().y
	g.facing=g.yaw
	g.feet=lane*Vector3.BACK
	g.foot.reset()
	for i in 90: g.walk(1./60.,1.,0.,true)
	var stop:Vector3=g.feet*lane
	print("Running clearance to shaft center ",stop.z)
	assert(stop.z>=.343 and stop.z<.43)
	for i in 45: g.walk(1./60.,-1.,0.,false)
	assert((g.feet*lane).z>1.)
	moved.erase("posts")
	assert(g.Road.new(moved).posts.is_empty())
	g.free()
	print("Post contact passed")
	quit()
