extends SceneTree
# Both player avatars through the real controller at uneven frame rates:
# one gait clip per gait, a crouch, a tucked flight and a clean landing.
const Game = preload("res://game.gd")
const Stride = preload("res://addons/anka_world/walking/stride.gd")
var people := preload("res://people.gd").new()
var g: Game
var failed := false


func _initialize():
	call_deferred("test")


func check(ok: bool, label: String):
	if not ok and not failed:
		push_error(label)
		failed = true
		quit(1)


func bone(part: String) -> Vector3:
	var rig := people.player.root.find_child("Skeleton3D", true, false) as Skeleton3D
	var i := rig.find_bone("Bip01_" + part)
	assert(i >= 0)
	return rig.to_global(rig.get_bone_global_pose(i).origin)


# Uneven 38 to 75 fps, or a fixed rate that is not a multiple of 60.
func frames(rate: float, seconds: float, seed_value := 11) -> Array:
	var list := []
	var random := RandomNumberGenerator.new()
	random.seed = seed_value
	var left := seconds
	while left > 0.000001:
		var dt := minf(left, 1.0 / rate if rate > 0 else random.randf_range(1.0 / 75, 1.0 / 38))
		list.append(dt)
		left -= dt
	return list


func play(rate: float, seconds: float, forward: float, fast: bool, expect := "", after := 0.0) -> int:
	var changes := 0
	var last: String = people.player.anim.current_animation
	var elapsed := 0.0
	for dt in frames(rate, seconds):
		g.advance(dt, forward, 0.0, fast)
		people.update_people(g, dt)
		elapsed += dt
		var clip: String = people.player.anim.current_animation
		if clip != last:
			changes += 1
			last = clip
		if expect and elapsed > after:
			check(clip == expect, "%s played %s for %s at %s fps" % [people.avatar_key, clip, expect, rate])
	return changes


func test():
	g = Game.new()
	g.autosave = false
	g.save_base = "user://test-avatars-" + str(OS.get_process_id())
	root.add_child(g)
	g.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json")))
	root.add_child(people)
	people.setup(g)
	for key in ["pf", "pm"]:
		people.select_avatar(key)
		check(people.avatar_key == key and g.character == key, "avatar " + key)
		for rate in [0.0, 55.0, 40.0, 144.0]:
			g.preset(2)
			for actor in g.traffic:
				actor.visible = false
			var at := g.road.pose(16860, 5.6)
			g.feet = at.origin
			g.foot_s = 16860
			g.feet.y = g.road.floor_y(g.feet, 16860)
			g.yaw = at.basis.get_euler().y
			g.facing = g.yaw
			g.foot.reset()
			play(rate, 0.5, 0, false)
			check(people.player.anim.current_animation == "Idle", "idle")
			var standing := bone("Pelvis").y - g.feet.y
			var changes := play(rate, 3.0, 1, false, "Walk", 0.1)
			changes += play(rate, 3.0, 1, true, "Run", 0.6)
			changes += play(rate, 1.0, 0, false)
			# Idle to walk to run to walk (slowing) to idle is four changes.
			check(changes <= 4, "%s changed clip %d times at %s fps" % [key, changes, rate])
			check(people.player.anim.current_animation == "Idle", "did not return to idle")
			# Crouch, tucked flight, landing.
			check(g.foot.press(), "jump refused")
			var crouch := 0.0
			var tucked := 0.0
			var airborne := 0
			for dt in frames(rate, 1.6):
				g.advance(dt)
				people.update_people(g, dt)
				var hips := bone("Pelvis").y - g.feet.y
				var ankle := minf(bone("L_Foot").y, bone("R_Foot").y) - g.feet.y
				if g.foot.state == Stride.GATHER:
					crouch = maxf(crouch, standing - hips)
				if g.foot.air:
					airborne += 1
					tucked = maxf(tucked, ankle)
					check(people.player.root.global_position.y >= g.feet.y - 0.001, "body under its feet in the air")
			check(airborne > 10, "no flight")
			check(crouch > 0.03, "%s did not crouch: %.3f" % [key, crouch])
			check(tucked > 0.12, "%s did not tuck: %.3f" % [key, tucked])
			check(g.foot.state == Stride.READY, "did not land")
			play(rate, 0.3, 0, false)
			check(absf(bone("Pelvis").y - g.feet.y - standing) < 0.01, "hips did not return")
			if rate == 0.0:
				print(key, " crouch ", snappedf(crouch, 0.001), " m, tucked ankle ", snappedf(tucked, 0.001), " m, ", changes, " clip changes")
		for station in [17740.,17830.]:
			var at:=g.road.pose(station,-8.90)
			g.feet=at.origin
			g.foot_s=station
			g.feet.y=g.road.floor_y(g.feet,station)
			check(g.feet.y>.11,"missing slab lip")
			for turn in [0.,PI/2]:
				g.facing=at.basis.get_euler().y+PI/2+turn
				for i in 24: people.update_people(g,1./60)
				var left:=bone("L_Foot").y
				var right:=bone("R_Foot").y
				print(key," ",station," turn ",turn," ankles ",left," ",right)
				check(maxf(left,right)>g.feet.y+.03,"both feet cut into kerb")
				if turn==0.: check(minf(left,right)>g.feet.y+.03,"heel cut into kerb")
				else: check(absf(left-right)>.15,"lower shoe floating")
		var kerb:=g.road.pose(16872.,6.33)
		g.feet=kerb.origin
		g.foot_s=16872.
		g.feet.y=g.road.floor_y(g.feet,g.foot_s)
		for turn in [PI/2,-PI/2]:
			g.facing=kerb.basis.get_euler().y+turn
			for i in 24: people.update_people(g,1./60.)
			print(key," kerb ",turn," root ",people.player.root.global_position.y)
			check(absf(people.player.root.global_position.y-g.feet.y)<.002,"hover at base of kerb")
		# Traverse an unobstructed lip in both directions. The rail at
		# 17740 is useful for standing poses only.
		for direction in [-1.,1.]:
			for fast in [false,true]:
				g.preset(2)
				var at:=g.road.pose(17830.,-8.94-direction*.42)
				g.feet=at.origin
				g.foot_s=17830.
				g.feet.y=g.road.floor_y(g.feet,g.foot_s)
				g.facing=at.basis.get_euler().y-direction*PI/2
				g.yaw=g.facing
				g.foot.reset()
				var last:=0.
				var peak:=0.
				for i in 105:
					var held:=i>=35 and i<35+(16 if fast else 39)
					g.advance(1./60.,float(held),0.,fast)
					people.update_people(g,1./60.)
					var h:float=people.player.root.global_position.y
					if i>=35: peak=maxf(peak,absf(last-h))
					last=h
				print(key," 17830 ",direction," run=",fast," max_dy=",snappedf(peak,.001)," end_x=",snappedf((g.feet*at).x,.01))
				check((g.feet*at).x*direction>.8,"failed to cross the lip")
				check(peak<.039,"root snapped over the lip")
	# Hidden in a corner, then swapped for the other and back in the open.
	people.select_avatar("pf")
	people._shadow_only(true)
	people.select_avatar("pm")
	people.select_avatar("pf")
	for part in people.player.root.find_children("*", "GeometryInstance3D", true, false):
		check(part.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "avatar came back invisible")
	if not failed:
		print("Both avatars keep one clip per gait and jump with a crouch and tuck")
		quit(0)
