# strip.py sN METRE0 METRE1 OUT [years]: the photograph straightened along the way, 8 m left and 10 m right, with the traced green, kerbs and the parked cars
import json,sys,numpy as np,shapely
from PIL import Image,ImageDraw
from pathlib import Path
E=Path.home()/"Wanderlust-native/work/dewey-engine"; B=Path("/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby"); S=B/"sources/streets/sm"; sys.path[:0]=[str(E),str(S)]
from kerb import Cycling; from tools.streets.town import Plane; from tools.streets.traced import Along
d,a,b,out=sys.argv[1],int(sys.argv[2]),int(sys.argv[3]),sys.argv[4]; z=np.load(d+"/homes_photo.npz"); at,st=z["at"],float(z["step"])
t=json.load(open(B/"game/data/story/sm/town.json")); pl=Plane(t["latitude"],t["longitude"]); way=np.array(json.load(open(B/"tests/streets_route.json"))["at"]).reshape(-1,2)
L=shapely.LineString(way[a//5:b//5+1]); K=12; n,m=int((b-a)*K),18*K
p0=way[a//5]; u=(way[b//5]-p0); u=u/np.hypot(*u); r=np.array([-u[1],u[0]])
s,o=np.meshgrid(np.arange(n)/K,np.arange(m)/K-8); P=p0+s[...,None]*u+o[...,None]*r
rows=[]
c=Cycling(json.load(open(S/"traced.json")),pl,Along); cars=json.load(open(S/"street.json"))["cars"]
def px(q): e=np.asarray(q)-p0; return [(float(x@u)*K,(float(x@r)+8)*K) for x in e]
for y in (sys.argv[5:] or ["y2020","y2022","y2024"]):
    im=z[y]; i=((P[...,0]-.6-at[0])/st).astype(int).clip(0,im.shape[2]-1); j=((P[...,1]-.7-at[1])/st).astype(int).clip(0,im.shape[1]-1)
    rows.append(Image.fromarray(np.moveaxis(im[:3,j,i],0,2).astype("u1")))
two=rows[-1].copy(); g=ImageDraw.Draw(two)
box=shapely.box(*(np.array([p0,p0+u*(b-a)]).min(0)-15),*(np.array([p0,p0+u*(b-a)]).max(0)+15))
for q in shapely.get_parts(c.green.intersection(box)): g.line(px(np.array(q.exterior.coords)),fill=(0,255,0),width=1)
for q in shapely.get_parts(c.kerbs.intersection(box)): g.line(px(np.array(q.coords)),fill=(255,255,0),width=1)
for v in cars:
    if not box.contains(shapely.Point(v["at"])): continue
    l,w=json.load(open(B/"game/assets/cars"/v["car"]/"sheet.json"))["size"][:2]; O,W=np.array([np.cos(v["yaw"]),-np.sin(v["yaw"])]),np.array([-np.sin(v["yaw"]),-np.cos(v["yaw"])]); q=np.array(v["at"])
    g.line(px([q+O*w/2*i+W*l/2*j for i,j in((-1,-1),(1,-1),(1,1),(-1,1),(-1,-1))]),fill=(255,60,60),width=1)
    n_=c.off(q,v["yaw"],w,l)
    if np.hypot(*(n_-q))>.01: g.line(px([n_+O*w/2*i+W*l/2*j for i,j in((-1,-1),(1,-1),(1,1),(-1,1),(-1,-1))]),fill=(80,200,255),width=1)
rows.append(two); H=Image.new("RGB",(n,len(rows)*(m+6)))
for k,q in enumerate(rows): H.paste(q,(0,k*(m+6)))
H.save(out,quality=90); print(H.size)
