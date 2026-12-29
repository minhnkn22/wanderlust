import json,numpy as np,shapely,sys,os
raw=len(sys.argv)>1
W=os.path.expanduser('~/Wanderlust-native/work/')
sys.argv=['bluff.py',W+'dewey-engine',W+'sm-sea']; sys.path.insert(0,os.getcwd())
import bluff
known=bluff.raster()[1]; from scipy import ndimage as nd; known=nd.distance_transform_edt(~known)<2.5
from shapely.geometry import Polygon
from scipy import ndimage
o=json.load(open("bluff.json"))["outline"]; U=shapely.unary_union([Polygon(r).buffer(0) for r in o])
b=np.load("bluff.npz"); B=b["height"]*.01; bat=b["at"]
d=np.load("heights.npz"); h=d["height"].astype(float); at=d["at"]; s=float(d["step"])
gx,gz=np.meshgrid(at[0]+np.arange(h.shape[1])*s, at[1]+np.arange(h.shape[0])*s)
if not raw:
    ins=shapely.contains_xy(U,gx.ravel(),gz.ravel()).reshape(h.shape); near=ndimage.distance_transform_edt(ins,return_distances=False,return_indices=True); h=np.where(ins,h[tuple(near)],h)
x,z=np.meshgrid(np.arange(bat[0]+4,-3860,2.),np.arange(bat[1]+4,340,2.)); x,z=x.ravel(),z.ravel()
q=shapely.distance(shapely.points(x,z),U); m=(q>0.5)&(q<14); x,z=x[m],z[m]
g=ndimage.map_coordinates(h,[(z-at[1])/s,(x-at[0])/s],order=1); t=ndimage.map_coordinates(B,[z-bat[1],x-bat[0]],order=1)
e=g-t; k=known[np.rint(z-bat[1]).astype(int),np.rint(x-bat[0]).astype(int)]; bad=(abs(e)>2)&(t>18)&k; t=np.where(k,t,0)
print(bad.sum(),"of",len(x),"places off by more than 2 m; worst",e[t>18].min().round(1),e[t>18].max().round(1))
c={}
for a,b_,v in zip(x[bad],z[bad],e[bad]): c.setdefault((int(a//32*32),int(b_//32*32)),[]).append(v)
for k,v in sorted(c.items()): print(k,"px",k[0]-int(bat[0]),k[1]-int(bat[1]),len(v),np.round([min(v),max(v)],1))
