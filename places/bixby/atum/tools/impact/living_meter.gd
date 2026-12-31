extends Control
## Dashboard painted in viewport pixels. The clean camera remains available with F2.
const VIEWS:=["Chase","Street cameras","Overhead","Market","Driver","Damage","Both seats","Bodywork","Cabin","Windscreen"]
const BASE:=Color("0a151fe4")
const WHITE:=Color("fcf9ed")
const MUTED:=Color("b4c7d1")
const MINT:=Color("74e4ca")
const GOLD:=Color("ffc472")
const RED:=Color("ff846f")
var run
var cam
var guide:=false
var text:=""
var until:=0.
var regular:=ThemeDB.fallback_font

func bind(scene,rig) -> void:
	run=scene
	cam=rig
	text=""
	until=0.
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	queue_redraw()

func notice(line:String) -> void:
	text=line
	until=run.clock+1.8

func panel(x:float,y:float,w:float,h:float,c:=BASE) -> void:
	draw_rect(Rect2(x,y,w,h),c)

func label(x:float,y:float,caption:String,px:=15,tone:=WHITE) -> void:
	draw_string(regular,Vector2(x,y),caption,HORIZONTAL_ALIGNMENT_LEFT,-1,px,tone)

func _draw() -> void:
	if not is_instance_valid(run): return
	var factor:=clampf(minf(size.x/1100.,size.y/620.),.48,1.36)
	draw_set_transform(Vector2.ZERO,0.,Vector2.ONE*factor)
	var extent:=size/factor
	var frame:bool=run.mode=="frame"
	var weighted:bool=run.mode=="weight"
	var wreck:bool=run.mode=="wreck"
	var highway:bool=run.mode=="pileup"
	var crossing:bool=run.mode=="junction"
	var car=run.player
	var speed:float=car.linear_velocity.length()*3.6
	var power:float=car.mechanics.power
	var tyres:int=car.car.wreck.flat.size()
	var y:=extent.y-104.
	var automatic:bool=run.driving
	var gear:="R" if car.linear_velocity.dot(car.global_basis.z)>.14 else ("P" if speed<.5 else "D")
	var signal_color:=MINT if power>.92 else GOLD if power>.3 else RED
	panel(24,22,260,44)
	panel(24,22,5,44,MINT)
	label(44,50,"ATUM    /    FRAME" if frame else "ATUM    /    WEIGHT" if weighted else "ATUM    /    WRECK" if wreck else "ATUM    /    PILEUP" if highway else ("ATUM    /    JUNCTION" if crossing else "ATUM    /    MERCADO"),18)
	label(231,50,("12.0" if run.structural else "11.0") if frame else ("11.0" if run.modern else "10.0") if weighted else "10.0" if wreck and run.enabled else "9.0" if wreck or (highway and run.latest) else ("8.0" if highway or (crossing and run.revised) else "7.0"),16,MINT)
	if run.clock<until:
		panel(24,73,260,35)
		label(43,97,text,15,GOLD)
	if Engine.time_scale<.9:
		panel(extent.x-165.,22,141,36)
		label(extent.x-151.,46,"SLOW   × 0.35",15,GOLD)
	panel(24,y,338,80)
	panel(24,y,5,80,signal_color)
	label(43,y+53,"%03d"%roundi(speed),40)
	label(128,y+34,"km/h",14,MUTED)
	label(131,y+58,gear,17,signal_color)
	label(190,y+26,"DRIVE      %3d%%"%roundi(power*100.),15,signal_color)
	panel(190,y+34,148,4,Color("566471"))
	panel(190,y+34,148*power,4,signal_color)
	var condition:="TYRES OK"
	if tyres: condition="FLAT TYRE   × %d"%tyres
	if car.mechanics.loose: condition="WHEEL LOST"
	label(190,y+63,condition,14,GOLD if tyres or car.mechanics.loose else MUTED)
	panel(24,y-32,200,28)
	var mode:="BRAKE" if automatic and run.brake_trial else ("DEMO" if automatic else "MANUAL")
	label(39,y-12,mode+"    /    "+VIEWS[cam.view].to_upper(),13)
	if frame and not guide:
		var top:=116. if run.clock<until else 74.
		var target=run.focus_car()
		var beam=target.car.wreck.sections
		var engine=target.power_mounts
		var wheel:Dictionary=target.wheels["wheel-fl"]
		var model:="DEFENDER"
		if run.trial==run.REAR_END: model="S90"
		elif run.trial in [run.CABIN,run.HEAD_ON,run.OFFSET]: model="MODEL Y"
		panel(24,top,273,121)
		label(42,top+22,run.NAMES[run.trial]+"    /    "+model,14,GOLD)
		if run.trial in [run.KERB,run.DROP]:
			label(42,top+44,"Front left hub   %+.0f mm"%(wheel.travel*1000.),14)
			label(42,top+66,"Tyre load   %d N"%roundi(wheel.load),14)
			label(42,top+88,"Body rise   %+.2f m/s"%target.linear_velocity.y,14,MUTED)
		elif beam:
			label(42,top+44,"Front   %d     Cell   %d     Rear   %d"%[roundi(beam.front*1000.),roundi(beam.cabin*1000.),roundi(beam.rear*1000.)],14)
			label(42,top+66,"Stroke in mm      Twist   %+.1f°"%rad_to_deg(beam.twist),14,MUTED)
			label(42,top+88,"Mounts broken   %d / 4"%engine.failed,14,RED if engine.failed else MINT)
		else:
			label(42,top+44,"Peak crush   %d mm"%roundi(Array(target.car.wreck.depth).max()*1000.),14)
			label(42,top+66,"11.0   /   Fixed power unit",14,MUTED)
			label(42,top+88,"Panes lost   %d"%target.car.glazing.broken_count,14)
		label(42,top+110,"Tilt   %d°      Parts off   %d"%[roundi(rad_to_deg(acos(clampf(target.global_basis.y.y,-1.,1.)))),target.mounts.loose.size()],14,GOLD)
	if weighted and not guide:
		var top:=116. if run.clock<until else 74.
		var target=run.focus_car()
		var body=target.car.wreck
		var aim:String=["ROLLOVER","EV PILLAR","DIESEL PILLAR","WHEELS FIRST","ROOF FIRST","FLOOR STRIKE"][run.trial]
		var travel:=0.
		for wheel in target.wheels.values():
			if wheel.load>0.: travel=maxf(travel,wheel.compression)
		var rail:float=target.shell_load.floor_crush if target.shell_load else 0.
		panel(24,top,268,124)
		label(42,top+22,aim+"    /    "+("MODEL Y" if run.trial==1 else "DEFENDER"),14,GOLD)
		label(42,top+44,"Peak centre height    %.2f m"%run.apex,14)
		label(42,top+66,"Tilt   %3d°      Bump   %3d mm"%[roundi(rad_to_deg(acos(clampf(target.global_basis.y.y,-1.,1.)))),roundi(travel*1000.)],14,MUTED)
		label(42,top+88,"Roof   %3d mm     Rail   %3d mm"%[roundi(body.depth[4]*1000.),roundi(rail*1000.)],14)
		label(42,top+110,"Panes lost   %d      Parts off   %d"%[target.car.glazing.broken_count,target.mounts.loose.size()],14,GOLD)
	if wreck and not guide:
		var top:=116. if run.clock<until else 74.
		var target=run.traffic if run.trial==0 else car
		var loop=target.mechanics.cooling
		panel(24,top,268,123 if loop else 58)
		var aim:String=["ROLLOVER    /    DEFENDER","PILLAR    /    MODEL Y","PILLAR    /    DEFENDER"][run.trial]
		label(42,top+22,aim,14,GOLD)
		var crush:=roundi(Array(target.car.wreck.depth).max()*1000.)
		label(42,top+44,"Crush   %d mm       Tilt   %d°"%[crush,roundi(rad_to_deg(run.max_tilt))],14)
		if loop:
			label(42,top+66,"Panes lost   %d       Parts off   %d"%[target.car.glazing.broken_count,target.mounts.loose.size()],14,MUTED)
			label(42,top+88,"Coolant   %.1f L       %d °C"%[loop.coolant,roundi(loop.temperature)],14,WHITE)
			var issue:="Oil   %.1f L"%loop.oil
			if run.trial==1: issue="Column   %d mm"%roundi(run.reactions.column.z*1000.)
			if loop.failed: issue="Shutdown   /   "+loop.failed
			label(42,top+110,issue,14,RED if loop.failed else GOLD)
	if highway and not guide:
		var top:=116. if run.clock<until else 74.
		panel(24,top,260,99)
		label(42,top+22,"DOUBLE IMPACT    /    32°" if run.squeeze else "MOTORWAY    /    120 km/h",14,GOLD)
		if run.squeeze:
			var hits:int=car.pair.peak if run.latest else mini(car.pair.hits,1)
			label(42,top+45,"Concurrent crush pairs    %d"%hits,14)
		else: label(42,top+45,"%d / 5 cars hit      %d braking"%[run.impacted.size(),run.blocked],14)
		label(42,top+66,"Max tilt    %d°      Glass    %d"%[roundi(rad_to_deg(run.max_tilt)),run.broken_panes()],14,MUTED)
		var issue:="Front bags fired" if run.reactions.deployed else "Front bags armed"
		if run.latest:
			if car.mechanics.locked: issue="Wheel seized"
			elif car.mechanics.broken: issue="Steering link broken"
			elif car.mechanics.drag>0.: issue="Panel dragging"
		label(42,top+87,issue,14,GOLD)
	if crossing and not guide:
		var top:=116. if run.clock<until else 74.
		panel(24,top,260,79)
		var scenario:="Mirrored" if run.mirror else ("Swapped" if run.swap else "Crossing")
		label(42,top+22,scenario+"    /    "+("VOLVO" if run.swap else "DEFENDER"),14,GOLD)
		var dent:=roundi(Array(car.car.wreck.depth).max()*1000.)
		var side:=roundi(Array(run.traffic.car.wreck.depth).max()*1000.)
		label(42,top+45,"Peak crush    %d  /  %d mm"%[dent,side],14)
		var belt:="Bags deployed" if run.reactions.deployed else ("Bags armed" if run.revised else "Belts only")
		label(42,top+66,belt+"    •    "+("Glass broken" if run.shop.panes[0].shattered else "Glass intact"),14,MUTED)
	if run.barrier_mode and not guide:
		panel(24,115,260,39)
		label(42,140,"NOSE    %3d mm     /    %s"%[roundi(car.car.wreck.depth[0]*1000.),run.Barrier.NAMES[run.barrier_mode]],14,GOLD)
	if not guide:
		var help:="WASD   Drive     3–5   Crash tests     H   Controls" if automatic else "Space   Brake     0   Demo     H   Controls"
		if frame: help="E   Head-on    F6–F8   Trials    F10   Roll    V   Compare    H   Help"
		if weighted: help="P / O / K   Crashes     U / Y / F   Drops     V   Compare     H   Help"
		if wreck: help="P / O / K   Trials     V   Compare     X / Z / G   Inspect     H   Help"
		if highway: help="9 / M   Trials     V   Compare     C   Views     B / N   Cabin     H   Help"
		if crossing: help="6–8   Replay     V   Compare     B / N   Cabin     H   Controls"
		var w:=regular.get_string_size(help,HORIZONTAL_ALIGNMENT_LEFT,-1,15).x+32.
		panel(extent.x-24.-w,y+40,w,40)
		label(extent.x-8.-w,y+66,help)
		return
	var lines:=[
		["W  /  S","Accelerate or reverse"],["A  /  D","Steer"],["Space  /  J","Brake or sound horn"],
		["R  /  0","From rest or replay demo"],["1  /  2","Brake from 100 or 120 km/h"],
		["3 / 4 / 5","Wall, left or right corner"],
		["6 / 7 / 8","Crossing, mirror, swap cars"],["9 / M","Motorway or double impact"],
		["P / O / K","Pileup, EV or diesel pillar"],["X / Z / G","Bodywork, cabin or glass"],
		["Q","Return to 11.0 motorway"],["U / Y / F","Wheel, roof or floor landing"],
		["E / F6","Head-on or offset collision"],["F7 / F8 / F10","Rear, kerb or trip ramp"],
		["V","Compare physics versions"],
		["C","Chase, street, overhead, shop"],
		["B / N / I","Driver, both seats or damage"],["T  /  L","Slow motion or reduce effects"],
		["F5  /  F9","Save or restore damage"],["Tab","Switch to or from Crash Lab 5"],
		["F2  /  Esc","Hide display or quit"]]
	var x:=extent.x-442.
	panel(x,73,418,524)
	label(x+22,111,"STREET CONTROLS",18,MINT)
	label(x+309,111,"H  Close",15,MUTED)
	for i in lines.size():
		label(x+22,138+i*22,lines[i][0],15,GOLD)
		label(x+143,138+i*22,lines[i][1],15)
