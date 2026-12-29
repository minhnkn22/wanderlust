# relief.py X0 Z0 X1 Z1 OUT: the laser's top surface as relief, the ground's brightness, NAIP; outlines and the way over each
import sys,os,json,numpy as np
sys.path.insert(0,os.path.expanduser("~/Wanderlust-native/work/sm-streets")); from common import *
from scipy import ndimage; from PIL import Image,ImageDraw
x0,z0,x1,z1=map(float,sys.argv[1:5]); st=.25; px=8 if len(sys.argv)<7 else float(sys.argv[6])
d=np.load("pts1.npz"); k=(d["x"]>x0)&(d["x"]<x1)&(d["z"]>z0)&(d["z"]<z1); d={n:d[n][k] for n in d.files}
W_,H_=int((x1-x0)/st),int((z1-z0)/st); i=((d["x"]-x0)/st).astype(int).clip(0,W_-1); j=((d["z"]-z0)/st).astype(int).clip(0,H_-1)
def grid(v,m,how):
    o=np.full((H_,W_),-1e9 if how=="max" else 0.); c=np.zeros((H_,W_))
    if how=="max": np.maximum.at(o,(j[m],i[m]),v[m]); bad=o<-1e8
    else: np.add.at(o,(j[m],i[m]),v[m]); np.add.at(c,(j[m],i[m]),1); bad=c==0; o=o/np.maximum(c,1)
    n=ndimage.distance_transform_edt(bad,return_distances=False,return_indices=True); return o[tuple(n)]
top=grid(d["y"],d["nth"]==1,"max"); lit=grid(d["light"].astype(float),d["kind"]==2,"mean")
gy,gx=np.gradient(top,st); sh=1/np.sqrt(1+gx**2+gy**2); sh=np.clip((sh*1.0+(-gx*.6-gy*.5)*sh)*.75,0,1)
g=ndimage.minimum_filter(grid(d["y"],d["kind"]==2,"mean"),5); hh=np.clip((top-g)/9,0,1)
A=np.stack([sh*(.55+.45*hh),sh*(.75-.1*hh),sh*(.95-.6*hh)],-1)
lo,hi=np.percentile(lit,[2,98]); B=np.repeat(np.clip((lit-lo)/(hi-lo),0,1)[...,None],3,-1)
n=np.load("naip1.npz"); a=n["at"]; q=n["y2022"].astype(float); s=float(n["step"]); jj,ii=np.mgrid[:H_,:W_]; C=np.stack([ndimage.map_coordinates(q[c],[(z0+(jj+.5)*st-a[1])/s-.5,(x0+(ii+.5)*st-a[0])/s-.5],order=1) for c in (0,1,2)],-1)/255
m=json.load(open(R+"sources/streets/sm/map.json")); im=[]
from tools.streets import town as tt
rings=[]
import xml.etree.ElementTree as ET
t=ET.parse(R+"sources/streets/sm/map.osm").getroot(); nd={e.get("id"):pl.metres(float(e.get("lon")),float(e.get("lat"))) for e in t.iter("node")}
for e in t.iter("way"):
    if any(g_.get("k")=="building" for g_ in e.iter("tag")): rings.append((e.get("id"),[nd[r.get("ref")] for r in e.iter("nd") if r.get("ref") in nd]))
way=np.array(json.load(open(R+"tests/streets_route.json"))["at"]).reshape(-1,2)
for v in (A,B,C):
    p=Image.fromarray((np.clip(v,0,1)*255).astype("u1")).resize((int((x1-x0)*px),int((z1-z0)*px)),Image.BICUBIC); dr=ImageDraw.Draw(p); f=lambda r:[((x-x0)*px,(z-z0)*px) for x,z in r]
    for id_,r in rings:
        if len(r)>2 and any(x0<x<x1 and z0<z<z1 for x,z in r):
            dr.line(f(r),fill=(255,60,60),width=2)
            if v is A: c=np.mean(r,0); dr.text(f([c])[0],id_[-4:],fill=(255,255,0))
    dr.line(f(way[:90]),fill=(60,160,255),width=2); im.append(p)
o=Image.new("RGB",(im[0].width,sum(p.height for p in im))); y=0
for p in im: o.paste(p,(0,y)); y+=p.height
o.save(sys.argv[5],quality=88); print(o.size)
