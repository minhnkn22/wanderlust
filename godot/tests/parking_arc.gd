extends SceneTree
const Game = preload("res://game.gd")

func _initialize():
	run.call_deferred()

func run():
	var g := Game.new()
	g.capture = true
	root.add_child(g)
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	var failed := false
	for side in [-1.,1.]:
		for direction in [-1.,1.]:
			for hz in [30,60,120]:
				g.preset(3)
				g.car.transform = Transform3D.IDENTITY
				g.heading = 0.
				g.steer = side
				g.speed = direction * 2.4
				var rear := Vector3.BACK * float(g.route.vehicle.axle) * .5
				var total := 0.
				var drift := 0.
				var peak := 0.
				for i in hz:
					var before := g.car.transform
					var after := Game.Motor.manual(g,1./hz,direction*.24,side,false)
					var delta := after*rear - before*rear
					var lateral := (before.basis.x+after.basis.x).normalized()
					var scrub := absf(delta.dot(lateral))
					drift += scrub
					peak = maxf(peak,scrub)
					total += delta.length()
					g.car.transform = after
				print("side=",side," direction=",direction," Hz=",hz," rear travel=",total," lateral sum=",drift," peak=",peak)
				if total<1.9 or drift>.001 or peak>.0001: failed=true
	# Residual slip after a turning handbrake stop must not move the car.
	for initial in [5.,10.]:
		g.preset(3)
		g.car.transform=Transform3D.IDENTITY
		g.heading=0.
		g.speed=initial
		g.steer=1.
		for i in 180:
			g.car.transform=Game.Motor.manual(g,1./60.,0.,1.,true)
			if not g.speed: break
		var parked:=g.car.transform
		for i in 120:
			g.car.transform=Game.Motor.manual(g,1./60.,0.,0.,false)
		if g.speed!=0 or not parked.is_equal_approx(g.car.transform): failed=true
		print("Handbrake stop from ",initial," residual m ",g.car.position.distance_to(parked.origin))
	# Exercise the fade into the dynamic response under steady throttle.
	for key in [0.25,1.0]:
		g.preset(3)
		g.car.transform=Transform3D.IDENTITY
		g.heading=0.
		g.speed=3.
		g.steer=key
		var rear:=Vector3.BACK*float(g.route.vehicle.axle)*.5
		var next:=4.
		var previous:=-1.
		for i in 240:
			var old:Transform3D=g.car.transform
			var new:Transform3D=g.Motor.manual(g,1./60.,.35,key,false)
			if g.speed>=next:
				var displacement:Vector3=new*rear-old*rear
				var lateral:Vector3=(new.basis.x+old.basis.x).normalized()
				var scrub:=absf(displacement.dot(lateral))*60
				if scrub<previous or (next==4. and scrub>.001): failed=true
				previous=scrub
				print("rack ",key," speed ",snappedf(g.speed,.01)," lateral m/s ",snappedf(scrub,.001))
				next+=1.
			g.car.transform=new
			if next>8.:break
		if next<=8.: failed=true
	g.free()
	quit(1 if failed else 0)
