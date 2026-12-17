"""Pack Poly Haven's aged prop including its caps and chains."""
from pathlib import Path
import subprocess, hashlib, sys, json, struct, zlib
import numpy as np
inputs = {
'fire_hydrant.gltf':('https://dl.polyhaven.org/file/ph-assets/Models/gltf/1k/fire_hydrant/fire_hydrant_1k.gltf','aaca81b2904e6e5f1fb10a854c7b9a921232624387d1f8757b5c6bdaedcd9eb0'),
'fire_hydrant.bin':('https://dl.polyhaven.org/file/ph-assets/Models/gltf/8k/fire_hydrant/fire_hydrant.bin','a3c7ed023bc4aff190902764326e7f83ae1a108f6bac2a1b637c38a8e03eb516'),
'textures/fire_hydrant_aged_diff_1k.jpg':('https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/fire_hydrant/fire_hydrant_aged_diff_1k.jpg','3198cabcaf5107e59109bd07dfe8e4c87b3f0533173d10fafdaf86f8024a291e'),
'textures/fire_hydrant_aged_arm_1k.jpg':('https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/fire_hydrant/fire_hydrant_aged_arm_1k.jpg','9c46b014735a4e8df5a80e4c030ddb321c9aeaa715ad4ea3eb60e6f0909c9d0a'),
'textures/fire_hydrant_aged_nor_gl_1k.jpg':('https://dl.polyhaven.org/file/ph-assets/Models/jpg/1k/fire_hydrant/fire_hydrant_aged_nor_gl_1k.jpg','6fadc78fd5d696bf594ff021aaf93a0c6aced761830f9aa6971c51b17c869c35'),
}
out=Path('src/assets')
cache=Path(sys.argv[1]) if len(sys.argv)>1 else Path.home()/'.cache/coastline/fire_hydrant'
for key,(url,sha) in inputs.items():
    f=cache/key
    f.parent.mkdir(parents=True,exist_ok=True)
    if not f.exists():
        subprocess.run(['curl','-fsSL','-A','Coastline asset preparation',url,'-o',f],check=True)
    if hashlib.sha256(f.read_bytes()).hexdigest()!=sha: raise ValueError(key)
    if key.endswith('.jpg'):
        part=f.name.split('_aged_')[1][:-7]
        subprocess.run(['convert',f,'-resize','384x','-quality','83',out/('hydrant-'+part+'.webp')],check=True)
model=json.loads((cache/'fire_hydrant.gltf').read_text())
data=(cache/'fire_hydrant.bin').read_bytes()
def read(i):
    a=model['accessors'][i]
    v=model['bufferViews'][a['bufferView']]
    assert 'byteStride' not in v
    n={'VEC2':2,'VEC3':3,'SCALAR':1}[a['type']]
    fmt={5126:'<f4',5123:'<u2'}[a['componentType']]
    start=v.get('byteOffset',0)+a.get('byteOffset',0)
    return np.frombuffer(data,fmt,a['count']*n,start).reshape(-1,n)
vertices,indices=[],[]
offset=0
for m in model['meshes']:
    for prim in m['primitives']:
        if prim['material']!=1: continue
        p,n,t=[read(prim['attributes'][k]) for k in ('POSITION','NORMAL','TEXCOORD_0')]
        vertices.append(np.column_stack((p*600,n*31000,t*15000)).round())
        indices.append(read(prim['indices']).astype('int32')+offset)
        offset+=len(p)
v=np.concatenate(vertices)
i=np.concatenate(indices)
assert abs(v).max()<=32767 and i.max()<65536 and i.max()<len(v)
record=struct.pack('<24sII',b'hydrant',len(v),i.size)+v.astype('<i2').tobytes()+i.astype('<u2').tobytes()
(out/'hydrant.bin').write_bytes(zlib.compress(record,9))
print(len(v),i.size//3)
