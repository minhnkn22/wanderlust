# overlay.py OUT X0 Z0 SIZE...: the trees over the photograph from above
import sys
import sys,json,zlib,numpy as np
from PIL import Image,ImageDraw
im=Image.open("seen.png").convert("RGB"); d=json.load(open("trees.json")); t=np.frombuffer(zlib.decompress(open("trees.bin","rb").read()),"f4")[-d["trees"]*6:].reshape(-1,6)
n=len(json.load(open("trees_known.json"))["trees"]); out=[]
for a in sys.argv[2:]:
    x0,z0,s=map(int,a.split(",")); k=760//s; c=im.crop((x0+660,z0+1424,x0+660+s,z0+1424+s)).resize((s*k,s*k),3); q=ImageDraw.Draw(c)
    for i,(x,z,h,w,kind,_) in enumerate(t):
        if x0<x<x0+s and z0<z<z0+s:
            X,Y,r=(x-x0)*k,(z-z0)*k,w/2*k; col=(255,60,60) if i>=len(t)-n else (90,200,255); q.ellipse((X-r,Y-r,X+r,Y+r),outline=col,width=2); q.text((X-8,Y-5),d["kinds"][int(kind)][:3]+"%d"%h,fill=col)
    out.append(c)
w=sum(o.width for o in out); I=Image.new("RGB",(w,760)); X=0
for o in out: I.paste(o,(X,0)); X+=o.width
I.save(sys.argv[1],quality=85)
