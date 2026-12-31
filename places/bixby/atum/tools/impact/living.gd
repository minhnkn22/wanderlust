extends Node
## Main controller for the playable street. All live inputs and the recorder
## share LivingRun. The crash lab can still run as its own scene.
const Live:=preload("living_run.gd")
const Cross:=preload("junction.gd")
const FrameTest:=preload("frame_run.gd")
const WeightTest:=preload("weight_run.gd")
const WreckTest:=preload("wreck_run.gd")
const Pile:=preload("pileup.gd")
const Rig:=preload("living_camera.gd")
const Meter:=preload("living_meter.gd")
const Store:=preload("aftermath.gd")
const Lab:=preload("crash_lab.tscn")
const Bank:=preload("res://addons/anka_world/audio/bank.gd")
const Motor:=preload("res://addons/anka_world/audio/car_sound.gd")
const Voices:=preload("res://addons/anka_world/audio/voices.gd")
const SAMPLES:="res://assets/sounds/everyday/sounds"
const DT:=1./60.
@export var open_frame:=false
@export var open_weight:=false
@export var open_wreck:=false
@export var open_pileup:=false
@export var open_junction:=false
var run:Live
var cam:Rig
var dash:Meter
var motor:Motor
var voices:Voices
var shelf:Bank
var lab:Node
var reduced:=false
var slow:=false
var save_path:=Live.SAVE
var frame_path:="user://frame-12.save"
var weight_path:="user://weight-11.save"
var wreck_path:="user://wreck-10.save"
var pile_path:="user://pileup-9.save"
var cross_path:="user://junction-8.save"
var _rate:=1.

func _ready() -> void:
	build.call_deferred()

func build() -> void:
	_rate=Engine.time_scale
	shelf=Bank.open(SAMPLES+".json",SAMPLES+".bin")
	if open_frame: crossing(15+FrameTest.HEAD_ON)
	elif open_weight: crossing(9)
	elif open_wreck: crossing(6)
	elif open_pileup: crossing(4)
	elif open_junction: crossing()
	else: start()
	get_tree().physics_frame.connect(_step)

func _silence() -> void:
	if is_instance_valid(motor): motor.stop()
	if is_instance_valid(voices): voices.silence(true)
	if is_instance_valid(run): run.sounds.stop()

func crossing(kind:=1,revised:=true) -> void:
	# Keep a chosen review angle across replays and version changes.
	var prior:=cam.view if cam and run is Cross else Rig.ROAD
	start(true,{},0.,0,kind,revised)
	cam.view=Rig.ROAD if kind<6 and prior>=Rig.NOSE else prior
	cam.fresh=true
	cam.track(run,DT)

func start(auto:=true,restored:={},test_speed:=0.,barrier_mode:=0,cross:=0,revised:=true) -> void:
	if lab:
		lab.free()
		lab=null
	if run:
		_silence()
		run.free()
	if not cam:
		cam=Rig.new()
		add_child(cam)
	cam.view=Rig.CHASE
	cam.fresh=true
	cam.make_current()
	var incident:Dictionary=restored.get("incident",{})
	if cross>=15 or incident.get("frame_run",false):
		var frame:=FrameTest.new()
		frame.trial=incident.get("trial",cross-15)
		frame.structural=incident.get("structural",revised)
		run=frame
		cam.view=Rig.ROAD
	elif cross>=9 or incident.get("weight_run",false):
		var trial:=WeightTest.new()
		trial.trial=incident.get("trial",cross-9)
		trial.modern=incident.get("modern",revised)
		run=trial
		cam.view=Rig.ROAD
	elif cross in [6,7,8] or incident.get("wreck_run",false):
		var test:=WreckTest.new()
		test.trial=incident.get("trial",cross-6)
		test.enabled=incident.get("enabled",revised)
		run=test
		cam.view=Rig.ROAD
	elif cross in [4,5] or incident.get("pileup",false):
		var highway:=Pile.new()
		highway.squeeze=incident.get("squeeze",cross==5)
		highway.latest=incident.get("latest",revised)
		run=highway
		cam.view=Rig.ROAD
	elif cross or incident.get("junction",false):
		var trial:=Cross.new()
		trial.mirror=incident.get("mirror",cross==2)
		trial.swap=incident.get("swap",cross==3)
		trial.revised=incident.get("revised",revised)
		run=trial
		cam.view=Rig.ROAD
	else: run=Live.new()
	run.driving=auto
	run.barrier_mode=clampi(restored.get("incident",{}).get("barrier",barrier_mode),0,3)
	if run.barrier_mode:
		run.launch_kmh=57.394 if run.barrier_mode==Live.Barrier.WALL else 65.06
		cam.view=Rig.ROAD
	if test_speed>0.:
		run.brake_trial=true
		run.launch_kmh=test_speed
	if not auto: run.launch_kmh=0.
	run.detail=not reduced
	add_child(run)
	voices=Voices.new()
	run.add_child(voices)
	voices.setup(shelf,5)
	motor=Motor.new()
	run.add_child(motor)
	motor.setup(shelf,voices,run.player.car)
	if not dash:
		dash=Meter.new()
		add_child(dash)
	dash.guide=false
	dash.visible=true
	dash.bind(run,cam)
	if restored:
		if Store.restore(run,restored): dash.notice("Street restored")
		else:
			start(false)
			dash.notice("Incompatible snapshot")
			return
	cam.track(run,DT)

