extends Node3D
# Use the source Juniper socket, current parking pose and closest pedestal.
var last_pose := Transform3D.IDENTITY
var rubber := StandardMaterial3D.new()
var ring := StandardMaterial3D.new()

func _ready():
	rubber.albedo_color = Color("171820")
	rubber.roughness = 0.57
	ring.emission_enabled = true
	ring.emission = Color("74f5b6")

func segment(a: Vector3,b: Vector3,radius: float,mat):
	var length = a.distance_to(b)
	if length < .001: return
	var cylinder = CylinderMesh.new()
	cylinder.radial_segments = 10
	cylinder.rings = 1
	cylinder.height = length + .003
	cylinder.top_radius = radius
	cylinder.bottom_radius = radius
	var node = MeshInstance3D.new()
	node.mesh = cylinder
	node.material_override = mat
	node.position = (a+b)*.5
	node.quaternion = Quaternion(Vector3.UP, (b-a).normalized())
	add_child(node)

func update_lead(g):
	visible = g.charging
	if not visible or last_pose == g.car.transform: return
	last_pose = g.car.transform
	for child in get_children(): child.queue_free()
	var port = g.road.vector(g.route.vehicle.socket)
	var tip = last_pose*port
	var charger_z = g.route.shop.chargerZ
	var a = g.road.shop*Vector3(10.63,1.57,charger_z)
	var b = g.road.shop*Vector3(10.63,1.57,-charger_z)
	var start = (a if a.distance_squared_to(tip)<b.distance_squared_to(tip) else b)*last_pose
	var points = [start]
	var side = signf(port.x)
	var rear = g.route.vehicle.rear
	if start.x * side < 1.14:
		points.append(Vector3(start.x,.157,rear))
		points.append(Vector3(1.42*side,.116,rear))
	points.append(Vector3(1.44*side,.32,port.z-.14))
	var direction = Vector3(.51*side,-.18,0).normalized()
	points.append(port + .17*direction)
	transform = last_pose
	var curve = Curve3D.new()
	for i in points.size():
		var tangent = (points[mini(i+1,points.size()-1)]-points[maxi(0,i-1)])*.095
		curve.add_point(points[i],-tangent,tangent)
	var path = curve.tessellate(4,6.)
	for i in range(1,path.size()): segment(path[i-1],path[i],.019,rubber)
	segment(points.back(),port,.042,rubber)
	segment(port+.027*direction,port+.043*direction,.045,ring)
