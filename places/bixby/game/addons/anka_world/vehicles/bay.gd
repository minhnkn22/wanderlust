extends MeshInstance3D
## Stock compartments and running gear, installed after wear and before
## panel_mounts.setup splits the paint. Dimensions and estimates in bay.md.
const Car := preload("car.gd")
const Finish := preload("bay.gdshader")
const CACHE := &"_anka_bay"
# Paint triangle counts as in panel_ranges.gd. Radiator Z and top Y,
# firewall Z, underside Y. In the original mesh's metres.
const FIT := {
	109201: Vector4(-2.08,.705,-1.07,.175),
	36621: Vector4(-1.70,1.035,-.82,.295),
	53400: Vector4(-2.075,.745,-.86,.15),
}
# Alpha carries the metallic fraction.
const BLACK := Color("15181b06")
const RUBBER := Color("292b2e06")
const COVER := Color("41454a15")
const IRON := Color("6367688a")
const ALLOY := Color("a4adb2a8")
const CLIP := Color("d6d9d7bb")
const PIPE := Color("948574ac")
var _tool: SurfaceTool
var electric := false
var power_pivot := Vector3.ZERO # engine block or front drive housing
var _moving := false


func setup(car: Car) -> void:
	name = "Bay"
	car._model.add_child(self)
	var paint := car.body.node("body", "paint")
	if not paint or car.body.finishes.has("bay"): return
	var count := int(paint.mesh.surface_get_array_index_len(0) / 3)
	if not FIT.has(count): return
	electric = car.sheet.has("port")
	var fit: Vector4 = FIT[count]
	power_pivot = Vector3(0.,fit.w+.107,-car.axle*.5) if electric else Vector3(0.,fit.y-.12,(fit.x+fit.z)*.5)
	if not paint.mesh.has_meta(CACHE):
		_tool = SurfaceTool.new()
		_tool.begin(Mesh.PRIMITIVE_TRIANGLES)
		_compartment(fit.x, fit.y, fit.z)
		_floor(car.axle * .5, fit.w)
		_tool.index()
		paint.mesh.set_meta(CACHE, _tool.commit())
		_tool = null
	mesh = paint.mesh.get_meta(CACHE)
	var mat := ShaderMaterial.new()
	mat.shader = Finish
	# One more finish on this instance joins Car._bent and Car._place,
	# including repair, rewear and the transition between two hits.
	car.sheet.finishes.bay = {"kind":"bay"}
	car.body.finishes.bay = mat
	if car.wreck and not car.wreck.whole(): car.wreck.dress({"bay":mat})
	material_override = mat
	cast_shadow = paint.cast_shadow
	extra_cull_margin = .4


# Mark a rigid subassembly inside the same shared mesh. Each car owns
# its shader transform. The ordinary 11.0 bay leaves mounted false.
func power_pose(offset: Vector3, rotation: Vector3) -> void:
	if not material_override: return
	var turn := Basis.from_euler(rotation)
	var pose := Transform3D(turn, power_pivot + offset - turn * power_pivot)
	material_override.set_shader_parameter("unit_pose", Projection(pose))
	material_override.set_shader_parameter("mounted", true)


func _compartment(front: float, y: float, rear: float) -> void:
	var z := (front + rear) * .5
	var length := rear - front
	# Wheel tubs, bulkhead, tray, radiator with pressed side tanks,
	# cooling fins and the crossmember behind the front crash cover.
	_box(0, y-.4, z, 1.19,.12,length, BLACK)
	_box(0, y-.11, rear, 1.25,.55,.075, RUBBER)
	_box(0, y+.134, rear-.064, 1.13,.041,.082, COVER)
	for i in range(-7,8):
		_box(.043*i,y+.155,rear-.064,.024,.006,.057,BLACK)
	_box(0, y-.2, front, 1.03,.42,.085, BLACK)
	for i in 17:
		_box(0, y-.375+.021*i, front-.05, .93,.009,.019, IRON)
	for side in [-1,1]:
		_box(.535*side, y-.19, front, .10,.45,.117, COVER)
		_box(.56*side, y-.19, z, .10,.44,length, RUBBER)
		_box(.52*side, y+.02, z+.05, .067,.044,length-.09, IRON)
		for i in 4:
			_bolt(.52*side,y+.05,front+.15+i*.195)
		_box(.43*side,y-.31,front+.1,.12,.12,.46,IRON)
	_box(0, y-.32, front-.145, 1.12,.094,.063, ALLOY)
	_box(0, y-.322, front-.179, 1.08,.028,.009, IRON)
	_box(0, y+.006, front, 1.01,.039,.11, COVER)
	_box(0, y+.029, front, .145,.018,.08, ALLOY)
	_box(0, y+.039, front, .066,.011,.041, BLACK)
	if electric:
		_frunk(y,z)
	else:
		_engine(y,z)
	# Cap and expansion bottle on the return line.
	_box(-.404, y+.042, rear-.15, .145,.136,.16, Color("b2ab9504"))
	_tube(Vector3(-.404,y+.104,rear-.15), Vector3(-.404,y+.144,rear-.15), .044, Color("2d65a806"))


