# Build the embedded player rig for the game, discarding unused source animation.
import sys,struct,json,zlib,io,numpy as np
from PIL import Image
import urllib.request,hashlib
if len(sys.argv)>1:
 d=open(sys.argv[1],'rb').read()
else:
 with urllib.request.urlopen('https://threejs.org/examples/models/gltf/Michelle.glb',timeout=60) as source:
  d=source.read()
if hashlib.sha256(d).hexdigest()!='7a87e15a99ccbc5e5877be66e1e4ecae0a581adcafa0cce1a5569f49909e968e':
 raise ValueError('Michelle example changed. Verify the mesh layout before rebuilding.')
n=struct.unpack_from('<I',d,12)[0]
j=json.loads(d[20:20+n]);b=d[28+n:]
def block(i):
 v=j['bufferViews'][i];o=v['byteOffset']
 return b[o:o+v['byteLength']]
def floats(i):return np.frombuffer(block(i),'<f4')
rest=np.linalg.inv(floats(10).reshape(-1,4,4).transpose(0,2,1))[:,:3,3]
ids=j['skins'][0]['joints']
bones=[]
for i,nid in enumerate(ids):
 node=j['nodes'][nid]
 parent=next((a for a,id in enumerate(ids) if nid in j['nodes'][id].get('children',[])),-1)
 bones.append([node['name'].split(':')[-1],parent,*[round(float(v),5) for v in rest[i]]])
desc=json.dumps(bones).encode();desc+=b' '*(-len(desc)%4)
def shorts(i,s):return (floats(i)*s).round().astype('<i2').tobytes()
im=Image.open(io.BytesIO(block(8))).convert('RGB')
f=io.BytesIO();im.save(f,'WEBP',quality=91)
data=struct.pack('<III',len(desc),len(floats(0))//3,len(block(5))//2)+desc+shorts(0,14000)+shorts(2,32767)+shorts(1,15000)+block(3)+(floats(4)*255).round().astype('u1').tobytes()+block(5)+f.getvalue()
open('src/assets/driver.bin','wb').write(zlib.compress(data,9))
