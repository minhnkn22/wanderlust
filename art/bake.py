# Run Blender 4.3 in background, in the source asset cache, with output directory last.
import bpy, numpy as np, struct, os, sys, zlib, collections
out = sys.argv[-1]
def load(path):
 bpy.ops.wm.read_factory_settings(use_empty=True)
 bpy.ops.import_scene.gltf(filepath=os.path.abspath(path))
 return [o for o in bpy.context.scene.objects if o.type=='MESH']
def bake(asset,parts,car=False):
 chunks=collections.defaultdict(list)
 for o,name,budget in parts:
  if budget and len(o.data.polygons)>budget:
   dec=o.modifiers.new('reduce','DECIMATE');dec.ratio=budget/len(o.data.polygons);dec.use_collapse_triangulate=True
  obj=o.evaluated_get(bpy.context.evaluated_depsgraph_get())
  mesh=obj.to_mesh()
  matrix=np.array(o.matrix_world)
  points=np.array([v.co[:]for v in mesh.vertices])@matrix[:3,:3].T+matrix[:3,3]
  # From Blender z-up to Three y-up. The concept car faces negative Blender Y.
  if car: points=(points[:,[0,2,1]]*[-1,1,1]+[0,0,.235])*1.04
  else: points=points[:,[0,2,1]]*[1,1,-1]
  indices=np.empty(len(mesh.loops),np.int32);mesh.loops.foreach_get('vertex_index',indices)
  normals=np.array([n.vector[:]for n in mesh.corner_normals])@np.linalg.inv(matrix[:3,:3])
  normals=normals[:,[0,2,1]]*([-1,1,1] if car else [1,1,-1])
  normals/=np.maximum(np.linalg.norm(normals,axis=1)[:,None],1e-6)
  uv=np.zeros((len(indices),2)) if car else np.array([u.uv[:]for u in mesh.uv_layers.active.data])
  attrs=np.column_stack((points[indices]*(10000 if car else 600),normals*31000,uv*15000)).round().clip(-32767,32767).astype('<i2')
  mesh.calc_loop_triangles()
  for mi,mat in enumerate(mesh.materials):
   key=name
   if car:
    k=mat.name
    key={'Paint 1 Carmine':'paint','Paint 2 Carmine':'carbon','Glass':'glass','Rim1':'alloy','Rim2':'graphite','Disc':'steel','Tireside':'rubber','Tiretread':'rubber','Hardware':'steel','Mirror':'alloy','Brake':'red','Headlight':'white','Brakelight':'tail','Signallight':'tail','Interior 3 Carmine':'red','Mechanical':'steel','Dashboard':'dial'}.get(k,'black')
    if o.name=='BodyWindshield':key='windshield'
    if o.name.startswith('InteriorSteeringWheel') or o.name=='InteriorSteeringEmblem':key='steering'
    if name: key=name+':'+key
   loops=np.array([t.loops[:] for t in mesh.loop_triangles if t.material_index==mi])
   if loops.size:chunks[key].append(attrs[loops.flatten()])
  obj.to_mesh_clear()
 data=b''
 for key,pieces in chunks.items():
  a,idx=np.unique(np.concatenate(pieces),axis=0,return_inverse=True)
  print(key,len(a),idx.size//3)
  assert len(a)<65536
  data+=struct.pack('<24sII',key.encode(),len(a),idx.size)+a.tobytes()+idx.astype('<u2').tobytes()
 open(os.path.join(out,asset+'.bin'),'wb').write(zlib.compress(data,9))
parts=[]
for o in load('car.glb'):
 if o.name=='License Plate': continue
 parent=o.parent
 while parent and not parent.name.startswith('Wheel'):parent=parent.parent
 if parent:
  if parent.name!='WheelRearL':continue
  parts.append((o,'wheel',2400))
 else:parts.append((o,'',int(max(500,len(o.data.polygons)*(.75 if 'Body' in o.name else .34)))))
bake('berlinetta',parts,True)
for k,b in [('coastal_cliff_01',5800),('coastal_cliff_02',4400),('coast_rocks_02',3700),('grass_bermuda_01',0),('shrub_02',0)]:
 objs=load(k+'/src.gltf')
 if 'grass' in k:objs=[max(objs,key=lambda o:len(o.data.polygons))]
 if 'shrub' in k:objs=objs[:1]
 bake(k,[(o,k,b) for o in objs])