func _frunk(y: float, z: float) -> void:
	_box(0, y-.227, z, .91,.065,.64, COVER)
	for side in [-1,1]:
		_box(.424*side,y-.077,z,.065,.28,.63,RUBBER)
		_box(.424*side,y+.07,z,.072,.02,.63,COVER)
		_box(0,y-.077,z+.294*side,.82,.28,.068,RUBBER)
		_box(0,y+.07,z+.294*side,.86,.02,.072,COVER)
		var orange := Color("e7691b08")
		var a := Vector3(.345*side,y+.055,z-.363)
		var b := Vector3(.46*side,y+.025,z-.188)
		_tube(a,b,.019,orange)
		_tube(a,Vector3(.16*side,y+.03,z-.416),.019,orange)
		_tube(b,Vector3(.46*side,y-.19,z+.07),.019,orange)
	for i in range(-5,6):
		_box(.06*i, y-.192,z, .027,.017,.405, RUBBER)
	_box(0,y+.061,z+.392,.55,.063,.099,BLACK)
	for i in range(-7,8):
		_box(.035*i,y+.094,z+.392,.018,.01,.086,COVER)


func _engine(y: float, z: float) -> void:
	_moving = true
	_box(0,y-.16,z,.51,.41,.54,IRON)
	_box(0,y+.036,z+.044,.55,.108,.385,RUBBER)
	_box(0,y-.061,z-.305,.476,.129,.066,COVER)
	_tube(Vector3(-.251,y-.061,z-.315),Vector3(.251,y-.061,z-.315),.038,IRON)
	for side in [-1,1]:
		_tube(Vector3(.22*side,y-.055,z-.235),Vector3(.356*side,y-.102,z-.15),.044,RUBBER)
		_tube(Vector3(.355*side,y-.102,z-.15),Vector3(.365*side,y-.084,z+.03),.044,RUBBER)
	_box(-.05,y+.093,z+.043,.41,.03,.336,COVER)
	for i in 6:
		_box(-.20+.045*i,y+.111,z+.043,.018,.016,.289,ALLOY)
	for side in [-1,1]:
		for end in [-1,1]: _bolt(.232*side,y+.093,z+.046+.145*end)
	var cap := Vector3(.112,y+.109,z+.132)
	_tube(cap,cap+Vector3.UP*.023,.039,BLACK)
	_box(cap.x,cap.y+.025,cap.z,.049,.009,.012,Color("efa6280a"))
	# Cast manifold runners entering the head from the front.
	for i in 4:
		var a := Vector3(-.18+i*.113,y-.128,z-.275)
		var b := a+Vector3(0,.143,.043)
		_tube(a,b,.041,ALLOY)
		_tube(b,b+Vector3(0,.041,.106),.041,ALLOY)
	_moving = false
	_box(.399,y-.073,z+.114,.18,.273,.28,BLACK)
	_box(.399,y+.062,z+.114,.196,.027,.285,COVER)
	_box(.438,y+.08,z+.018,.064,.035,.063,Color("b2242109"))
	_bolt(.36,y+.082,z+.018)
	_box(-.395,y-.078,z-.074,.186,.229,.315,BLACK)
	for i in 7:
		_box(-.395,y+.041,z-.192+.038*i,.175,.014,.017,COVER)
	var a := Vector3(-.39,y+.025,z-.075)
	var b := a+Vector3(.028,.05,.165)
	_tube(a,b,.052,RUBBER)
	_tube(b,Vector3(-.232,y+.052,z+.104),.052,RUBBER)
	for i in 6:
		var p := a.lerp(b,i*.146)
		_tube(p,p+(b-a)*.05,.057,IRON)
	_tube(Vector3(.4,y-.022,z-.4), Vector3(.22,y+.035,z-.085),.029,RUBBER)


