extends SceneTree
# Street-lamp washes are additive light, absent by day. A cache exported
# before bake.js recorded `additive` once drew them as opaque orange and
# blue discs over the road and over the walker's feet at every hour.
var scenery := preload("res://scenery.gd").new()


func _init():
	quit(1)
	scenery.world = JSON.parse_string(FileAccess.get_file_as_string("res://data/world.json"))
	var legacy := {"kind": "solid", "map": "map12.png", "alpha": 0.0, "opacity": 1.0, "vertex": false,
		"transparent": true, "unlit": true, "emission": "000000", "power": 1.0}
	var sodium := StandardMaterial3D.new()
	sodium.albedo_color = Color("ffb373")
	var plain := StandardMaterial3D.new()
	assert(scenery.is_glow(legacy, sodium), "legacy tinted wash")
	assert(not scenery.is_glow(legacy, plain), "an untinted unlit card is not a wash")
	for change in [{"unlit": false}, {"transparent": false}, {"map": null}, {"opacity": 0.4}, {"alpha": 0.3}, {"kind": "glass"}]:
		var other := legacy.duplicate()
		other.merge(change, true)
		assert(not scenery.is_glow(other, sodium), str(change))
	# A current export states it outright, in either direction.
	var stated := legacy.duplicate()
	stated.additive = false
	assert(not scenery.is_glow(stated, sodium))
	stated = {"kind": "solid", "map": null, "alpha": 0.0, "opacity": 0.4, "vertex": false,
		"transparent": true, "unlit": true, "emission": "000000", "power": 1.0, "additive": true}
	assert(scenery.is_glow(stated, plain))
	# The shipped sections. Skip texture decoding for everything but washes.
	for spec in scenery.world.specs.values():
		if spec.kind != "coastalRock" and not (spec.unlit and spec.transparent): spec.map = null
	var found := 0
	for id in ["r53", "r61"]:
		var section := scenery.model(id)
		scenery.add_child(section) # freed with the scenery
		for node in section.find_children("*", "MeshInstance3D", true, false):
			var finish = node.get_surface_override_material(0)
			if not (finish is StandardMaterial3D and finish.has_meta("glow")): continue
			found += 1
			assert(not node.visible and scenery.glow_nodes.has(node))
			assert(node.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
			assert(finish.blend_mode == BaseMaterial3D.BLEND_MODE_ADD)
			assert(finish.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED)
			assert(finish.transparency == BaseMaterial3D.TRANSPARENCY_ALPHA)
			assert(finish.depth_draw_mode == BaseMaterial3D.DEPTH_DRAW_DISABLED)
			# A flat sheet above the road and above a sole: opaque, it hid both.
			assert(node.get_aabb().size.y < 0.01)
	assert(found > 0 and found == scenery.glow_nodes.size(), "no lamp wash in the test sections")
	var game := {"speed": 0, "rain": 0.0, "hour": 14.0, "feet": Vector3.ZERO, "driving": true, "aperture": 1.0}
	for hour in [14.0, 8.2, 22.0, 18.0, 12.0]:
		game.hour = hour
		scenery.animate(game, 0.0)
		var night := maxf(smoothstep(16.8, 19.2, hour), 1.0 - smoothstep(5.0, 7.4, hour))
		for node in scenery.glow_nodes:
			assert(node.visible == (night > 0.01), "wash visibility at " + str(hour))
		for mat in scenery.glow_materials:
			assert(is_equal_approx(mat.albedo_color.a, 0.083 * snappedf(night, 0.01)))
			assert(mat.albedo_color.a <= 0.0831)
	print(found, " lamp washes are additive, hidden by day and at most 8.3% at night")
	scenery.free()
	quit(0)
