import json,sys,numpy as np
from PIL import Image,ImageDraw
from pathlib import Path
E=Path.home()/"Wanderlust-native/work/dewey-engine"; sys.path.insert(0,str(E))
from tools.streets import gardens; from tools.streets.town import Plane; from tools.streets.traced import Along
B=Path("/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby"); way=np.array(json.load(open(B/"tests/streets_route.json"))["at"]).reshape(-1,2)
t=json.load(open(B/"game/data/story/sm/town.json")); pl=Plane(t["latitude"],t["longitude"]); T=json.load(open(B/"sources/streets/sm/traced.json"))["streets"]
m,w,R=int(sys.argv[1]),sys.argv[2],float(sys.argv[3]); N=900
z=np.load(w+"/homes_photo.npz"); a,st,im=z["at"],float(z["step"]),z["y2022"]; o=way[m//5]; k=gardens.Kinds(B/"game/data/story/sm")
u,v=np.meshgrid(np.linspace(o[0]-R,o[0]+R,N),np.linspace(o[1]-R,o[1]+R,N))
i=((u-.6-a[0])/st).astype(int).clip(0,im.shape[2]-1); j=((v-.7-a[1])/st).astype(int).clip(0,im.shape[1]-1)
C={"road":(70,70,75),"pavement":(200,190,170),"kerb":(255,60,60),"ground":(170,150,120),"grass":(90,150,60)}
f=np.asarray(k(u.ravel(),v.ravel())).reshape(N,N); out=np.zeros((N,N,3),"u1")
for n in np.unique(f): out[f==n]=C.get(str(n),(255,0,255) if n else (0,0,0))
S=Image.new("RGB",(2*N,N)); S.paste(Image.fromarray(np.moveaxis(im[:3,j,i],0,2).astype("u1")),(0,0)); S.paste(Image.fromarray(out),(N,0)); g=ImageDraw.Draw(S)
px=lambda p:((p[0]-o[0]+R)/2/R*N,(p[1]-o[1]+R)/2/R*N)
for d in (0,N): g.line([(px(p)[0]+d,px(p)[1]) for p in way[m//5-5:m//5+6]],fill=(0,255,255),width=1)
for one in T:
    L=[pl.metres(*q) if abs(q[0])>90 else q for q in one["line"]]; al=Along(L)
    for side in("left","right"):
        for s,l in one["kerbs"][side]:
            if l is None: continue
            x,y=px(al.at(s,l))
            if 0<x<N and 0<y<N:
                for d in (0,N): g.ellipse((x+d-3,y-3,x+d+3,y+3),fill=(255,255,0)); g.text((x+d+5,y-5),f"{one['key'][:2]}{side[0]}{s},{l}",fill=(0,255,0) if d else (255,255,0))
S.save("spot1.jpg",quality=92)
