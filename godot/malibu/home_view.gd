extends Node3D
# The collision recipe supplies the structural solids and furniture anchors.
var home
var finishes := {}
var panels := []
var lights := []
var door := Node3D.new()
var mirror := SubViewport.new()
var lens := Camera3D.new()
var mirror_clock := 0.
var glow := StandardMaterial3D.new()

func finish(key, color, scan := "", scale_m := 1.):
	var m := StandardMaterial3D.new()
	m.albedo_color = Color.html(color)
	m.roughness = .78
	if scan:
		for suffix in ["diff","nor_gl"]:
			var img := Image.new()
			var bytes := FileAccess.get_file_as_bytes("res://data/"+scan+"_"+suffix+".webp.bin")
			var err := img.load_webp_from_buffer(bytes)
			assert(err==OK)
			img.generate_mipmaps()
			var tex := ImageTexture.create_from_image(img)
			if suffix=="diff": m.albedo_texture=tex
			else:
				m.normal_enabled=true
				m.normal_texture=tex
				m.normal_scale=.55
		m.uv1_triplanar=true
		m.uv1_scale=Vector3.ONE/scale_m
		m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	finishes[key]=m
	return m

func place(mesh: Mesh, at: Vector3, key, parent = self):
	var node := MeshInstance3D.new()
	node.mesh=mesh
	node.material_override=finishes[key]
	parent.add_child(node)
	node.position=at
	if key=="glass": node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return node

func box(key,x,y,z,w,h,d,parent=self):
	var shape:=BoxMesh.new()
	shape.size=Vector3(w,h,d)
	return place(shape,Vector3(x,y,z),key,parent)

func round_piece(key,x,y,z,w,h,d):
	var shape:=SphereMesh.new()
	shape.radial_segments=18
	shape.rings=10
	var node=place(shape,Vector3(x,y,z),key)
	node.scale=Vector3(w,h,d)
	return node

func drum(key,x,y,z,r,h,top:=1.):
	var shape:=CylinderMesh.new()
	shape.top_radius=r*top
	shape.bottom_radius=r
	shape.height=h
	shape.radial_segments=24
	return place(shape,Vector3(x,y,z),key)

func pad(key,x,y,z,w,h,d):
	# Rounded seams with closely spaced vertices at the edge of each panel.
	var shape:=BoxMesh.new()
	shape.size=Vector3(w,h,d)
	shape.subdivide_width=15
	shape.subdivide_depth=15
	shape.subdivide_height=5
	var arrays:=shape.get_mesh_arrays()
	var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	var radius:=minf(.105,minf(minf(w,d),h)*.44)
	var edge:=shape.size*.5-Vector3.ONE*radius
	for i in points.size():
		var c:=points[i].clamp(-edge,edge)
		var n:=(points[i]-c).normalized()
		points[i]=c+n*radius
		normals[i]=n
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TANGENT]=null
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return place(mesh,Vector3(x,y,z),key)

func pot(x,z,h):
	drum("clay",x,h*.16,z,h*.135,h*.32,1.22)
	drum("soil",x,h*.32,z,h*.155,.014)
	for i in 15:
		var t:=i*2.4
		var spread: float=h*(.07+.12*(i%4)/3.)
		var leaf=round_piece("leaf" if i%3 else "sage",x+cos(t)*spread,h*(.47+.12*sin(t)),z+sin(t)*spread,.12*h,.61*h,.037*h)
		leaf.rotation=Vector3(.38+.18*(i%4),PI*.5-t,.09)

func pendant(x,z,y):
	drum("iron",x,(3.05+y)*.5,z,.009,3.05-y)
	drum("brass",x,y,z,.24,.22,.23)
	drum("glow",x,y-.113,z,.20,.012)
	var light:=OmniLight3D.new()
	light.position=Vector3(x,y-.25,z)
	light.omni_range=5.9
	light.light_color=Color("ffca91")
	add_child(light)
	lights.append(light)

