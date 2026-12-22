extends SceneTree
var g=preload("res://game.gd").new()
func _initialize(): run.call_deferred()
func stand(s,x):
	g.preset(2)
	g.flow.density=0
	g.flow.place(g)
	g.feet=g.road.pose(s,x).origin
	g.foot_s=s
	g.feet.y=g.road.floor_y(g.feet,s)
	g.yaw=g.road.frame(s).basis.get_euler().y-PI*.5
	g.facing=g.yaw
	g.refresh()
func run():
	quit(1)
	g.autosave=false
	g.save_base="user://contact-"+str(OS.get_process_id())
	root.add_child(g)
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	for hz in [30,60,144]:
		stand(16872.,4.7)
		var worst:=0.
		for i in hz:
			var eye:Vector3=g.camera.position
			g.advance(1./hz,1.,0.,true)
			worst=maxf(worst,absf(g.camera.position.y-eye.y)*hz)
		# Measure braking on open ground, clear of the pavement boundary.
		stand(16400.,4.37)
		g.yaw+=PI*.5
		for i in hz:g.advance(1./hz,1.,0.,true)
		var stop:Vector3=g.feet
		for i in ceili(.1*hz):g.advance(1./hz)
		print(hz," kerb vertical speed ",worst," stop distance ",g.feet.distance_to(stop))
		assert(worst<1.2 and g.feet.distance_to(stop)<.09 and not g.walking)
		stand(15360.,-5.58)
		g.yaw+=PI
		g.press(KEY_SPACE)
		for i in ceili(hz*1.35):g.advance(1./hz,1.)
		print("rail ",g.feet*g.road.frame(15360.))
		assert((g.feet*g.road.frame(15360.)).x < -7. and g.lift==0.)
		stand(16400.,2.7)
		g.car.transform=g.road.pose(16400.,4.37)
		g.station=16400.
		g.press(KEY_SPACE)
		for i in ceili(hz*1.35):g.advance(1./hz,1.)
		print("roof ",g.feet*g.car.transform)
		assert(g.traversal.roof and g.lift==0 and g.feet.y>1.5)
		assert(g.save_trip())
		g.preset(1)
		assert(g.load_trip() and g.traversal.roof)
		g.press(KEY_F)
		assert(not g.driving and not g.boarding)
		g.yaw+=PI
		g.press(KEY_SPACE)
		for i in ceili(hz*1.35):g.advance(1./hz,1.)
		assert(not g.traversal.roof and not g.traversal.active and g.lift==0.)
	g.press(KEY_O)
	g.hud.clock_slider.value=499
	g.hud.rain_slider.value=35
	for i in 60:g.advance(1./60.)
	assert(is_equal_approx(g.hour,499./60.) and is_equal_approx(g.rain,.35))
	g.hud.hold.button_pressed=false
	g.advance(.1)
	assert(g.hour>499./60.)
	g.press(KEY_O)
	g.hour=0.
	g.press(KEY_COMMA)
	assert(is_equal_approx(g.hour,1439./60.))
	g.press(KEY_PERIOD,true)
	assert(is_equal_approx(g.hour,14./60.))
	g.preset(4)
	var people=load("res://people.gd").new()
	root.add_child(people)
	people.setup(g)
	var actor=people.crew[0]
	g.feet=actor.root.global_position+g.road.deck.basis.z*1.8
	g.foot_s=g.road.project(g.feet)
	g.yaw=g.road.deck.basis.get_euler().y
	actor.chat=10.
	for i in 120:
		g.advance(1./60.,1.,0.,true)
		people.update_people(g,1./60.)
		assert(g.feet.distance_to(actor.root.global_position)>.62)
	print("Pier conversation spacing ",g.feet.distance_to(actor.root.global_position))
	assert(g.feet.distance_to(actor.root.global_position)<.73)
	DirAccess.remove_absolute(g.save_base+".manual")
	people.free()
	g.free()
	quit(0)
