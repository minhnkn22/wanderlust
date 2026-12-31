extends MeshInstance3D
## Fitted to the common Rocketbox ring (steering wheel centre, tilt and
## radius from the m08 seat recipe). Passenger dash and bag sizes estimated.
const HUB:=Vector3(0.,-.31,-.46)
const DASH:=Vector3(0.,-.31,-.615)
const State:=preload("res://addons/anka_world/reacting/restraint.gd")
var _hub:Vector3
var _axis:Vector3
var _radii:Vector3
static var _cloth:Mesh
static var _contact:Shader
var _sewn:ShaderMaterial

# Express the cloth in driver coordinates and fold each side inward
# around the actual elbow-to-grip line. Smooth the cap to avoid a hard
# flat patch. The driver and car never receive an extra impulse.
const FOLD:="""
shader_type spatial;
render_mode cull_disabled;
uniform mat4 to_seat;
uniform vec3 left_elbow;
uniform vec3 right_elbow;
uniform vec3 grip;
varying float pressure;
void vertex() {
	vec3 p=(to_seat*vec4(VERTEX,1.)).xyz;
	vec3 elbow=p.x<0.?left_elbow:right_elbow;
	elbow.x=abs(elbow.x);
	vec2 line=elbow.yz-grip.yz;
	float s=clamp(dot(p.yz-grip.yz,line)/max(.001,dot(line,line)),0.,1.);
	vec3 arm=mix(grip,elbow,s);
	float gap=distance(arm.yz,p.yz);
	// Include cuff and sleeve clearance around the articulated forearm.
	float cap=max(.050,arm.x-mix(.087,.104,s))+.22*smoothstep(.041,.159,gap);
	float a=abs(p.x);
	float crease=max(.038-abs(cap-a),0.);
	float width=min(a,cap)-crease*crease/.152;
	pressure=clamp((a-width)*8.,0.,1.);
	VERTEX.x*=max(width,0.)/max(a,.00001);
}
void fragment() {
	ALBEDO=COLOR.rgb*(1.-.29*pressure);
	ROUGHNESS=.93;
}
"""

func _init(right:bool) -> void:
	name="DashBag" if right else "WheelBag"
	_hub=DASH if right else HUB
	_axis=Vector3.BACK.rotated(Vector3.RIGHT,deg_to_rad(-19. if right else -24.))
	_radii=Vector3(.301,.28,.25) if right else Vector3(.224,.245,.183)
	if not _cloth: _cloth=_build()
	mesh=_cloth
	if not right:
		if not _contact:
			_contact=Shader.new()
			_contact.code=FOLD
		_sewn=ShaderMaterial.new()
		_sewn.shader=_contact
		material_override=_sewn
	cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visibility_range_end=35.
	visible=false

# Two gathered fabric halves and a raised equatorial seam. Keep the
# geometry shared. Inflation starts at the hub and the vented shell drapes.
static func _build() -> Mesh:
	var panel:=SurfaceTool.new()
	panel.begin(Mesh.PRIMITIVE_TRIANGLES)
	const A:=48
	const B:=24
	for j in B+1:
		var pitch:=PI*(float(j)/B-.5)
		var ring:=cos(pitch)
		for i in A:
			var turn:=TAU*i/A
			var pleat:=(sin(9.*turn+pitch*1.4)+sin(13.*turn))*.015*ring
			var r:=ring*(1.+pleat+(.036 if j==B/2 else 0.))
			var tone:=.66 if j==B/2 else .86+.04*sin(3.*turn+pitch)+3.*pleat
			# Folds beside the steering grips leave room for the forearms.
			var pinch:=1.-.20*(1.-smoothstep(.1,.58,absf(r*sin(turn))))
			panel.set_color(Color(tone,tone*.984,tone*.913))
			panel.add_vertex(Vector3(pinch*r*cos(turn),r*sin(turn),sin(pitch)*(1.+pleat)))
			if j>0:
				var at:=(j-1)*A+i
				var next:=(j-1)*A+(i+1)%A
				for v in [at,at+A,next,next,at+A,next+A]: panel.add_index(v)
	panel.generate_normals()
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.roughness=.93
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	panel.set_material(mat)
	return panel.commit()

func inflate(state:State) -> void:
	if not state.deployed: return
	visible=true
	var spread:=smoothstep(0.,.027,state.age)
	var fall:=smoothstep(.068,.37,state.age)
	var depth:=_radii.z*(.08+.92*state.pressure)-.022*state.bag_load/2950.
	var axis:=_axis.rotated(Vector3.RIGHT,fall*1.31)
	var extents:=Vector3(_radii.x*maxf(.08,spread)*(1.-.28*fall),
			_radii.y*maxf(.06,spread)*(1.-.21*fall),depth)
	transform=Transform3D(Basis(Quaternion(Vector3.BACK,axis)).scaled_local(extents),
		_hub+_axis*depth+Vector3.DOWN*.154*fall)


func fit(left:Vector3,right:Vector3,wrist:Vector3) -> void:
	if not visible or not _sewn: return
	_sewn.set_shader_parameter("to_seat",transform)
	_sewn.set_shader_parameter("left_elbow",left)
	_sewn.set_shader_parameter("right_elbow",right)
	_sewn.set_shader_parameter("grip",wrist)
