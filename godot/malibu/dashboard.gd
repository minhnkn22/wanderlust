extends Node2D
# A native instrument on the original panel mesh. Draw the same sampled
# route used by physics, reversing screen Z so north is at the top.
var game
var last_key := []
var ink: Color
var muted: Color
var accent := Color("2d82f2")

const Parking := preload("res://addons/anka_world/vehicles/rear_camera.gd")
var parking: Parking

func update_panel(g, in_cabin: bool, dt: float, cut: bool):
	var reverse: bool = g.driver_view and not g.pedestrian and g.gear == "R"
	var sampled := false
	if reverse:
		if not parking:
			parking = Parking.new()
			add_child(parking)
			parking.setup(g.get_world_3d(), g.route.vehicle.parking, Rect2(275, 70, 489, 326), 1 | (1 << 9))
		# As dark as main.gd takes it to be for the lamps of the others.
		sampled = parking.refresh(g.car.global_transform, g.wheel_angle, 1.0 - smoothstep(0.0, 0.22, sin((g.hour - 6.0) * PI / 12.0)), dt, cut)
	elif parking:
		parking.hide()
	if not in_cabin: return
	game = g
	var key = [
		roundi(abs(g.speed) / g.route.mph), roundi(g.battery), g.assist, g.destination,
		int(g.station / 3.), int(g.hour * 60), g.charging, g.cruise_mph, g.gear,
		g.music_track, g.music_volume, g.music_paused or g.paused, g.muted, g.blink
	]
	if key != last_key:
		last_key = key
		queue_redraw()
	elif not sampled:
		return
	get_viewport().render_target_update_mode = SubViewport.UPDATE_ONCE

func text_at(s,x,y,size,color):
	draw_string(ThemeDB.fallback_font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func draw_music():
	# The footer stays clear of both the map and the live parking feed.
	var mint := Color("85ebd3")
	if not game.music_track:
		text_at("Y   " + game.MUSIC[0], 300, 449, 23, Color("bbcbd8"))
		return
	var paused: bool = game.music_paused or game.paused
	if paused:
		for x in [184, 196]:
			draw_rect(Rect2(x, 428, 7, 24), mint)
	else:
		draw_colored_polygon(PackedVector2Array([Vector2(184,427),Vector2(205,440),Vector2(184,453)]), mint)
	text_at(game.MUSIC[game.music_track], 222, 451, 32, Color.WHITE)
	var level := "%d%%" % roundi(game.music_volume * 100)
	var status := "Muted" if game.muted else "Paused" if paused else level
	text_at(status, 434, 448, 22, mint)
	draw_rect(Rect2(530, 436, 78, 7), Color("405466"))
	if not game.muted:
		draw_rect(Rect2(530, 436, 78 * game.music_volume, 7), mint)

func draw_map(dark: bool):
	draw_rect(Rect2(270,0,498,409),Color("313e40") if dark else Color("dae5d8"))
	var road := PackedVector2Array()
	var shore := PackedVector2Array([Vector2(270,421)])
	var here = game.road.frame(game.station).origin
	for i in range(-24,25):
		var point = game.road.frame(game.station+i*20).origin
		var pixel = Vector2(clampf(502+(here.z-point.z)*.45,340,740),205-i*9)
		road.append(pixel)
		shore.append(pixel-Vector2(58,0))
	shore.append(Vector2(270,-11))
	draw_colored_polygon(shore,Color("1c3c53") if dark else Color("a0cee1"))
	draw_polyline(road,Color.WHITE,11,true)
	draw_polyline(road,accent,6,true)
	draw_circle(road[24],13,Color.WHITE)
	draw_circle(road[24],9,accent)

func _draw():
	if not game: return
	var dark = game.hour<6 or game.hour>=18.5
	ink = Color("eef3f6") if dark else Color("18242f")
	muted = Color("a0afbd") if dark else Color("596876")
	var paper = Color("202930") if dark else Color("f4f7f8")
	draw_rect(Rect2(0,0,768,470),paper)
	var reverse = game.gear == "R"
	if not reverse: draw_map(dark)
	draw_rect(Rect2(286,14,268,51),paper)
	text_at("Rear camera" if reverse else game.route.destinations[game.destination].name,302,48,23,ink)
	for i in 4:
		var letter = "PRND"[i]
		text_at(letter,18+i*25,33,18,accent if letter == game.gear else muted)
	text_at("%d%%"%roundi(game.battery),180,33,18,ink)
	text_at(str(roundi(abs(game.speed)/game.route.mph)),28,125,82,ink)
	text_at("MPH",36,156,19,muted)
	for side in [-1,1]:
		if game.blink != 2 and game.blink != side: continue
		var tip := Vector2(134+side*116,196)
		draw_colored_polygon(PackedVector2Array([tip,tip+Vector2(-side*24,-19),tip+Vector2(-side*24,-8),tip+Vector2(-side*44,-8),
			tip+Vector2(-side*44,8),tip+Vector2(-side*24,8),tip+Vector2(-side*24,19)]),Color("25c26b"))
	text_at(str(int(game.cruise_mph)),172,104,33,accent)
	text_at("AUTO" if game.assist else "SET",172,132,18,accent)
	var mins = int(game.hour*60)
	text_at("%02d:%02d"%[int(mins/60),mins%60],657,46,21,ink)
	for i in [-1,1]:
		draw_line(Vector2(134+i*36,184),Vector2(134+i*106,403),muted,3,true)
	draw_rect(Rect2(111,292,48,76),ink)
	draw_rect(Rect2(115,297,40,66),Color.WHITE)
	draw_rect(Rect2(118,307,34,30),muted)
	draw_rect(Rect2(0,409,768,61),Color("131b24"))
	draw_music()
	text_at("CHARGING" if game.charging else "REVERSE" if reverse else "DRIVE" if game.gear == "D" else "PARK",30,449,20,Color.WHITE)
	text_at("%d m"%abs(game.route.destinations[game.destination].s-game.station),639,449,20,Color.WHITE)


# How light the page is, 1 for white, for what the screen sheds on the cabin.
func lightness() -> float:
	if not game: return 0.0
	return 0.16 if game.hour<6 or game.hour>=18.5 else 0.85
