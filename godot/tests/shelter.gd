extends SceneTree
const Road=preload("res://road.gd")
const Pacific=preload("res://pacific.gd")

func _initialize():
	run.call_deferred()

func run():
	var route=JSON.parse_string(FileAccess.get_file_as_string("res://data/route.json"))
	var road=Road.new(route)
	var sea=Pacific.new()
	root.add_child(sea)
	sea.setup()
	var sound=sea.sound
	road.shelter.bind(sea.rain_material)
	assert(sea.rain_material.get_shader_parameter("shelter_count")==3)
	for site in [
		["canopy", road.shop*Vector3(9,1.6,0),.24],
		["counter", road.shop*Vector3(17,1.6,0),.88],
		["studio", road.home.frame*Vector3(1,1.6,0),.92],
		["terrace", road.home.frame*Vector3(1,1.6,-5.7),0.],
		["highway", road.shop*Vector3(4,1.6,0),0.],
		["above", road.shop*Vector3(18,5,0),0.]]:
		var level:float=road.shelter.amount(site[1])
		assert(absf(level-site[2])<.001)
		var at:Vector3=site[1]+Pacific.ORIGIN
		sound.shelter=0.
		sound.mix_at(at,1.,1.,4.)
		var wind:float=sound.air.volume_linear
		var surf:float=sound.wash.volume_linear
		sound.shelter=level
		sound.mix_at(at,1.,1.,4.)
		assert(absf(sound.air.volume_linear/wind-(1.-.91*level))<.001)
		if surf>.001: assert(absf(sound.wash.volume_linear/surf-(1.-.62*level))<.001)
		print(site[0]," wind gain ",snappedf(sound.air.volume_linear/wind,.001))
	var previous:=0.
	for i in 81:
		var level:float=road.shelter.amount(road.shop*Vector3(14.+i*.05,1.6,0.))
		assert(level>=previous and (i==0 or level-previous<.07))
		previous=level
	sound.shelter=0.
	sound.cabin=true
	sound.aperture=0.
	sound.mix_at(Pacific.ORIGIN,0.,1.,4.)
	var closed:float=sound.air.volume_linear
	sound.aperture=1.
	sound.mix_at(Pacific.ORIGIN,0.,1.,4.)
	assert(absf(closed/sound.air.volume_linear-.1)<.001)
	sea.set_muted(true)
	await create_timer(.35).timeout
	sea.queue_free()
	await process_frame
	await process_frame
	print("Weather shelter passed")
	quit()
