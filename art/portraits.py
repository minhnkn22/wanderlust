"""Compile just the face/neck of CC0 hm08 and re-atlas four face materials.
Inputs: base.obj and skins01.zip, skins02.zip in directory passed as argv[1].
See DATA.md for authors and sources. No body texture is packaged.
"""
from pathlib import Path
import sys, numpy as np,struct,zlib,zipfile,io
from PIL import Image
src=Path(sys.argv[1])
out=Path('src/assets')
data=(src/'base.obj').read_text()
v=np.array([l.split()[1:] for l in data.splitlines() if l.startswith('v ')],float)
uv=np.array([l.split()[1:] for l in data.splitlines() if l.startswith('vt ')],float)[:,:2]
points={};indices=[]
for l in data.split('g body\n')[1].split('g helper-tights')[0].splitlines():
 if not l.startswith('f '):continue
 f=[tuple(int(x)-1 for x in a.split('/')) for a in l.split()[1:]]
 if min(v[x][1] for x,_ in f)<5.77:continue
 ids=[points.setdefault(k,len(points)) for k in f]
 for j in range(1,len(ids)-1):indices.extend([ids[0],ids[j],ids[j+1]])
pos=np.array([v[i] for i,j in points])
tex=np.array([uv[j] for i,j in points])
print(pos.min(0),pos.max(0),tex.min(0),tex.max(0),len(pos))
from PIL import ImageDraw,ImageFilter
# Preserve UV islands such as lips and ears without including unrelated maps.
size=1536
mask=Image.new('L',(size,size)); c=ImageDraw.Draw(mask)
xy=(tex*[1,-1]+[0,1])*size
for t in np.array(indices).reshape(-1,3):
 c.polygon([tuple(xy[i]) for i in t],255)
mask=mask.filter(ImageFilter.MaxFilter(9))
for n,(pack,identity) in enumerate([(1,'harvey_midtoned_female_diffuse.png'),(2,'skin_male_african_middleage.png'),(1,'young_lightskinned_female_diffuse_freckles.png'),(2,'Aksel_Skin_diffuse.png')]):
 z=zipfile.ZipFile(src/f'skins0{pack}.zip')
 entry=next(i for i in z.namelist() if i.endswith('/'+identity))
 img=Image.open(io.BytesIO(z.read(entry))).convert('RGB').resize((size,size),Image.Resampling.LANCZOS)
 face=Image.new('RGB',img.size,(84,58,49))
 face.paste(img,(0,0),mask)
 face.save(out/f'face{n}.webp',quality=94)
# Millimetre units with 10x submillimetre precision and fixed-point UV.
pos=(pos-[0,6.24,.50])*.103
data=struct.pack('<II',len(pos),len(indices))+np.round(np.c_[pos*100000,tex*30000]).astype('<i2').tobytes()+np.array(indices,'<u2').tobytes()
(out/'portrait.bin').write_bytes(zlib.compress(data,9))
hair=zipfile.ZipFile(src/'hair.zip')
for n,(name,imgname) in enumerate([('toigo_inverted_bob','GoldenBlondHair.png'),('cortu_short_messy_hair','short_messy_diff.png')]):
 files=[f for f in hair.namelist() if f.startswith('hair/'+name+'/')]
 def read(suffix):return hair.read(next(f for f in files if f.endswith(suffix)))
 asset=read('.obj').decode()
 binding=read('.mhclo').decode()
 assert 'CC0' in binding[:200]
 scale=[]
 for i,axis in enumerate('xyz'):
  a,b,L=next(l.split()[1:4] for l in binding.splitlines() if l.startswith(axis+'_scale'))
  scale.append(abs(v[int(a),i]-v[int(b),i])/float(L))
 bound=[]
 for row in binding.split('verts 0')[1].splitlines():
  a=row.split()
  if len(a)==9:bound.append(np.array(a[3:6],float) @ v[np.array(a[:3],int)] + np.array(a[6:],float)*scale)
  elif len(a)==1 and a[0].isnumeric():bound.append(v[int(a[0])])
  elif bound:break
 uv=np.array([l.split()[1:3]for l in asset.splitlines() if l.startswith('vt ')],float)
 points={};indices=[]
 for l in asset.splitlines():
  if not l.startswith('f '):continue
  ids=[points.setdefault(tuple(int(x)-1 for x in j.split('/')[:2]),len(points)) for j in l.split()[1:]]
  for j in range(1,len(ids)-1):indices.extend([ids[0],ids[j],ids[j+1]])
 pos=(np.array([bound[i] for i,j in points])-[0,6.24,.5])*.103
 print(name,pos.min(0),pos.max(0))
 tex=np.array([uv[j] for i,j in points])
 data=struct.pack('<II',len(pos),len(indices))+np.round(np.c_[pos*100000,tex*30000]).astype('<i2').tobytes()+np.array(indices,'<u2').tobytes()
 (out/f'cut{n}.bin').write_bytes(zlib.compress(data,9))
 img=Image.open(io.BytesIO(read(imgname))).convert('RGBA').resize((1024,1024))
 from PIL import ImageOps
 grey=ImageOps.autocontrast(img.convert('L'),cutoff=(.5,4)).point(lambda x:64+.745*x)
 Image.merge('RGBA',[grey,grey,grey,img.getchannel('A')]).save(out/f'cut{n}.webp',quality=91)
