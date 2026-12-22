extends SceneTree
const Game = preload("res://game.gd")
const Tracks = preload("res://sand_tracks.gd")

func _initialize():
	run.call_deferred()

func run():
	quit(1)
	var g=Game.new()
	g.capture=true
	root.add_child(g)
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	var mat=ShaderMaterial.new()
	for s in [15360.,17830.]:
		g.preset(2)
		var history=Tracks.new()
		var t=g.road.pose(s,-36.)
		g.feet=t.origin
		g.foot_s=s
		g.feet.y=g.road.floor_y(g.feet,s)
		g.yaw=t.basis.get_euler().y
		# Six extra frames cover the distance lost while reaching walking pace.
		for i in 246:
			g.walk(1./60.,1.,0.,false)
			history.update(g,mat,1./60.)
		assert(history.count==8)
		for i in range(1,8):
			var a=history.marks[i-1]
			var b=history.marks[i]
			assert(a.w*b.w<0.)
			assert(absf(Vector2(a.x-b.x,a.y-b.y).length()-.76)<.05)
		g.paused=true
		var before=history.age
		history.update(g,mat,42.)
		assert(history.age==before and history.count==8)
		g.paused=false
		g.lift=.5
		g.gait=.6
		history.update(g,mat,.1)
		assert(history.count==8)
		g.lift=0
		for i in 900:
			g.walk(1./60.,1.,0.,false)
			history.update(g,mat,1./60.)
		assert(history.count==24 and history.marks.size()==24)
		g.rain=1
		history.update(g,mat,12.1)
		assert(history.count==0)
		g.gait=fposmod(g.gait+.5,1.)
		history.update(g,mat,.01)
		assert(history.count==1)
		g.preset(4)
		assert(g.road.on_deck(g.feet))
		history.update(g,mat,.01)
		assert(history.count==0)
		for i in 120:
			g.walk(1./60.,1.,0.,false)
			history.update(g,mat,1./60.)
		assert(history.count==0)
		print(s," eight alternating marks, jump, pause, wrap, rain fade and pier exclusion passed")
	g.free()
	quit(0)
