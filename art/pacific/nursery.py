import bpy, math, sys, os
from mathutils import Vector
n=sys.argv[-1]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=os.path.abspath(n+'/src.gltf')
)
objs=[o for o in bpy.context.scene.objects if o.type=='MESH']
for m in bpy.data.materials:
 if any(k in m.name.lower() for k in ['grass','leaves','twigs']):
  nodes=m.node_tree.nodes
  node=next(x for x in nodes if x.type=='BSDF_PRINCIPLED')
  tex=nodes.new('ShaderNodeTexImage')
  tex.image=bpy.data.images.load(os.path.abspath(n+'/alpha.png'))
  tex.image.colorspace_settings.name='Non-Color'
  m.node_tree.links.new(tex.outputs[0],node.inputs['Alpha'])
  node.inputs['Emission Strength'].default_value=.10
  if node.inputs['Base Color'].links:m.node_tree.links.new(node.inputs['Base Color'].links[0].from_socket,node.inputs['Emission Color'])
o=max(objs,key=lambda o:len(o.data.polygons))
for m in objs:m.hide_render=m!=o
s=bpy.context.scene
s.world=bpy.data.worlds.new('Coast')
s.world.use_nodes=True
bg=s.world.node_tree.nodes.get('Background')
bg.inputs['Color'].default_value=(.64,.78,1,1)
bg.inputs['Strength'].default_value=1.25
s.render.engine='CYCLES';s.cycles.samples=5;s.cycles.use_denoising=False
s.cycles.max_bounces=1;s.cycles.transparent_max_bounces=14
s.render.film_transparent=True
s.render.resolution_x=s.render.resolution_y=896
s.render.resolution_percentage=100
bpy.ops.object.light_add(type='SUN',location=(5,-4,9))
sun=bpy.context.object;sun.data.energy=4.4;sun.data.angle=.14
sun.rotation_euler=Vector((-.39,.58,-.67)).to_track_quat('-Z','Y').to_euler()
bpy.ops.object.camera_add()
camera=bpy.context.object;s.camera=camera
camera.data.type='ORTHO'
pts=[o.matrix_world@Vector(p) for p in o.bound_box]
center=sum(pts,Vector())/8
camera.location=center+Vector((0,-35,.7))
camera.rotation_euler=(center-camera.location).to_track_quat('-Z','Y').to_euler()
camera.data.ortho_scale=max(o.dimensions.x,o.dimensions.z)*1.05
s.render.filepath=os.path.abspath(n+'.png')
print('Asset',n,o.dimensions,camera.data.ortho_scale)
bpy.ops.render.render(write_still=True)
