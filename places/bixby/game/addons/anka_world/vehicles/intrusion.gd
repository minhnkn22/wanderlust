extends RefCounted
## Estimate local steering-column collapse and cross-car fascia bow from two
## probes on the front bulkhead, one behind each rail. All lengths in metres.
const Car:=preload("car.gd")
var column:=Vector3.ZERO
var dash:=Vector2.ZERO
var _finishes:Array[ShaderMaterial]
var _wreck:Car.Wreck
var _front:float

func _init(car:Car,wreck:Car.Wreck)->void:
	_wreck=wreck
	_front=Car.ends(car.sheet).x
	# Only use the fixed cabin. The occupants already carry their own
	# seats, steering wheel and airbags. Door cards belong to moving doors.
	var room := Car._part(Car._first(Car.Folder.file(wreck.folder, "cabin.glb.bin")))
	for piece in room.get_children():
		if not piece.name.begins_with("cabin_"): piece.free()
	car._model.add_child(room)
	car.body.setup(room,car.sheet)
	# An occupied cabin must also show the inner face of laminated glass.
	for finish in wreck.form.get("holds",[]):
		if finish in car.body.finishes: car.body.finishes[finish].set_shader_parameter("lined",false)
	car.cabin=Car.Cabin.new()
	car.cabin.setup(car.body,car.sheet.cabin)
	# Each car owns these finishes. Keep lighting and damage on the same materials.
	_finishes=car.cabin.materials
	car.cabin.daylight(Vector3.ONE,Vector3.ONE,Vector3.UP,true)
	_wreck.changed.connect(_update)
	_update()

func _update()->void:
	var bow:=Vector2.ZERO
	for i in 2:
		var p:=Vector3(-.38 if i==0 else .38,.73,1.10-_front)
		# The bulkhead carries only the remaining stroke after a small
		# clearance, capped by the sill. The dash beam spans both rails.
		bow[i]=clampf(_wreck.at(p).z-.014,0.,.19)
	dash=bow.lerp(Vector2.ONE*(bow.x+bow.y)*.5,.22)
	var stroke:=minf(.128,dash.x*.78)
	column=Vector3(0.,.16*stroke,stroke)
	for finish in _finishes:
		finish.set_shader_parameter("bulkhead",dash)
