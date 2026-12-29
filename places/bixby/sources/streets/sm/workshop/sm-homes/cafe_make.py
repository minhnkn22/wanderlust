# streets_views.gd with the café in place of the guest room's block: cafe.gd
s=open("/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/tests/streets_views.gd").read()
i=s.index('	var venue: Dictionary ='); j=s.index('	var camera := Camera3D.new()')
s=s[:i]+'''	var cafe: Node3D = load("res://story/places/sm_bubueys.tscn").instantiate()
	cafe.position = Vector3(-163.758, 47.68, -1182.714)
	root.add_child(cafe)
	if cafe.has_method("daylight"): cafe.daylight(rig.sky_light() + rig.sun_light() * 0.3)
'''+s[j:]
s=s.replace('ProjectSettings.globalize_path(get_script().resource_path).get_base_dir().path_join("streets_views.json")','"/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/tests/streets_views.json"')
open("/Users/nmmacmini/Wanderlust-native/work/sm-homes/cafe.gd","w").write(s)
