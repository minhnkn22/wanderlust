extends SceneTree
# Run with the generated project and an absolute source file for comparison.
class Site extends Node3D:
	var scenery = preload("res://scenery.gd").new()

func _initialize():
	run.call_deferred()

func run():
	quit(1)
	var args:=OS.get_cmdline_user_args()
	var site:=Site.new()
	root.add_child(site)
	site.add_child(site.scenery)
	site.scenery.setup()
	var sea=load("res://pacific.gd").new()
	site.add_child(sea)
	sea.set_muted(true)
	sea.setup()
	var mat: ShaderMaterial=site.scenery.terrain
	var tex=mat.get_shader_parameter("groundSurvey")
	if args.has("--economy"):
		assert(tex==null)
		print("Economy fallback passed")
	else:
		var rect: Vector4=mat.get_shader_parameter("surveyRect")
		var source:=Image.load_from_file(args[0])
		var image: Image=tex.get_image()
		assert(image.get_size()==source.get_size() and image.has_mipmaps())
		for pos in [Vector2(978,10),Vector2(-1258,105),Vector2(-202,-190)]:
			var world: Vector2=pos+Vector2(sea.ORIGIN.x,sea.ORIGIN.z)
			var uv: Vector2=(world-Vector2(rect.x,rect.y))/Vector2(rect.z,rect.w)
			var sample:=Vector2i((uv*Vector2(image.get_size()-Vector2i.ONE)).round())
			# Independent expression from the source elevation lookup.
			var ref:=Vector2i(((world+Vector2(19000,3980))*.5).round())
			assert(sample==ref)
			assert(image.get_pixelv(sample)==source.get_pixelv(ref))
			print(pos," -> ",sample," source and native agree")
	site.free()
	quit(0)
