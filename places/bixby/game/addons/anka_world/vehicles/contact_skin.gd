extends RefCounted
## Coarse collision skin for a nearby free chassis. Sample the SAME displacement
## field used to draw the car. Convex strips keep a local indentation open.
## Build lazily on crush, never per tick or while Jolt reports contacts.
const Wreck := preload("wreck.gd")
const ACROSS := [-1.,-.61,-.36,-.15,.15,.36,.61,1.]
const BULKHEADS := [-1.,-.4,.4,1.]
const ALONG := [-1.,-.55,-.20,0.,.20,.55,1.]
const ROOF := [-1.,0.,1.]
const WHOLE := [-1.,1.]
var dirty := false
var active := false
var revisions := 0
## Avoid notifying Jolt about unchanged cells when neighbouring damage
## grows over successive ticks. The cache contains local hull points.
var reuse := false
var writes := 0
var reused := 0
var _previous: Array[PackedVector3Array] = []
var cells: Array[CollisionShape3D] = []
var _stock: Array[CollisionShape3D] = []
var _used := 0
var _wreck: Wreck

func bind(lower: CollisionShape3D, upper: CollisionShape3D, wreck: Wreck) -> void:
	_stock.assign([lower,upper])
	_wreck=wreck
	wreck.changed.connect(mark)
	mark()
	update()

func mark() -> void:
	dirty=true

func update() -> void:
	if not dirty: return
	dirty=false
	var d:=_wreck.depth
	var end_damage:=maxf(d[0],d[1])>.01
	var side_damage:=maxf(d[2],d[3])>.01
	var roof_damage:=d[4]>.01
	var floor_damage:=_wreck.rails!=Vector4.ZERO
	var frame:=_wreck.sections!=null and (_wreck.sections.work>0. or floor_damage)
	if not active and not (end_damage or side_damage or roof_damage or floor_damage): return
	_used=0
	active=end_damage or side_damage or roof_damage or floor_damage
	_stock[0].disabled=active
	_stock[1].disabled=side_damage or roof_damage or (frame and active)
	if active:
		# Split only across damaged faces. At most 42 lower hulls when
		# ends and a side are pressed. A nose hit takes 7, or 21
		# when the lower layer also follows the two bulkheads.
		var xs:=ACROSS if end_damage else (ROOF if floor_damage else WHOLE)
		var zs:=ALONG if side_damage else (BULKHEADS if frame else (ALONG if floor_damage else WHOLE))
		_layer(_stock[0], xs, zs, false)
		if _stock[1].disabled: _layer(_stock[1],ROOF if roof_damage else WHOLE,ALONG if side_damage or roof_damage else WHOLE,true)
	for i in range(_used,cells.size()): cells[i].disabled=true
	revisions+=1

func _layer(stock: CollisionShape3D, xs: Array, zs: Array, cab: bool) -> void:
	var half:Vector3=stock.shape.size*.5
	var grid:=PackedVector3Array()
	for z in zs:
		for x in xs:
			var p:=stock.position+Vector3(x*half.x,0.,z*half.z)
			var moved:=point(p)
			var bottom:=moved-Vector3.UP*half.y
			var top:=moved+Vector3.UP*half.y
			var rise:=_wreck.sections.offset(p).y if _wreck.sections else 0.
			bottom.y+=rise
			top.y+=rise
			if cab:
				var roof:=_wreck.at(p+Vector3.UP*half.y)
				top.y+=clampf(roof.y-rise,-half.y*1.52,0.)
			elif not _wreck.sections and _wreck.rails!=Vector4.ZERO:
				bottom.y+=clampf(_wreck.at(p-Vector3.UP*half.y).y,0.,half.y*.7)
			grid.append(bottom)
			grid.append(top)
	var stride:=xs.size()*2
	for iz in zs.size()-1:
		for ix in xs.size()-1:
			var index:=iz*stride+ix*2
			var points:=grid.slice(index,index+4)
			points.append_array(grid.slice(index+stride,index+stride+4))
			_cell(points)

func _cell(points: PackedVector3Array) -> void:
	var cell: CollisionShape3D
	if _used==cells.size():
		cell=CollisionShape3D.new()
		var hull:=ConvexPolygonShape3D.new()
		hull.margin=.008
		hull.points=points
		cell.shape=hull
		_stock[0].get_parent().add_child(cell)
		cells.append(cell)
		writes+=1
		_previous.append(points if reuse else PackedVector3Array())
	else:
		cell=cells[_used]
		if reuse and _previous[_used]==points:
			reused+=1
		else:
			cell.shape.points=points
			writes+=1
			_previous[_used]=points if reuse else PackedVector3Array()
		if cell.disabled: cell.disabled=false
	_used+=1

func point(p: Vector3) -> Vector3:
	# Sample the beltline in plan. _layer adds the roof and floor heights.
	# Hood folds are too thin to carry the chassis.
	var shift:=_wreck.at(p)
	return p+Vector3(shift.x,0.,shift.z)

func includes(p:Vector3, allowance:float) -> bool:
	var box:=_stock[0]
	var h:Vector3=box.shape.size*.5
	var mid:=box.position
	var rise:=_wreck.sections.offset(p).y if _wreck.sections else 0.
	if absf(p.y-mid.y-rise)>h.y+allowance: return false
	if not _wreck.sections and _wreck.rails!=Vector4.ZERO:
		var floor_y:=mid.y-h.y
		var bend:=_wreck.at(Vector3(p.x,floor_y,p.z)).y
		if p.y < floor_y+clampf(bend,0.,h.y*.7)-allowance: return false
	var q:=Vector3(p.x,mid.y,p.z)
	return (p.z>=point(Vector3(p.x,q.y,mid.z-h.z)).z-allowance and
		p.z<=point(Vector3(p.x,q.y,mid.z+h.z)).z+allowance and
		p.x>=point(Vector3(-h.x,q.y,p.z)).x-allowance and
		p.x<=point(Vector3(h.x,q.y,p.z)).x+allowance)