func _step() -> void:
	if not run or lab: return
	# Creation during an input event can precede the first Jolt step.
	# Match a cold launch by sampling the driver after the first roll.
	if run.driving and run.clock==0. and is_equal_approx(run.player.position.z,58.): return
	var dt:=DT*Engine.time_scale
	var was_auto:=run.driving
	run.step(dt,cam)
	if was_auto and run.trapped and not run.driving:
		cam.view=Rig.CHASE
		cam.fresh=true
		dash.notice("Stuck   •   WASD or R to reset")
	cam.track(run,dt)
	voices.listener=cam.global_position
	var loop=run.player.mechanics.cooling
	motor.sync(dt,cam.global_position,{"inside":cam.view in [Rig.BELT,Rig.DASH,Rig.CABIN],"awake":(not loop or not loop.failed) and run.player.mechanics.transmission>0.,
		"horn":Input.is_physical_key_pressed(KEY_J),"load":absf(run.player.drive_force)*run.player.mechanics.transmission/13200.*(loop.factor if loop else 1.)})
	dash.queue_redraw()

func snapshot_path()->String:
	if run is FrameTest: return frame_path
	if run is WeightTest: return weight_path
	if run is WreckTest: return wreck_path
	if run is Pile: return pile_path
	return cross_path if run is Cross else save_path

func _input(event:InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo: return
	var key:int=event.physical_keycode
	if key==KEY_TAB:
		if lab:
			start()
		elif run:
			Engine.time_scale=_rate
			slow=false
			dash.hide()
			_silence()
			run.free()
			run=null
			cam.free()
			cam=null
			lab=Lab.instantiate()
			add_child(lab)
		return
	if not run or lab: return
	match key:
		KEY_ESCAPE: get_tree().quit()
		KEY_R: start(false)
		KEY_0: start()
		KEY_1,KEY_2:
			var speed:=100. if key==KEY_1 else 120.
			start(true,{},speed)
			dash.notice("Full brake from %d km/h"%int(speed))
		KEY_3,KEY_4,KEY_5:
			var mode:=int(key-KEY_3)+1
			start(true,{},0.,mode)
			dash.notice(Live.Barrier.NAMES[mode]+"   •   T for slow motion")
		KEY_6,KEY_7,KEY_8:
			crossing(int(key-KEY_6)+1,run.revised if run is Cross else true)
		KEY_9:
			crossing(4,run.latest if run is Pile else true)
		KEY_M:
			crossing(5,run.latest if run is Pile else true)
		KEY_E,KEY_F6,KEY_F7,KEY_F8,KEY_F10:
			var which:=[KEY_E,KEY_F6,KEY_F7,KEY_F8,KEY_F10].find(key)
			crossing(15+FrameTest.HEAD_ON+which,run.structural if run is FrameTest else true)
		KEY_Q:
			crossing(9)
		KEY_P,KEY_O,KEY_K,KEY_U,KEY_Y,KEY_F:
			var index:=[KEY_P,KEY_O,KEY_K,KEY_U,KEY_Y,KEY_F].find(key)
			if run is FrameTest: crossing(15+index,run.structural)
			elif run is WeightTest or index>=WeightTest.DROP:
				crossing(9+index,run.modern if run is WeightTest else true)
			else: crossing(6+index,run.enabled if run is WreckTest else true)
		KEY_X,KEY_Z,KEY_G:
			if run is WreckTest:
				var angle:=Rig.NOSE if key==KEY_X else (Rig.GLASS if key==KEY_G else Rig.CABIN)
				cam.view=Rig.ROAD if cam.view==angle else angle
				cam.fresh=true
				dash.notice(dash.VIEWS[cam.view])
		KEY_V:
			if run is FrameTest: crossing(15+run.trial,not run.structural)
			elif run is WeightTest: crossing(9+run.trial,not run.modern)
			elif run is WreckTest: crossing(6+run.trial,not run.enabled)
			elif run is Pile: crossing(5 if run.squeeze else 4,not run.latest)
			elif run is Cross: crossing(2 if run.mirror else (3 if run.swap else 1),not run.revised)
			else: crossing()
		KEY_H:
			dash.visible=true
			dash.guide=not dash.guide
		KEY_F2: dash.visible=not dash.visible
		KEY_L:
			reduced=not reduced
			run.detail=not reduced
			dash.notice("Reduced effects" if reduced else "Full effects")
		KEY_T:
			slow=not slow
			Engine.time_scale=.35 if slow else _rate
			dash.notice("Slow motion" if slow else "Normal speed")
		KEY_F5:
			if run is Cross:
				for car in run.cars:
					if (car.pair and car.pair.active) or (car.shell_load and car.shell_load.active):
						dash.notice("Wait for contact to end")
						return
			dash.notice("Street saved" if Store.save(run,"living",snapshot_path()) else "Save failed")
		KEY_F9:
			var data:=Store.read(snapshot_path())
			if data.get("mode")=="living": start(false,data)
			else: dash.notice("No valid street snapshot")
		KEY_N:
			if run is Cross:
				cam.view=Rig.ROAD if cam.view==Rig.DASH else Rig.DASH
				cam.fresh=true
				dash.notice(dash.VIEWS[cam.view])
		KEY_B,KEY_I,KEY_C:
			match key:
				KEY_B: cam.view=Rig.CHASE if cam.view==Rig.BELT else Rig.BELT
				KEY_I: cam.view=Rig.CHASE if cam.view==Rig.INSPECT else Rig.INSPECT
				KEY_C: cam.view=(cam.view+1)%4 if cam.view<4 else Rig.CHASE
			cam.fresh=true
			dash.notice(dash.VIEWS[cam.view])
		KEY_W,KEY_S,KEY_A,KEY_D,KEY_SPACE:
			if run.driving:
				run.driving=false
				if cam.view in [Rig.ROAD,Rig.SHOP]:
					cam.view=Rig.CHASE
					cam.fresh=true
				dash.notice("Manual control")
			dash.guide=false

func _exit_tree() -> void:
	_silence()
	Engine.time_scale=_rate
