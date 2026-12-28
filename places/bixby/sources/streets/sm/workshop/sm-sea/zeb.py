import os,json,sys,numpy as np,shapely
from pathlib import Path; from PIL import Image,ImageDraw
sys.path.insert(0,str(Path.home()/"Wanderlust-native/work/dewey-engine"))
from tools.streets.town import Plane; from tools.streets.traced import Along
B=Path("/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby"); t=json.load(open(B/"game/data/story/sm/town.json")); pl=Plane(t["latitude"],t["longitude"])
cx,cz,R=float(sys.argv[1]),float(sys.argv[2]),float(sys.argv[3]); px=14; n=int(2*R*px); pics=[]
for k in("naip2022","noaa"):
    pic=Image.new("RGB",(n,n))
    for i in range(int((cx-R)//64),int((cx+R)//64)+1):
        for j in range(int((cz-R)//64),int((cz+R)//64)+1):
            f="photo/%s/%d_%d.webp"%(k,i,j)
            if os.path.exists(f): pic.paste(Image.open(f).convert("RGB").resize((64*px,64*px),Image.BICUBIC),(round((i*64-cx+R)*px),round((j*64-cz+R)*px)))
    pics.append(pic)
two=pics[1].copy() if np.array(pics[1]).mean()>5 else pics[0].copy(); g=ImageDraw.Draw(two); f=lambda q:[((x-cx+R)*px,(z-cz+R)*px) for x,z in q]
for one,c in((o,c) for o,c in zip(json.load(open(B/"sources/streets/sm/traced.json"))["streets"],("red",)*99)):
    al=Along([pl.metres(*q) if abs(q[0])>90 else q for q in one["line"]])
    for p in one["paint"]:
        if "bars" in p and p.get("long",0)>2: g.line(f(shapely.LineString([al.at(*q) for q in p["bars"]]).buffer(p["long"]/2,cap_style="flat").exterior.coords),fill={"olympic":"red","lincoln":"cyan"}.get(one["key"],"yellow"),width=2)
s=Image.new("RGB",(3*n,n)); [s.paste(p,(i*n,0)) for i,p in enumerate([*pics,two])]; s.thumbnail((2000,900)); s.save(sys.argv[4]); print(s.size)
