extends SceneTree
const Game = preload("res://game.gd")
var g:=Game.new()
var h
var failed:=false

func _initialize(): run.call_deferred()
func check(ok,label):
	if not ok and not failed:
		failed=true
		push_error(str(label," at ",g.feet*h.frame," choice ",g.interaction()))

func walk(x,z):
	if failed:return
	var goal: Vector3=h.frame*Vector3(x,0,z)
	for i in 1800:
		var d:=goal-g.feet
		d.y=0.
		var pace: float=g.foot.velocity.length()
		if d.length()<.024 and pace<.05:
			g.step(1./60.)
			return
		g.yaw=atan2(-d.x,-d.z)
		# Release the key a stopping distance early, as a player would.
		g.step(1./60.,0. if d.length()<maxf(.024,pace/19.+.004) else 1.)
	check(false,str("Blocked toward ",x," ",z))

func via(site: Transform3D,x,z):
	var goal: Vector3=site*Vector3(x,0,z)*h.frame
	walk(goal.x,goal.z)

func use(action):
	check(g.interaction()==action,"Expected "+action)
	if not failed: g.press(KEY_E)

func run():
	quit(1)
	g.autosave=false
	g.save_base="user://studio-"+str(OS.get_process_id())
	root.add_child(g)
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	h=g.road.home
	# Drive from the café, round the parked car and use the existing gate.
	g.preset(1)
	g.destination=h.site.parking
	g.press(KEY_G)
	for i in 13000:
		g.step(1./60.)
		if not g.assist: break
	var site=g.road.frame(g.route.destinations[h.site.parking].s)
	check(not g.assist and g.speed==0 and absf((g.car.position*site).z)<.7,"Parked by dunes")
	g.press(KEY_F)
	for i in 320:g.step(1./60.)
	check(not g.driving and not g.boarding,"Exit")
	via(site,-9.4,3.3)
	via(site,-13.6,3.3)
	via(site,-13.6,0.)
	via(site,-17.5,0.)
	walk(0,6.)
	walk(0,2.)
	check(h.indoors(g.feet),"Walk in from car")
	walk(0,6.)
	via(site,-17.5,0.)
	via(site,-13.6,0.)
	via(site,-13.6,3.3)
	via(site,-9.4,3.3)
	via(g.car.transform,-1.78,.36)
	g.press(KEY_F)
	for i in 480:g.step(1./60.)
	check(g.driving and not g.boarding,"Reboard after home visit")
	if not failed: print("Assisted trip, gate, door, home and return to parked car passed")
	g.press(KEY_6, true)
	check(not g.driving and g.first_person and g.hour==7.25,"Morning start")
	g.energy=12
	use("sleep")
	check(g.hour==15.25 and g.energy==100,"Sleep")
	walk(1.68,-3.36)
	use("curtain")
	walk(0,-3.36)
	walk(0,-5.16)
	walk(-2.73,-5.16)
	use("chair")
	check(g.seated and h.shades and g.save_trip(),"Save on deck")
	g.preset(1)
	check(g.load_trip() and g.seated and h.shades,"Resume on deck")
	use("stand")
	walk(0,-5.16)
	walk(0,-1.1)
	walk(-2.76,-1.1)
	use("sofa")
	use("stand")
	walk(0,-1.1)
	walk(0,3.06)
	walk(-.8,3.06)
	use("lamp")
	walk(-.8,2.69)
	walk(-2.38,2.69)
	use("brew")
	check(g.sips==3 and h.lit,"Brew")
	use("brew")
	check(g.sips==3,"No duplicate")
	walk(-4.,2.7)
	use("meal")
	check(g.food==100,"Breakfast")
	walk(0,2.7)
	walk(0,3.1)
	walk(1.62,3.1)
	walk(1.62,2.7)
	walk(2.3,2.7)
	use("water_home")
	walk(3.25,2.7)
	walk(3.25,2.85)
	use("wash")
	walk(3.25,1.87)
	walk(3.65,1.87)
	use("wc_home")
	check(g.comfort==100,"Washroom")
	walk(1.61,1.87)
	walk(1.61,3.1)
	walk(0,3.1)
	check(g.save_trip("auto"),"Autosave")
	g.preset(3)
	check(g.load_trip("auto") and h.lit and g.sips==3 and h.shades,"Home continuity")
	check(not g.clear_foot(h.frame*Vector3(-2.76,0,-.28)),"Sofa collision")
	check(not g.clear_foot(h.frame*Vector3(2.,0,-4)),"Glass")
	walk(0,6.)
	walk(21.,6.)
	check(not h.floor_at(g.feet),"Street access")
	walk(0,6.)
	walk(0,2.)
	check(h.indoors(g.feet),"Reentry")
	# A pre-home save could be standing on the future bed footprint.
	var legacy:=g.snapshot()
	legacy.erase("home")
	legacy.feet=h.frame*Vector3(3,-.15,0)
	var file:=FileAccess.open(g.save_base+".manual",FileAccess.WRITE)
	file.store_var(legacy)
	file.close()
	check(g.load_trip() and not h.lit and not h.shades and g.clear_foot(g.feet),"Legacy recovery")
	var moved:Dictionary=h.site.duplicate()
	moved.s+=18.
	moved.angle+=.6
	var alternate=load("res://home.gd").new(g.road,moved)
	check(alternate.blocked(alternate.frame*Vector3(-2.75,0,-.28),.245),"Moved sofa")
	check(alternate.action(alternate.frame*Vector3(1.6,0,-.24))=="sleep","Moved bed")
	for slot in [".auto",".manual"]:
		DirAccess.remove_absolute(g.save_base+slot)
	if not failed:print("Studio walk, both seats, fixtures, sleep, saved coffee, collision, exit and return passed")
	g.free()
	quit(1 if failed else 0)
