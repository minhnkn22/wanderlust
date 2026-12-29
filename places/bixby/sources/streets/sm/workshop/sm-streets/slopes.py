import os,json,numpy as np
from scipy.ndimage import map_coordinates
W=os.path.expanduser('~/Wanderlust-native/work/sm-streets/')
v=json.load(open('tests/streets_views.json'))
for f in ('heights_before.npz','heights_new.npz'):
  h=np.load(W+f);at=lambda x,z:map_coordinates(h['height'],[[(z-h['at'][1])/8],[(x-h['at'][0])/8]],order=1)[0]
  for n in ('0095','0250','0500','1250','2750'):
    x,_,z,dx,dz=v[n];p=[at(x+dx*i*4,z+dz*i*4) for i in range(16)];print(n,np.round(np.diff(p)/4*100,1))
import sys;sys.argv=['x','/dev/null'];src=open(W+'laser_ground.py').read().split("lon,lat=lonlat")[0]
exec(src.replace("from common import *","import sys;sys.path.insert(0,W)\nfrom common import *"));cc=(cz,cx)
for q in ("heights_before.npz","heights_new.npz"):
    h=np.load(W+q); e=map_coordinates(h["height"],[(cz-h["at"][1])/8,(cx-h["at"][0])/8],order=1)-g
    for r in (8,30,60): v=e[(far<r)&np.isfinite(g)]; print(q,"within",r,"m: median %.2f, 5/95 %.2f %.2f, worst %.1f"%(np.median(v),*np.percentile(v,(5,95)),abs(v).max()))
    if "new" in q:
        b=(abs(e)>1)&(far<30)&np.isfinite(g); print("off by more than 1 m within 30 m:",b.sum(),np.round(np.column_stack([cx[b],cz[b],e[b]])[::max(1,b.sum()//12)],1).tolist())
