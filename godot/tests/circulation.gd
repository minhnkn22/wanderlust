extends SceneTree
# Run the normal lane controller off-camera, without spending time on skinning.
func _initialize(): run.call_deferred()

func run():
	quit(1)
	var g=load("res://game.gd").new()
	g.capture=true
	root.add_child(g)
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	var crowd=load("res://people.gd").new()
	root.add_child(crowd)
	crowd.setup(g)
	var walkers=crowd.crew.filter(func(a): return a.spec.has("lane"))
	var minimum:=INF
	var worst:=0.
	var eye:=Vector3(0,500,0)
	var hz:=60 if OS.get_cmdline_user_args().has("--sixty") else 30
	var DT:=1./hz
	for a in walkers:
		a.turns=0
		a.stall=0.
		a.z=a.root.position.z
	print("Walking at ",hz," Hz")
	for tick in 1800*hz:
		crowd.elapsed+=DT
		if hz==60:
			g.feet=g.road.deck*Vector3(1.5,.019,96.)
		for a in walkers:
			var dir=a.spec.dir
			crowd._update_crew(a,eye,g.feet,DT)
			if dir!=a.spec.dir: a.turns+=1
			var pos:Vector3=a.root.position
			if absf(pos.z-a.z)>.1:
				a.stall=0.
				a.z=pos.z
			else:
				a.stall+=DT
				worst=maxf(worst,a.stall-a.spec.pause)
			for b in walkers:
				if b.root==a.root:continue
				minimum=minf(minimum,pos.distance_to(b.root.position))
	for a in walkers:
		print(a.spec.name," turns ",a.turns," final ",a.root.position)
	print("Minimum gap ",minimum," longest delay beyond pause ",worst)
	assert(minimum>=g.SPACE_RADIUS-.0001 and worst<1.)
	for a in walkers:assert(a.turns>=9 and a.turns<=15)
	crowd.free()
	g.free()
	quit(0)
