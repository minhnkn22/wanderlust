extends SceneTree
# Exercise both beach approaches using normal steering and walking inputs.
var blocked := false

func _initialize():
	run.call_deferred()

func run():
	quit(1)
	var g=load("res://game.gd").new()
	g.capture=true
	root.add_child(g)
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	var mat=ShaderMaterial.new()
	for dest in ["dunes","point"]:
		g.preset(1)
		g.destination=dest
		g.press(KEY_G)
		for i in 13000:
			g.step(1./60.)
			if not g.assist:break
		var site=g.road.frame(g.route.destinations[dest].s)
		assert(not g.assist and g.driving and absf(g.station-g.route.destinations[dest].s)<.7)
		print(dest," parked ",g.car.position*site)
		g.press(KEY_F)
		for i in 320:g.step(1./60.)
		assert(not g.driving and not g.boarding)
		print("Exit ",g.feet*site," driving ",g.driving)
		var track=load("res://sand_tracks.gd").new()
		var gate=site
		if dest=="dunes":
			walk(g,track,mat,site,Vector3(-9.4,0,3.3))
			walk(g,track,mat,site,Vector3(-13.6,0,3.3))
			walk(g,track,mat,site,Vector3(-13.6,0,0))
		else:
			gate=g.road.frame(17865.)
			walk(g,track,mat,site,Vector3(-13.6,0,0))
			for s in range(17962,17864,-3):
				walk(g,track,mat,g.road.frame(s),Vector3(-13.6,0,0))
		g.yaw=gate.basis.get_euler().y+PI*.5
		for i in 710:
			g.step(1./60.,1.,0.,true)
			track.update(g,mat,1./60.)
		assert(not blocked and track.count>=12 and (g.feet*gate).x < -35.)
		print("End ",g.feet*gate," count ",track.count)
	g.free()
	quit(0)

func walk(g,track,mat,site,target):
	for i in 500:
		var delta=site*target-g.feet
		delta.y=0
		if delta.length()<.06:return
		g.yaw=atan2(-delta.x,-delta.z)
		g.step(1./60.,1.,0.,true)
		track.update(g,mat,1./60.)
	blocked=true
	print("Blocked ",g.feet*site," target ",target)
