extends RefCounted
## Shapes of many triangles, made ready on another thread.
##
##   var sorter := Sorter.shared()
##   var task := sorter.sort(shapes)             # main thread. To be waited for with Threads.finish(task), as every task
##
## Jolt sorts the triangles of a shape into a tree when somebody first needs it, which would be the main thread when a body comes into the world: 7 ms for a block of a town, up to 17. A question to a
## world with nothing in it needs the tree on the thread that asks. Only the question may be asked there. Whatever else one wants of the physics server from another thread, `set_faces` too, it writes down
## and leaves for the main thread, so the shapes have their triangles before.

var _empty := PhysicsServer3D.space_create()
var _nobody := PhysicsServer3D.space_get_direct_state(_empty)
static var _one: WeakRef


## The same for all who hold it.
static func shared() -> RefCounted:
	var out: RefCounted = _one.get_ref() if _one else null
	if out == null:
		out = new()
		_one = weakref(out)
	return out


func sort(shapes: Array[Shape3D]) -> int:
	# Not of low priority: see threads.gd.
	return WorkerThreadPool.add_task(_ask.bind(shapes, _nobody), true)


static func _ask(shapes: Array[Shape3D], world: PhysicsDirectSpaceState3D) -> void:
	for shape: Shape3D in shapes:
		var question := PhysicsShapeQueryParameters3D.new()
		question.shape = shape
		question.collision_mask = 0
		world.intersect_shape(question, 1)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE: PhysicsServer3D.free_rid(_empty)