func print_on_wall(file: String, at: Vector3, angle_y: float, width: float):
	var name_key:="art_"+file
	var photo=finish(name_key,"ffffff")
	var image:=Image.new()
	var err:=image.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://data/"+name_key+".webp.bin"))
	assert(err==OK)
	image.generate_mipmaps()
	photo.albedo_texture=ImageTexture.create_from_image(image)
	var mount:=Node3D.new()
	add_child(mount)
	mount.position=at
	mount.rotation.y=angle_y
	var height:=width*9./16.
	box("oak",0,0,0,width+.23,height+.23,.045,mount)
	box("ivory",0,0,.026,width+.178,height+.178,.012,mount)
	var plane:=QuadMesh.new()
	plane.size=Vector2(width,height)
	place(plane,Vector3(0,0,.035),name_key,mount)

func setup(layout):
	home=layout
	transform=home.frame
	finish("wood","f0ddcc","japanese_cedar_planks",2.5)
	finish("oak","ffe2be","oak_wood_planks",3.1)
	finish("linen","fff1db","cotton_jersey",.55)
	finish("plaster","ede6d7")
	finish("iron","263135")
	finish("ivory","fbf2dd").roughness=.33
	finish("brass","b3844f").metallic=.68
	finish("stone","b5aca0")
	finish("soil","3f2e23")
	finish("clay","b55d44")
	finish("leaf","304d2a")
	finish("sage","738858")
	finish("ocean","245457")
	finish("sky","95b6bb")
	finish("rug","b7936e")
	var glass=finish("glass","95babc20")
	glass.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness=.09
	glow=finish("glow","ffebbf")
	glow.emission_enabled=true
	glow.emission=Color("ffd8a1")
	for key in home.blocks:
		var b=home.blocks[key]
		if key=="sofa" or key=="chair":
			pad(b.finish,b.at.x,b.at.y,b.at.z,b.size.x,b.size.y,b.size.z)
		else:
			box(b.finish,b.at.x,b.at.y,b.at.z,b.size.x,b.size.y,b.size.z)
	box("oak",0,-.14,0,10.13,.28,8.2)
	box("wood",0,-.145,-5.16,10.13,.28,2.19)
	box("plaster",0,home.ROOF_Y,0,home.ROOF.x,home.ROOF.y,home.ROOF.z)
	box("iron",0,3.33,0,10.88,.06,9.55)
	box("wood",0,2.77,4,2,.57,.16)
	box("wood",0,2.99,-4,10,.19,.22)
	for i in range(-4,5):
		box("oak",i*1.16,3.0,-.02,.118,.15,8.92)
	for x in [-4.94,-3.08,-1.25,1.25,3.08,4.94]:
		box("iron",x,1.47,-4,.056,2.96,.09)
	for i in 7:
		box("iron",i*1.64-4.92,.53,-6.22,.044,1.07,.05)
	box("oak",0,1.067,-6.22,10.06,.058,.1)
	for side in [-1,1]:
		box("oak",side*4.97,1.067,-5.12,.10,.058,2.2)
		box("wood",side*.935,1.25,3.99,.095,2.5,.24)
		box("oak",side*3.1,.055,-4,3.75,.105,.15)
		# Linen folds travel along a recessed track. Leave the terrace opening clear.
		var panel:=Node3D.new()
		add_child(panel)
		panel.position=Vector3(side*4.87,1.48,-3.82)
		panels.append(panel)
		for k in 32:
			box("linen",-side*(k+.5)*.111,0,.044*sin(k*PI/2),.145,2.83,.026,panel).rotation.y=side*.57*cos(k*PI/2)
	add_child(door)
	door.position=Vector3(0,0,4.13)
	box("wood",0,1.24,0,1.9,2.48,.09,door)
	for side in [-1,1]:
		box("brass",.67,1.2,.092*side,.055,.53,.1,door)
		for i in 8:
			box("oak",i*.205-.74,1.24,.048*side,.027,2.39,.022,door)
	# Bedroom
	box("wood",3.04,.61,.91,2.62,1.18,.18)
	pad("linen",3.06,.48,-.21,2.03,.34,2.25)
	pad("linen",3.06,.67,-.53,2.1,.19,1.76)
	pad("ocean",3.06,.77,-1.,2.12,.096,.58)
	for x in [2.56,3.55]:
		pad("linen",x,.82,.42,.88,.25,.51).rotation.x=-.28
	for x in [1.68,4.47]:
		drum("oak",x,.245,.46,.26,.49)
		drum("brass",x,.67,.46,.035,.37)
		drum("glow",x,.91,.46,.19,.24,.75)
	for i in 15:
		box("oak",1.064,1.47,-2.18+i*.214,.046,2.94,.041)
	# Lounge
	pad("linen",-2.76,.64,.083,2.84,.65,.235)
	for x in [-3.9,-1.62]:
		pad("linen",x,.49,-.32,.25,.4,.91)
	for i in 3:
		pad("linen",-3.52+i*.76,.395,-.36,.75,.19,.72)
	for side in [-1,1]:
		pad("clay" if side<0 else "ocean",-2.76+side*.78,.73,-.20,.54,.48,.18).rotation=Vector3(-.28,side*-.24,.11)
	box("rug",-2.77,.009,-1.57,3.72,.015,2.82)
	for k in 22:
		box("ivory",-2.77,.018,-2.88+.12*k,3.69,.003,.012)
	box("ocean",-3.01,.45,-1.83,.43,.07,.29).rotation.y=.18
	box("linen",-3.02,.493,-1.84,.38,.04,.26).rotation.y=.29
	drum("clay",-2.39,.57,-1.87,.093,.32,.55)
	pot(-4.4,-3.09,1.72)
	pot(4.45,-3.2,1.33)
	pot(4.41,-5.51,1.77)
	pad("ocean",-3.52,.63,-4.8,.92,.77,.22)
	pad("linen",-3.52,.399,-5.17,.83,.18,.71)
	# Kitchen and breakfast things
	box("ivory",-2.98,.916,3.53,3.79,.078,.82)
	for i in 6:
		box("wood",-4.51+i*.61,.46,3.16,.58,.79,.044)
		box("brass",-4.51+i*.61,.76,3.12,.22,.02,.03)
	for y in [1.53,1.99]:
		box("oak",-3.12,y,3.74,3.4,.06,.37)
		for j in 7:
			drum(["clay","ivory","ocean"][j%3],-4.56+j*.19,y+.105,3.7,.07,.15,.91)
	box("iron",-2.38,1.18,3.52,.47,.44,.36)
	box("brass",-2.38,1.25,3.31,.47,.17,.1)
	drum("ivory",-2.38,1.027,3.21,.062,.14)
	pad("stone",-4.05,1.09,3.48,.49,.28,.31)
	for x in [-4.16,-3.97]: box("soil",x,1.236,3.48,.12,.014,.19)
	box("iron",-1.18,1.32,3.9,.14,.21,.04)
	box("glow",-1.18,1.32,3.87,.07,.08,.02)
	# Washroom
	box("stone",3,.011,2.54,3.8,.02,2.82)
	box("ivory",2.62,.91,3.55,1.49,.06,.78)
	drum("ivory",2.3,.99,3.53,.24,.14,1.18)
	box("brass",2.3,1.11,3.81,.04,.34,.04)
	box("brass",2.3,1.26,3.73,.04,.04,.2)
	box("brass",2.56,1.76,3.88,1.33,1.03,.045)
	mirror.size=Vector2i(512,400)
	mirror.world_3d=get_world_3d()
	mirror.render_target_update_mode=SubViewport.UPDATE_DISABLED
	add_child(mirror)
	mirror.add_child(lens)
	lens.cull_mask=1|2|8|(1<<9)
	var reflective=finish("reflection","ffffff")
	reflective.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	reflective.albedo_texture=mirror.get_texture()
	reflective.uv1_scale=Vector3(-1,1,1)
	reflective.uv1_offset=Vector3(1,0,0)
	var pane:=QuadMesh.new()
	pane.size=Vector2(1.28,1.)
	var surface=place(pane,Vector3(2.56,1.76,3.853),"reflection")
	surface.rotation.y=PI
	surface.layers=16
	surface.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	box("glass",4.18,1.12,2.51,1.26,2.19,.035)
	drum("brass",4.65,2.29,3.2,.18,.05)
	pad("ivory",4.47,.46,1.84,.64,.1,.48)
	pendant(-2.76,-1.72,2.31)
	pendant(-2.97,2.69,2.39)
	pendant(3.04,-.75,2.39)
	pendant(3.16,2.34,2.44)
	print_on_wall("pier",Vector3(-4.87,1.68,-.42),PI/2,2.34)
	print_on_wall("gold",Vector3(3.07,1.98,.94),PI,1.89)
	print_on_wall("blue",Vector3(-3.62,1.57,4.101),0,1.68)
	# Deep cedar reveals at the street entrance and inset address panel.
	for i in 22:
		box("wood",1.12+i*.18,1.51,4.135,.135,3.02,.12)
	box("iron",0,2.62,4.58,2.65,.105,1.17)
	box("glow",0,2.558,4.55,1.74,.016,.043)
	for i in 5:
		box("stone",0,-.06-i*.014,4.54+i*.81,2.06,.14,.756)
	pot(1.68,4.68,1.56)
	pot(-2.07,4.54,1.23)
	pot(-4.56,2.44,.78)
	box("ivory",4.74,.59,1.84,.22,.85,.51)
	box("iron",4.85,1.75,3.20,.038,1.26,.038)
	box("iron",4.75,2.36,3.20,.24,.038,.04)
	drum("brass",4.78,1.26,3.2,.065,.086).rotation.z=PI/2
	for i in 3: drum(["clay","ocean","ivory"][i],3.01+.095*i,1.06,3.67,.039,.22)
	for x in [-4.91,4.91]:
		box("oak",x,.08,-.01,.04,.16,7.95)
	set_process(false)

