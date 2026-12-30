extends SceneTree
## Use the actual street footing, landmark meshes, letters and shoreline. Run with --parts landmarks,furniture.

var failed := false


func check(ok: bool, why: String) -> void:
	if ok: return
	failed = true
	print("FAIL ", why)


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var scene: Node3D = load("res://main.tscn").instantiate()
	scene.saves = "user://test-ocean-landmarks"
	root.add_child(scene)
	scene.set_process(false)
	var sights = scene.parts.landmarks
	var blocks: Dictionary = scene.town.footing.blocks
	var words := {}
	for node in sights.get_children():
		if node is MeshInstance3D and node.mesh is TextMesh:
			words[node.mesh.text] = node
	for word in ["VIN", "SCHOOL", "S1", "02"]:
		check(words.has(word), "Missing raised letters " + word)
	var columns := 0
	var geometry := 0
	for row in JSON.parse_string(FileAccess.get_file_as_string("res://data/landmarks.json")).rows:
		if row.make not in ["tower", "court"]: continue
		var mesh: Mesh = sights.made[row.id].mesh
		for i in mesh.get_surface_count(): geometry += mesh.surface_get_array_index_len(i) / 3
		if row.make == "court":
			var wall: Transform3D = sights.wall(row.traces[0])[0]
			var inscription := AABB()
			for name in ["VIN", "SCHOOL"]:
				if not words.has(name): continue
				var word: MeshInstance3D = words[name]
				var bounds: AABB = (wall.affine_inverse() * word.transform) * word.mesh.get_aabb()
				inscription = bounds if not inscription.has_volume() else inscription.merge(bounds)
			check(absf(inscription.size.x - row.letters.span) < 0.002 and absf(inscription.size.y - row.letters.high) < 0.002, "Rooftop letter dimensions")
			var mid: float = sights.wall(row.traces[0])[1] * 0.5
			check(absf(inscription.get_center().x - mid - row.letters.shift) < 0.002 and absf(inscription.position.y - row.head - 0.02) < 0.002, "Rooftop letter placement")
			for station in row.columns.along:
				var id := "landmark %s %.1f" % [row.id, station]
				check(blocks.has(id), "A visitor could walk through " + id)
				if not blocks.has(id): continue
				var block: Dictionary = blocks[id]
				var foot: Vector3 = block.at - Vector3.UP * block.size.y * 0.5
				check(foot.distance_to(wall * Vector3(station, 0, row.columns.out)) < 0.002, "Pillar and block disagree")
				check(absf(block.size.y - row.head + row.thick) < 0.002, "Gap under the court canopy")
				columns += 1
			check(absf(mesh.get_aabb().end.y - row.head) < 0.02, "Wrong canopy height")
		else:
			for trace in row.traces:
				if not trace.has("number"): continue
				var mark: Dictionary = trace.number
				var wall: Transform3D = sights.wall(trace)[0]
				var centre: Vector3 = wall * Vector3(mark.along, mark.level, mark.out)
				check(centre.distance_to(mesh.get_aabb().get_center()) < 0.02, "Gold line moved")
				for word in [mark.top, mark.bottom]:
					if not words.has(word):
						check(false, "Missing tower number " + word)
						continue
					var sign: MeshInstance3D = words[word]
					var bounds: AABB = (wall.affine_inverse() * sign.transform) * sign.mesh.get_aabb()
					check(absf(bounds.size.x - mark.width) < 0.002 and absf(bounds.size.y - mark.high) < 0.002, "Wrong number size")
					var at: Vector3 = wall.affine_inverse() * (sign.transform * sign.get_aabb().get_center())
					check(absf(at.x - mark.along) < 0.02 and at.z > 0, "Number floats off the wall")
					check(at.y > mark.level if word == mark.top else at.y < mark.level, "Number upside down")
	check(columns == 4, "Expected four columns")
	var strand: MeshInstance3D = scene.parts.furniture.get_node_or_null("shore rail")
	check(strand != null, "No lagoon posts")
	var ropes := 0
	if strand:
		var line: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/ground/set.json")).rails[0]
		for spot in line.posts:
			check(strand.get_aabb().grow(0.02).has_point(Vector3(spot[0], spot[1], spot[2])), "Post outside the drawn strand")
		check(line.posts.size() == 24 and strand.mesh.get_surface_count() == 1, "Shore should be one draw")
		ropes = strand.mesh.surface_get_array_index_len(0) / 3
	scene.free()
	if not failed: print("OCEAN LANDMARKS OK ", columns, " columns, ", geometry, " triangles on landmarks, ", ropes, " on the shore")
	quit(1 if failed else 0)
