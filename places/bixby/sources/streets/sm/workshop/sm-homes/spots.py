import json,sys,numpy as np
from PIL import Image,ImageDraw
from pathlib import Path
E=Path.home()/"Wanderlust-native/work/dewey-engine"; sys.path.insert(0,str(E))
from tools.streets import gardens
B=Path("/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby"); way=np.array(json.load(open(B/"tests/streets_route.json"))["at"]).reshape(-1,2)
spots=[(155,"s1"),(545,"s2"),(848,"s2"),(1290,"s4"),(1390,"s4"),(2952,"s7"),(2985,"s7"),(3370,"s7")]
C={"road":(70,70,75),"concrete_road":(110,110,115),"pavement":(200,190,170),"kerb":(255,60,60),"ground":(170,150,120),"grass":(90,150,60)}
k=gardens.Kinds(B/"game/data/story/sm"); R=28; N=400; S=Image.new("RGB",(1600,1600))
for q,(m,w) in enumerate(spots):
    z=np.load(w+"/homes_photo.npz"); a,st,im=z["at"],float(z["step"]),z["y2022"]; o=way[m//5]
    u,v=np.meshgrid(np.linspace(o[0]-R,o[0]+R,N),np.linspace(o[1]-R,o[1]+R,N))
    i=((u-.6-a[0])/st).astype(int).clip(0,im.shape[2]-1); j=((v-.7-a[1])/st).astype(int).clip(0,im.shape[1]-1)
    f=np.asarray(k(u.ravel(),v.ravel())).reshape(N,N); out=np.zeros((N,N,3),"u1")
    for n in np.unique(f): out[f==n]=C.get(str(n),(255,0,255) if n else (0,0,0))
    x,y=q%2*800,q//2*400
    S.paste(Image.fromarray(np.moveaxis(im[:3,j,i],0,2).astype("u1")),(x,y)); S.paste(Image.fromarray(out),(x+400,y)); g=ImageDraw.Draw(S)
    for d in (0,400): g.line([((p[0]-o[0]+R)/2/R*N+d+x,(p[1]-o[1]+R)/2/R*N+y) for p in way[max(m//5-4,0):m//5+5]],fill=(0,255,255),width=2)
    g.text((x+5,y+5),str(m),fill=(255,255,0))
S.save("spots.jpg",quality=90)
