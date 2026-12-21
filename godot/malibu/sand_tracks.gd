extends RefCounted
# Local visual history, independent of trips and of the streamed terrain meshes.
const LIMIT := 24
var marks := PackedVector4Array()
var count := 0
var next := 0
var previous := -1
var last := Vector3.ZERO
var age := 0.0
var latest := -100.0

func _init():
	marks.resize(LIMIT)

func update(game, material: ShaderMaterial, dt: float):
	if game.paused: return
	age += dt * (1.0 + 2.0*game.rain)
	# Avoid spanning separate beaches with a single bounding box.
	if count and (age-latest>=36.0 or game.driving or last.distance_to(game.feet)>12.):
		count=0
		next=0
		material.set_shader_parameter("step_count",0)
	if count: material.set_shader_parameter("step_time",age)
	if game.driving or game.seated or game.boarding or game.lift>0:
		previous=-1
		return
	var phase := int(game.gait*2.)
	var changed := previous>=0 and previous!=phase and last.distance_to(game.feet)<1.
	previous=phase
	last=game.feet
	if not changed or not game.walking: return
	var side := 1. if phase==0 else -1.
	var position: Vector3 = game.feet + Vector3(.093*side,0,-.19).rotated(Vector3.UP,game.facing)
	var road = game.road
	var s: float = road.project(position,game.foot_s)
	var lateral: float = (position*road.frame(s)).x
	var height: float = road.beach_y(s,lateral)
	if road.home.floor_at(position) or road.on_deck(position) or not is_finite(height) or absf(height-position.y)>.19: return
	# Sign of the birth stamp encodes the shoe. Keep the direction in radians.
	marks[next]=Vector4(position.x,position.z,game.facing+.065*side,side*(age+1.))
	latest=age
	next=(next+1)%LIMIT
	count=mini(count+1,LIMIT)
	material.set_shader_parameter("step_time",age)
	var bounds := Rect2(Vector2(position.x,position.z),Vector2.ZERO)
	for i in count:
		bounds=bounds.expand(Vector2(marks[i].x,marks[i].y))
	bounds=bounds.grow(.18)
	material.set_shader_parameter("step_bounds",Vector4(bounds.position.x,bounds.position.y,bounds.end.x,bounds.end.y))
	material.set_shader_parameter("steps",marks)
	material.set_shader_parameter("step_count",count)
