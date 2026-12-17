"""Rebuild the Malibu One CC0 assets from the pinned Poly Haven exports.
Run from the game root. Uses Python 3, NumPy and ImageMagick 6 (convert).
"""
from pathlib import Path
import hashlib, json, struct, subprocess, sys, urllib.request, zlib
import numpy as np

cache = Path(sys.argv[1]) if len(sys.argv)>1 else Path.home()/'.cache/coastline'
out = Path('src/assets')
entries = json.loads(Path('art/malibu-one.json').read_text())

def fetch(path, item):
    path.parent.mkdir(parents=True,exist_ok=True)
    if not path.exists():
        req=urllib.request.Request(item['url'],headers={'User-Agent':'Coastline art packer/1'})
        with urllib.request.urlopen(req, timeout=60) as response:
            data=response.read()
        if hashlib.sha256(data).hexdigest()!=item['sha256']:
            raise ValueError(f'Unexpected asset revision {path}')
        path.write_bytes(data)
    if hashlib.sha256(path.read_bytes()).hexdigest()!=item['sha256']:
        raise ValueError(f'Cache mismatch {path}')

def mesh(slot,folder,key):
    # These exports have a single untransformed glTF primitive, in metres.
    model=json.loads((folder/(key+'.gltf')).read_text())
    assert len(model['nodes'])==1 and set(model['nodes'][0])=={'mesh','name'}
    prim=model['meshes'][0]['primitives'][0]
    data=(folder/model['buffers'][0]['uri']).read_bytes()
    def read(i):
        accessor=model['accessors'][i]
        view=model['bufferViews'][accessor['bufferView']]
        assert 'byteStride' not in view
        n={'VEC2':2,'VEC3':3,'SCALAR':1}[accessor['type']]
        fmt={5126:'<f4',5123:'<u2'}[accessor['componentType']]
        start=view.get('byteOffset',0)+accessor.get('byteOffset',0)
        return np.frombuffer(data,fmt,accessor['count']*n,start).reshape(-1,n)
    indices=read(prim['indices'])
    pos,norm,uv=[read(prim['attributes'][name]) for name in ('POSITION','NORMAL','TEXCOORD_0')]
    vertices=np.column_stack((pos*600,norm*31000,uv*15000)).round()
    assert abs(vertices).max()<=32767 and len(vertices)<=65535
    record=struct.pack('<24sII',slot.encode(),len(vertices),indices.size)
    return record+vertices.astype('<i2').tobytes()+indices.tobytes()

geometry=b''
for slot,item in entries.items():
    key=item['source'].split('/')[-1]
    folder=cache/key
    for name,file in item['inputs'].items():
        fetch(folder/name,file)
    if key+'.gltf' in item['inputs']:
        geometry+=mesh(slot,folder,key)
    for channel,quality in [('diff',84),('nor_gl',80),('arm',75)]:
        source=folder/'textures'/f'{key}_{channel}_1k.jpg'
        target=out/f'{slot}-{channel}.webp'
        # Normal and packed scalar channels are sampled as data by the loader.
        subprocess.run(['convert',str(source),'-resize',str(item['width'])+'x','-strip',
            '-define','webp:method=5','-quality',str(quality),str(target)],check=True)
        print(target,target.stat().st_size)
(out/'coast-props.bin').write_bytes(zlib.compress(geometry,9))
