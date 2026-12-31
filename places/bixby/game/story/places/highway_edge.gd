extends "res://addons/anka_world/streets/roadside.gd"
## California profile sections. Follow the edge of the actual paved deck.
## The shared road furniture renderer supplies the gravel scan and grasses.
const Terrain := preload("res://addons/anka_world/landscape/profile_land.gd")

var _section: Terrain
var _edges := []
var _border := [[], []]
var _index := 0
var _started := false
var _reflectors := []
var _pattern := {}
var _last := [-INF,-INF]
var _survey_rails := []


static func dress(section, settings: Dictionary, markers := {}) -> void:
	if section.has_node("Shoulder"): return
	var edge = new()
	edge._pattern = markers
	edge._survey_rails = section.get_parent().row(section.id).get("rails",[])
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


# Same curvature rule as tools/streets/roadside.py, applied directly
# to the moving survey. Rails, frontage, steep drops and paved bays win.
func _mark(i: int, side: int, edge: Vector3, forward: Vector3) -> void:
	var data := _section.profile
	if _pattern.is_empty() or i == 0 or i+1 >= data.s.size(): return
	var s := data.s[i]
	if s - data.s[0] < 12. or data.s[-1] - s < 12.: return
	var rad := (data.s[i+1]-data.s[i-1])/maxf(.00001,data.forward(i-1).angle_to(data.forward(i+1)))
	var apart := float(_pattern.straight) if rad > _pattern.curve else clampf(1.66*sqrt(maxf(rad-15.,0.)),_pattern.tight[0],_pattern.tight[1])
	if s - float(_last[side]) < apart: return
	var direction := 1 if side == 0 else -1
	for rail: Dictionary in _survey_rails:
		if rail.line[0][1]*direction > 0 and s >= rail.line[0][0]-4. and s <= rail.line[-1][0]+4.: return
	var p := edge + forward.cross(Vector3.UP) * direction * float(_pattern.out)
	var h := _section.terrain_height(p.x,p.z)
	if not is_finite(h) or absf(h-p.y) > .56: return
	_reflectors.append_array([p.x,p.y,p.z,atan2(-forward.x*direction,-forward.z*direction)])
	_last[side] = s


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
			if code in [85,79] or _section.kind_at(rim.x,rim.z) == "lot":
				_finish_side(side)
				continue
			_mark(i,side,p,data.forward(i))
			var width := 1.15 + .42 * sin(s*.073+right) + .25 * sin(s*.173)
			_border[side].append_array([p.x,p.y,p.z,width])
		if Time.get_ticks_usec()-began > 700: return
	for side in 2: _finish_side(side)
	_started = true
	lay({"version":1,"edges":_edges,"posts":_reflectors},_section.height_at,true)
	_edges.clear()
