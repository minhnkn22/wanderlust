import json,sys,numpy as np
from PIL import Image,ImageDraw
from pathlib import Path
E=Path.home()/"Wanderlust-native/work/dewey-engine"; sys.path.insert(0,str(E))
from tools.streets import gardens
B=Path("/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby"); way=np.array(json.load(open(B/"tests/streets_route.json"))["at"]).reshape(-1,2)
z=np.load("s6/homes_photo.npz"); a,st,im=z["at"],float(z["step"]),z["y2022"]
o=way[450]; R=32; N=800
u,v=np.meshgrid(np.linspace(o[0]-R,o[0]+R,N),np.linspace(o[1]-R,o[1]+R,N))
i=((u-.6-a[0])/st).astype(int); j=((v-.7-a[1])/st).astype(int); pic=Image.fromarray(np.moveaxis(im[:3,j,i],0,2).astype("u1"))
k=gardens.Kinds(B/"game/data/story/sm"); f=np.asarray(k(u.ravel(),v.ravel()) if callable(k) else k.at(u.ravel(),v.ravel())).reshape(N,N)
print(np.unique(f,return_counts=True)); C={"road":(70,70,75),"pavement":(200,190,170),"kerb":(255,60,60),"ground":(170,150,120),"grass":(90,150,60)}
out=np.zeros((N,N,3),"u1")
for n in np.unique(f): out[f==n]=C.get(str(n),(255,0,255) if n else (0,0,0))
s=Image.new("RGB",(2*N,N)); s.paste(pic,(0,0)); s.paste(Image.fromarray(out),(N,0)); g=ImageDraw.Draw(s)
for d in (0,N): g.line([((p[0]-o[0]+R)/2/R*N+d,(p[1]-o[1]+R)/2/R*N) for p in way[435:465]],fill=(0,255,255),width=2)
s.save("med.jpg")
