extends SceneTree

func _initialize():
	run.call_deferred()

func run():
	var g=load("res://game.gd").new()
	g.capture=true
	root.add_child(g)
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	var failed:=false
	# From the edge of the road over the pavement to the sand, and back.
	var kerb:float=-g.road.kerb+.7
	var sand:float=-g.road.kerb-6.7
	for place in [15339.,17865.]:
		var s:float=place
		while g.road.blocked(g.road.pose(s,kerb).origin,.4): s+=1.
		for hz in [30.,60.,120.]:
			for fast in [false,true]:
				for sign_x in [-1.,1.]:
					g.preset(2)
					g.flow.density=0
					g.flow.place(g)
					var frame:Transform3D=g.road.frame(s)
					g.feet=frame*Vector3(kerb if sign_x<0 else sand,0,0)
					g.foot_s=s
					g.feet.y=g.road.floor_y(g.feet,s)
					g.facing=frame.basis.get_euler().y-sign_x*PI*.5
					g.yaw=g.facing
					g.view=1
					g.refresh()
					var peak:=0.
					var step:=0.
					var last:float=g.camera.position.y
					var ground:float=g.feet.y
					for i in int(hz*7):
						g.advance(1./hz,1.,0.,fast)
						var y:float=g.road.floor_y(g.feet,g.foot_s)
						var x:float=(g.feet*frame).x
						peak=maxf(peak,absf(g.camera.position.y-last)*hz)
						step=maxf(step,absf(ground-y))
						ground=y
						last=g.camera.position.y
						if (sign_x<0 and x < sand) or (sign_x>0 and x > kerb):break
					var end:float=(g.feet*frame).x
					for i in int(hz*.6): g.advance(1./hz)
					var settled:float=absf(g.camera.position.y-g.feet.y-1.615)
					print(s," hz=",hz," run=",fast," side=",sign_x," end=",snappedf(end,.01)," peak=",snappedf(peak,.001)," step=",snappedf(step,.001)," settled=",snappedf(settled,.001))
					if (sign_x<0 and end>sand) or (sign_x>0 and end<kerb) or peak>1.05 or settled>.005 or step<.08: failed=true
	# A synthetic sustained slope forces the spring to stay engaged long
	# enough for an uncapped lag to reach the 38 cm reset threshold.
	for hz in [60,120]:
		for direction in [-1.,1.]:
			var eye:=0.
			var lag:=0.
			var peak:=0.
			for i in range(1,3*hz+1):
				var level:float=direction*2.8*i/hz
				var moved:float=g.follow_ground(eye,level,.08,1./hz)
				lag=maxf(lag,absf(level-moved))
				peak=maxf(peak,absf(moved-eye)*hz)
				eye=moved
			print("Sustained grade ",hz," Hz direction ",direction," peak ",peak," lag ",lag)
			if lag>.30 or peak>3.0: failed=true
	g.free()
	quit(1 if failed else 0)
