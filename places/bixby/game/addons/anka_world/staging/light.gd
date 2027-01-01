extends Node3D
## Three shadowless portrait lamps, aimed in the horizontal frame of the lens.
## Offsets, energy, colour and throw are staging estimates. Set the mask to
## a layer reserved for the cast if the set must keep its own lighting.
var key := OmniLight3D.new()
var fill := OmniLight3D.new()
var rim := OmniLight3D.new()


func _init(mask := 1) -> void:
	for lamp in [key, fill, rim]:
		add_child(lamp)
		lamp.light_cull_mask = mask
		lamp.omni_range = 6.0
		lamp.light_specular = 0.3
	key.position = Vector3(-1.6, 1.2, 1.8)
	fill.position = Vector3(1.9, 0.3, 1.2)
	rim.position = Vector3(0.8, 1.6, -1.8)
	key.light_color = Color(1, 0.9, 0.78)
	rim.light_color = Color(0.75, 0.86, 1)


func aim(camera: Camera3D, focus: Vector3, strength := 1.0) -> void:
	var right := camera.global_basis.x.slide(Vector3.UP).normalized()
	if right.is_zero_approx(): right = Vector3.RIGHT
	global_transform = Transform3D(Basis(right, Vector3.UP, right.cross(Vector3.UP)), focus)
	visible = strength > 0
	key.light_energy = maxf(strength, 0)
	fill.light_energy = key.light_energy * 0.4
	rim.light_energy = key.light_energy * 1.2
