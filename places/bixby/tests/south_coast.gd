extends SceneTree
# Small CPU-only route and shared-ground checks. No game, models or graphics needed.
const Network := preload("res://addons/anka_world/streets/network.gd")
const Footing := preload("res://addons/anka_world/streets/footing.gd")
const Roadside := preload("res://addons/anka_world/streets/roadside.gd")
const Bridge := preload("res://addons/anka_world/streets/bridge.gd")
var failed := 0
var checks := 0
var sampled := 0


func need(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		if failed <= 15: push_error(message)


func open_part(path: String, row: Dictionary) -> Dictionary:
	var n := Network.new()
	var t := path.path_join("town")
	need(n.open(t),row.id + " no network")
	var terrain := Footing.new()
	terrain.open(JSON.parse_string(FileAccess.get_file_as_string(t.path_join("town.json"))),t)
	terrain.set_network(n)
	var branch := path.path_join("roadside.json")
	if FileAccess.file_exists(branch):
		var side := Roadside.new()
		terrain.add_walls(side.walls(JSON.parse_string(FileAccess.get_file_as_string(branch))))
		side.free()
	var active := {}
	var anchor := Vector2(row.at[0],row.at[1])
	var owned := Rect2(row.own[0], row.own[1], row.own[2]-row.own[0], row.own[3]-row.own[1])
	var bridges := path.path_join("bridges")
	if DirAccess.dir_exists_absolute(bridges):
		for name: String in DirAccess.get_directories_at(bridges):
			var bridge := Bridge.new()
			need(bridge.open(bridges.path_join(name),terrain),row.id + " missing bridge at " + name)
			need(bridge.get_child_count() > 0,row.id + " empty bridge at " + name)
			# Mirror Stretch.take. Footing owns its local railings even if the next stretch draws the deck.
			active[name] = {"centre":bridge.middle + anchor, "draw": owned.has_point(bridge.middle)}
			bridge.free()
	return {"net":n,"ground":terrain,"row":row,"at":Vector3(row.at[0],0,row.at[1]),"id":row.id,"bridges":active}


func cut(one: Dictionary, line: float, sense: int, around: float) -> Dictionary:
	var net: Network = one.net
	var best := {"distance":INF}
	for lane in net.lanes.size():
		if net.is_turn(lane) or net.lanes[lane].get("kind") != "primary": continue
		if not net.takes(lane,1.95,"car"): continue
		var points := net.at[lane]
		for i in points.size()-1:
			var a := points[i]
			var b := points[i+1]
			if (a.z-line)*sense > 0.0 or (b.z-line)*sense <= 0: continue
			var pos := a.lerp(b,inverse_lerp(a.z,b.z,line))
			if absf(pos.x-around) >= best.distance: continue
			best = {"at":pos,"forward":(b-a).normalized(),"lane":lane,"s":net.along[lane][i]+a.distance_to(pos),"distance":absf(pos.x-around)}
	need(best.has("lane"),"no primary lane at line of " + one.id)
	return best


func inspect_join(a: Dictionary, b: Dictionary) -> void:
	var z: float = a.row.own[3]
	var shift: Vector3 = a.at - b.at
	need(z+shift.z == b.row.own[1], "boundary mismatch")
	for name: String in a.bridges:
		if not b.bridges.has(name): continue
		var left: Dictionary = a.bridges[name]
		var right: Dictionary = b.bridges[name]
		var residual := Vector2(left.centre).distance_to(right.centre)
		print("BRIDGE ",name," moved ",residual," m, drawn by ",a.id if left.draw else b.id)
		need(residual < .1,name + " frame disagreement")
		need(left.draw != right.draw,name + " should be visible from only one frame")
	for d in [1,-1]:
		var start := cut(a,z,d,a.row.on[1][0])
		var peer := cut(b,z+shift.z,d,b.row.on[0][0])
		if failed and (not start.has("lane") or not peer.has("lane")): return
		var largest := 0.0
		var rise := 0.0
		var on_line := 0.0
		var step := 0.0
		for m in range(-120,121,5):
			var p: Vector3 = a.net.point(start.lane,start.s+m)
			var q := p+shift
			var near: Dictionary = b.net.nearest(q, a.net.way(start.lane,start.s+m), 50.0)
			if near.is_empty():
				need(false,"next lane is missing")
				break
			var distance := q.distance_to(b.net.point(near.lane,near.s))
			var high := absf(a.ground.base(p.x,p.z)-b.ground.base(q.x,q.z))
			if m == 0:
				on_line = distance
				step = high
			largest = maxf(largest,distance)
			rise = maxf(rise,high)
		print("MEET ",a.id,"/",b.id," dir=",d," line=",on_line," height=",step," +/-120 m lane=",largest," height=",rise," xyz=",start.at," delta=",Vector3(start.at)+shift-Vector3(peer.at))
		need(largest < .6 and rise < .12,"gap > limit between "+a.id+" and "+b.id)


func corridor(a: Dictionary) -> void:
	var net: Network = a.net
	for d in [1,-1]:
		var n := cut(a,a.row.own[1],d,a.row.on[0][0])
		var s := cut(a,a.row.own[3],d,a.row.on[1][0])
		var first: Dictionary = n if d>0 else s
		var last: Dictionary = s if d>0 else n
		if not first.has("lane") or not last.has("lane"): continue
		var route := net.route(first.lane,last.lane,1.95,"car")
		need(not route.is_empty(),a.id+" not through")
		var length := 0.0
		var grade := 0.0
		var step := 0.0
		var stops := 0
		var terrain := 0.0
		for lane in route:
			var lo: float = first.s if lane == first.lane else 0.0
			var hi: float = last.s if lane == last.lane else net.length(lane)
			length += hi-lo
			need(net.is_turn(lane) or net.lanes[lane].kind == "primary","through path abandoned primary")
			var amount := maxi(1,ceili((hi-lo)/3.0))
			for i in amount:
				var distance := lerpf(lo,hi,float(i)/amount)
				var p := net.point(lane,distance)
				var h := net.way(lane,distance)
				var q := net.point(lane,lerpf(lo,hi,float(i+1)/amount))
				var slope := absf(q.y-p.y)/maxf(.01,q.distance_to(p))
				grade = maxf(grade,slope)
				var delta := absf(a.ground.base(p.x,p.z)-p.y)
				terrain = maxf(terrain,delta)
				sampled += 1
				var pose := Transform3D(Basis(Vector3.UP,atan2(-h.x,-h.z)),p)
				if not a.ground.body_clear(pose,Vector2(.975,2.44)):
					stops += 1
					if stops <= 3:print("REVIEW ",a.id," lane ",lane," at ",p)
		print("DRIVE ",a.id," dir=",d," along=",length," width 1.95m grade=",grade," deck difference=",terrain," stops=",stops," route=",route)
		need(stops == 0,a.id+" blocked highway")
		need(length > 2000 and grade < .2,a.id+" route length or grade")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		args.append(ProjectSettings.globalize_path("res://data/road.json"))
		for stretch in ["plaskett", "willow_creek", "gorda"]:
			args.append(ProjectSettings.globalize_path("res://data/stretches/" + stretch))
	if args.size() < 3:
		push_error("Give a road file and at least two consecutive stretches")
		quit(1)
		return
	for path in args:
		if not (FileAccess.file_exists(path) or FileAccess.file_exists(path.path_join("town/town.json"))):
			push_error("Missing survey data at " + path)
			quit(1)
			return
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var stretches := []
	for i in range(1,args.size()):
		var path := args[i]
		var name := path.get_file()
		for row: Dictionary in rows:
			if row.id != name: continue
			var current := open_part(path,row)
			corridor(current)
			if not stretches.is_empty():
				inspect_join(stretches[-1],current)
			stretches.append(current)
	need(stretches.size()==args.size()-1,"a road was not checked")
	for a: Dictionary in stretches:
		a.ground.release_memory()
		a.net.release_memory()
	print("NATIVE LANE CHECKS ",checks," FAILED ",failed," VEHICLE SAMPLES ",sampled)
	quit(1 if failed else 0)