func _floor(axle: float, y: float) -> void:
	# The tray closes the void behind the rocker panels when inverted.
	_box(0,y+.077,0,1.42,.115,2.*axle-.74,RUBBER)
	for side in [-1,1]:
		var z: float = axle*side
		for end in [-1,1]:
			_box(.436*end,y+.032,z,.198,.059,.331,COVER)
			for sign_ in [-1,1]: _bolt(.411*end,y+.001,z+.121*sign_)
		_box(0,y+.044,z-.182*side,.928,.058,.086,IRON)
		_moving = electric and side < 0
		_box(0,y+.107,z,.94,.147,.59,COVER)
		_moving = false
		_box(.5*side,y+.053,0,.103,.093,2.*axle,IRON)
		for i in 9: _bolt(.50*side,y+.002,-1.20+i*.30)
		_tube(Vector3(-.65,y+.132,z),Vector3(.65,y+.132,z),.052,IRON)
		for end in [-1,1]:
			_tube(Vector3(.61*end,y+.128,z), Vector3(.25*end,y+.084,z-.29*side),.055,COVER)
	if electric:
		_box(0,y+.042,0,.87,.056,2.*axle-.49,COVER)
		for i in range(-6,7): _box(0,y+.009,.168*i,.84,.018,.021,IRON)
	else:
		_tube(Vector3(0,y+.052,-axle),Vector3(0,y+.052,axle),.05,IRON)
		_box(0,y+.082,axle,.27,.14,.31,IRON)
		for i in range(-2,3): _box(.04*i,y+.009,axle,.013,.015,.28,ALLOY)
		_tube(Vector3(.228,y+.033,-axle),Vector3(.228,y+.033,axle+.29),.034,PIPE)
		_tube(Vector3(.228,y+.076,-.84),Vector3(.228,y+.076,-.44),.074,ALLOY)
		_box(.229,y+.071,axle+.162,.247,.124,.414,PIPE)


func _bolt(x: float, y: float, z: float) -> void:
	_tube(Vector3(x,y-.009,z),Vector3(x,y+.009,z),.014,CLIP,6)


func _box(x: float, y: float, z: float, w: float, h: float, d: float, c: Color) -> void:
	var half := Vector3(w,h,d)*.5
	for axis in 3:
		var n := Vector3.ZERO
		var u := Vector3.ZERO
		n[axis] = 1.
		u[(axis+1)%3] = 1.
		var v := n.cross(u)*half
		u *= half
		for k in [-1,1]:
			var p: Vector3 = Vector3(x,y,z)+n*half*k
			_quad(p-u*k-v,p-u*k+v,p+u*k+v,p+u*k-v,n*k,c)


func _tube(a: Vector3, b: Vector3, radius: float, c: Color, sides := 10) -> void:
	var n := a.direction_to(b)
	var u := n.cross(Vector3.RIGHT if absf(n.x)<.8 else Vector3.UP).normalized()*radius
	var v := n.cross(u)
	var p := u
	for i in sides:
		var angle := TAU*(i+1)/sides
		var q := cos(angle)*u + sin(angle)*v
		_quad(a+p,b+p,b+q,a+q,(p+q).normalized(),c)
		_tool.set_normal(n)
		for point in [b,b+q,b+p]: _tool.add_vertex(point)
		_tool.set_normal(-n)
		for point in [a,a+p,a+q]: _tool.add_vertex(point)
		p = q


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, normal: Vector3, color: Color) -> void:
	_tool.set_uv(Vector2.RIGHT if _moving else Vector2.ZERO)
	_tool.set_color(color)
	_tool.set_normal(normal)
	for point in [a,b,c,a,c,d]: _tool.add_vertex(point)
