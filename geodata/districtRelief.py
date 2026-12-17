"""Bake Terrarium onto the same local metre frame as extract.py."""
import json, math, sys, urllib.request
from pathlib import Path
from PIL import Image
import numpy as np

path = Path('src/builder/districts') / (sys.argv[1] + '.json')
spec = json.loads(path.read_text())
geo = spec['geo']
shore = '--shore' in sys.argv
frame = spec['suspension']['headlands'] if shore else spec['relief']
zoom = 12 if shore else 14
tx, ty = np.array(geo['tile']) + np.array(geo['origin'])/4096
scale = 40075016.69 / 16384 / math.cosh(math.pi*(1-2*ty/16384))
a = math.radians(geo['rotation'])
c,s = math.cos(a)/scale,math.sin(a)/scale
u,v,nx,nz,step = frame['grid']
z,x = np.mgrid[:nz,:nx]*step
x,z = x+u,z+v
if shore:
    X0,Z0 = spec['suspension']['start']
    X1,Z1 = spec['suspension']['end']
    angle = math.atan2(X1-X0,Z1-Z0)
    ca,sa = math.cos(angle),math.sin(angle)
    x,z = X0+x*ca+z*sa,Z0-x*sa+z*ca
X = (tx+c*x+s*z)/2**(14-zoom)
Z = (ty-s*x+c*z)/2**(14-zoom)
terrain=np.zeros_like(X)
for i in range(math.floor(X.min()),math.floor(X.max())+1):
    for j in range(math.floor(Z.min()),math.floor(Z.max())+1):
        mask = (np.floor(X)==i)&(np.floor(Z)==j)
        if not mask.any(): continue
        src=Path(f'geodata/{zoom}-{i}-{j}.png')
        if not src.exists():
            urllib.request.urlretrieve(f'https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{zoom}/{i}/{j}.png',src)
        img=np.asarray(Image.open(src),dtype=float)
        r,g,b = img[((Z[mask]-j)*256).astype(int),((X[mask]-i)*256).astype(int),:3].T
        terrain[mask]=np.maximum(0,r*256+g+b/256-32768)
# Suppress single-pixel irregularities and grade kinks, retain the street-scale hills.
for axis in (0,1):
    p=np.pad(terrain,1,mode='edge')
    terrain=(.25*np.roll(p,1,axis)+.5*p+.25*np.roll(p,-1,axis))[1:-1,1:-1]
height=np.round(terrain*(1 if shore else 10)).astype(int)
print(height.shape,terrain.min(),terrain.max())
text=path.read_text()
start=text.index('"samples":',text.index('"headlands":' if shore else '"relief":'))
i=text.index('[',start)
_,n=json.JSONDecoder().raw_decode(text[i:])
space='        ' if shore else '      '
rows=[space+json.dumps(row.tolist(),separators=(',',':')) for row in height]
path.write_text(text[:i]+'[\n'+',\n'.join(rows)+'\n'+space[:-2]+']'+text[i+n:])
