extends MeshInstance3D
## Hanging chambers, sized from car width, roof height and the front
## seat eye point. Estimated fit. The top edge stays on the headliner.
const State:=preload("res://addons/anka_world/reacting/restraint.gd")
static var _fabric:Mesh
var _length:float
var _drop:float
var _rail:float
var _sign:float

func _init(eyes:Vector3,size:Array) -> void:
	name="WindowCurtain"
	_sign=signf(eyes.x)
	# At the Model Y front row the upper corners of the side glass
	# are 0.30–0.33 m from the eye. Behind the pillar this narrows
	# to 0.25 m. Taper and shorten the roof edge at each end.
	_rail=clampf(size[1]*.5-absf(eyes.x)-.25,.29,.313)
	_length=size[0]*.308
	position=Vector3(_sign*_rail,clampf(size[2]-eyes.y-.12,.135,.245),-.32)
	_drop=position.y+.207
	if not _fabric: _fabric=_sew()
	mesh=_fabric
	visible=false
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end=40.

# Two skins taper into the same hem. Longitudinal seams divide the
# curtain into communicating pockets. Build once for both windows.
static func _sew() -> Mesh:
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	const ROWS:=14
	const COLS:=84
	for face in [-1.,1.]:
		var offset:=0 if face<0. else (ROWS+1)*(COLS+1)
		for j in ROWS+1:
			var v:=float(j)/ROWS
			for i in COLS+1:
				var u:=float(i)/COLS
				var dart:=absf(sin(PI*(u*12.+.054*sin(v*TAU))))
				var pocket:=maxf(0.,sin(PI*v)*sin(PI*u))**.22
				var edge:=j==0 or j==ROWS or i==0 or i==COLS
				var thick:=0. if edge else pocket*(.59+.41*dart**.41)
				var tone:=.55 if edge else .73+dart*.13+.023*sin(76.*u+v*8.)
				surface.set_color(Color(tone,tone*.98,tone*.92))
				var corner:=.18*(1.-smoothstep(0.,.21,u))+.24*smoothstep(.58,1.,u)
				surface.add_vertex(Vector3(thick*face,-v*(.96+.04*dart)-corner*(1.-1.52*v),u))
				if i>0 and j>0:
					var n:=offset+j*(COLS+1)+i
					var a:=n-COLS-2
					for k in [a,a+1,n,n,n-1,a] if face<0. else [a,n,a+1,n,a,n-1]:
						surface.add_index(k)
	surface.generate_normals()
	var cloth:=StandardMaterial3D.new()
	cloth.vertex_color_use_as_albedo=true
	cloth.roughness=.96
	cloth.cull_mode=BaseMaterial3D.CULL_DISABLED
	surface.set_material(cloth)
	return surface.commit()

func inflate(state:State) -> void:
	visible=state.side_deployed
	if not visible: return
	var pressure:=state.side_pressure
	# Center of the front chamber is about 1/4 of the way along.
	var depth:=(.016+(_rail-.185)*pressure)*.51
	var spread:=smoothstep(0.,.014,state.side_age)
	position.x=_sign*(_rail-depth+.010*state.side_load/2650.)
	scale=Vector3(depth,_drop*maxf(.01,spread),_length)
