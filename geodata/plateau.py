"""Convert a PLATEAU LOD1 Draco B3DM into local metre footprints.

Run from project root. For another compatible tile supply URL and output.
Only the roof exterior and measured (or geometric) height are retained.
"""
import json, math, struct, sys, urllib.request
from pathlib import Path
import DracoPy
import numpy as np
from shapely import Polygon, union_all

source = 'https://assets.cms.plateau.reearth.io/assets/cf/ccca91-acfc-4e01-b114-a56f63c2cd6b/13102_chuo-ku_pref_2025_citygml_1_op_bldg_3dtiles_13102_chuo-ku_lod1/data/data3.b3dm'
url = sys.argv[1] if len(sys.argv)>1 else source
out = sys.argv[2] if len(sys.argv)>2 else 'src/builder/chuo.json'
d = urllib.request.urlopen(url, timeout=60).read() if url.startswith('https:') else Path(url).read_bytes()
assert d[:4]==b'b3dm'
a,b,c,e=struct.unpack_from('<4I',d,12)
n=json.loads(d[28:28+a])['BATCH_LENGTH']
table=json.loads(d[28+a+b:28+a+b+c])
glb=d[28+a+b+c+e:]
assert glb[:4]==b'glTF'
size=struct.unpack_from('<I',glb,12)[0]
doc=json.loads(glb[20:20+size])
assert len(doc['meshes'])==len(doc['meshes'][0]['primitives'])==1
draco=doc['meshes'][0]['primitives'][0]['extensions']['KHR_draco_mesh_compression']
view=doc['bufferViews'][draco['bufferView']]
offset=28+size+view.get('byteOffset',0)
mesh=DracoPy.decode(glb[offset:offset+view['byteLength']])
ids=mesh.get_attribute_by_unique_id(draco['attributes']['_BATCHID'])['data'].flatten()
assert ids.max()<n
# Restore ECEF from glTF Y-up and form a tangent basis at the RTC centre.
x,y,z=doc['extensions']['CESIUM_RTC']['center']
lon=math.atan2(y,x)
lat=math.atan2(z,math.hypot(x,y)*(1-6.69437999e-3))
east=[-math.sin(lon),math.cos(lon),0]
up=[math.cos(lat)*math.cos(lon),math.cos(lat)*math.sin(lon),math.sin(lat)]
south=np.cross(east,up)
xyz=(mesh.points[:,[0,2,1]]*[1,-1,1])@np.array([east,up,south]).T
def measured(i):
    h=table.get('bldg:measuredHeight')
    if isinstance(h,list):return h[i]
    if h and h['componentType']=='DOUBLE':return struct.unpack_from('<d',d,28+a+b+c+h['byteOffset']+8*i)[0]

blocks=[]
for i in range(n):
    points=xyz[ids==i]
    if not len(points):continue
    top=points[:,1].max()
    roofs=mesh.faces[(ids[mesh.faces[:,0]]==i)&(xyz[mesh.faces,1].min(axis=1)>top-.08)]
    shape=union_all([Polygon(tri[:,[0,2]]) for tri in xyz[roofs]],grid_size=.02)
    for poly in getattr(shape,'geoms',[shape]):
        if not isinstance(poly,Polygon) or poly.area<2:continue
        height=measured(i) or np.ptp(points[:,1])
        if not 0<height<650:continue
        ring=np.asarray(poly.simplify(.075).exterior.coords)
        blocks.append([round(float(height),2),np.round(ring,2).flatten().tolist()])
assert len(blocks)>.85*n
data=dict(frame='east-up-south',origin=[math.degrees(lon),math.degrees(lat)],blocks=blocks)
Path(out).write_text(json.dumps(data,separators=(',',':'))+'\n')
print(out,data['origin'],len(blocks),'polygons from',n,'features')