func sync(g,dt,instant):
	var q: Vector3=g.camera.global_position*home.frame
	visible=q.length_squared()<180.*180.
	if not visible: return
	var near: Vector3=g.feet*home.frame
	var near_mirror: bool=g.camera.global_basis.z.dot(home.frame.basis.z)<.36 and q.x>1.05 and q.x<4.95 and q.z>1.05 and q.z<3.68
	mirror_clock+=dt
	if near_mirror and (instant or mirror_clock>.045):
		# Reflection uses an off-centre frustum clipped to the mirror plane.
		var distance:=3.853-q.z
		lens.global_transform=home.frame*Transform3D(Basis.IDENTITY,Vector3(q.x,q.y,3.853+distance))
		lens.set_frustum(1.,Vector2(2.56-q.x,1.76-q.y),distance+.004,40.)
		mirror.render_target_update_mode=SubViewport.UPDATE_ONCE
		mirror_clock=0.
	var open: bool=not g.driving and absf(near.x)<1.6 and absf(near.z-4)<1.65
	var target:float=-1.94 if open else 0.
	door.position.x=target if instant else move_toward(door.position.x,target,dt*6.)
	for panel in panels:
		var width:=1. if home.shades else .17
		panel.scale.x=width if instant else move_toward(panel.scale.x,width,dt*1.25)
	var day:=smoothstep(5.7,7.4,g.hour)*(1.-smoothstep(17.,18.7,g.hour))
	glow.emission_energy_multiplier=2. if home.lit else .0
	for lamp in lights:
		lamp.light_energy=(1.62 if home.lit else .0)+.54*day
