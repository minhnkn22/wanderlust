extends "res://addons/anka_world/streets/roadside.gd"
## California profile sections. Follow the edge of the actual paved deck.
## The shared road furniture renderer supplies the gravel scan and grasses.
const Terrain := preload("res://addons/anka_world/landscape/profile_land.gd")

var _section: Terrain
var _edges := []
var _border := [[], []]
var _index := 0
var _started := false


static func dress(section, settings: Dictionary) -> void:
	var edge = new()
	edge.name = "Shoulder"
	section.add_child(edge)
	edge.open(settings)
	edge._section = section.scene


func _finish_side(side: int) -> void:
	var points: Array = _border[side]
	if points.size() >= 8:
		if side == 1:
			var back := []
			for i in range(points.size()-4, -1, -4):
				back.append_array(points.slice(i,i+4))
			points = back
		_edges.append({"points":points})
	_border[side] = []


func _process(_dt: float) -> void:
	if _started:
		if not more(.75): set_process(false)
		return
	var data := _section.profile
	if data == null: return
	# The common renderer expects asphalt on the left. Reverse the coastal edge.
	var total := data.points.size()
	var began := Time.get_ticks_usec()
	while _index < total:
		var i := _index
		_index += 1
		if (data.flags[i] & 3) != 0:
			for side in 2: _finish_side(side)
			continue
		var s := data.s[i]
		var half := _section.half_at(s)
		for side in 2:
			var right := 1 if side == 0 else -1
			var p := data.points[i] + data.forward(i).cross(Vector3.UP) * right * half
			var code := data.cover[i*data.offsets.size()+data.offsets.size()/2+right*2]
			var rim := p + data.forward(i).cross(Vector3.UP) * right
			# No grass across a bay, a paved frontage or a gap over water.
			if code in [85,79] or (right > 0 and _section.kind_at(rim.x,rim.z) == "lot"):
				_finish_side(side)
				continue
			var width := 1.15 + .42 * sin(s*.073+right) + .25 * sin(s*.173)
			_border[side].append_array([p.x,p.y,p.z,width])
		if Time.get_ticks_usec()-began > 700: return
	for side in 2: _finish_side(side)
	_started = true
	lay({"version":1,"edges":_edges},_section.height_at,true)
	_edges.clear()
