extends StaticBody3D
## Lab fixture. Overlap follows IIHS Small Overlap Test Protocol VII (2021),
## pp. 1-2. The support, paint and full-width wall are illustrative.
const WALL := 1
const LEFT := 2
const RIGHT := 3
const NAMES := ["Market","Full width","Left corner","Right corner"]

func build(mode:int,width:float,paint:=true) -> void:
	collision_layer=8
	collision_mask=31
	var shape:=CollisionShape3D.new()
	add_child(shape)
	var side:=1. if mode==LEFT else -1.
	var length:=3.55 if mode==WALL else 1.
	var height:=1.524
	var end:=length*.5 if mode==WALL else -width*.25-.15
	var x:=(end-length*.5)*side
	var rim:=PackedVector3Array()
	for y in [0.,height]:
		rim.append(Vector3((end-length)*side,y,0.))
		rim.append(Vector3((end-length)*side,y,-.32 if mode==WALL else -.0381))
		if mode==WALL:
			rim.append(Vector3(end*side,y,0.))
			rim.append(Vector3(end*side,y,-.32))
		else:
			for i in 24:
				var a:=deg_to_rad(5.*i)
				rim.append(Vector3((end+.15*sin(a))*side,y,-.15+.15*cos(a)))
	var hull:=ConvexPolygonShape3D.new()
	hull.points=rim
	hull.margin=.001
	shape.shape=hull
	if not paint: return
	var slab:=MeshInstance3D.new()
	slab.mesh=_surface(hull)
	slab.material_override=_finish("868782")
	add_child(slab)
	# Paint and gasket sit on the face. Both end at the same station
	# as the start of the radiused edge of the collision volume.
	for y in [.14,1.38]:
		_box(Vector3(x,y,.004),Vector3(length,.205,.01),"222b32")
		for i in int(length/.25):
			_box(Vector3(x-length*.5+.125+i*.25,y,.011),Vector3(.113,.19,.01),"ffb023")
	for y in [.37,.56,.75,.94,1.13]:
		_box(Vector3(x,y,.003),Vector3(length,.012,.008),"495155")
	for i in int(length/.5):
		_box(Vector3(x-length*.5+.25+i*.5,.75,.006),Vector3(.011,.92,.008),"495155")

func _surface(hull:ConvexPolygonShape3D) -> ArrayMesh:
	var tool:=SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var vertices:=hull.points
	var row:=vertices.size()/2
	# Vertices start at the outside front corner, then the outside
	# rear corner, then the front of the rolled lip. Walk its perimeter.
	var order:=[0]
	for i in range(2,row): order.append(i)
	order.append(1)
	for i in row:
		var a:int=order[i]
		var b:int=order[(i+1)%row]
		for j in [a,a+row,b,b,b+row,a+row]: tool.add_vertex(vertices[j])
		if i>0 and i<row-1:
			for j in [0,a,b,row,b+row,a+row]: tool.add_vertex(vertices[j])
	tool.generate_normals()
	return tool.commit()

func _finish(color:String) -> StandardMaterial3D:
	var mat:=StandardMaterial3D.new()
	mat.albedo_color=Color(color)
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=.79
	return mat

func _box(at:Vector3,size:Vector3,color:String) -> void:
	var node:=MeshInstance3D.new()
	var mesh:=BoxMesh.new()
	mesh.size=size
	node.mesh=mesh
	node.material_override=_finish(color)
	node.position=at
	add_child(node)
