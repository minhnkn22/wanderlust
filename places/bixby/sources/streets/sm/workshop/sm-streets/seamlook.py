from PIL import Image,ImageDraw
import json,os,sys
sys.path.insert(0,"."); from common import *
from pathlib import Path
from tools.streets.coloured import sheet
W_=W; x0,z0=300,1120; s=210; k=8
im=Image.new("RGB",(s*k,s*k))
import math
for i in range(x0//64,(x0+s)//64+1):
    for j in range(z0//64,(z0+s)//64+1):
        f=W+"photo/naip2022/%d_%d.webp"%(i,j)
        if os.path.exists(f): im.paste(Image.open(f).convert("RGB").resize((64*k,64*k),3),((i*64-x0)*k,(j*64-z0)*k))
b=im.copy(); d=ImageDraw.Draw(b); names=json.load(open(R+"game/data/story/sm/town.json"))["sheet"]
for i in range(x0//64,(x0+s)//64+1):
    for j in range(z0//64,(z0+s)//64+1):
        p=Path(R+"game/data/story/sm/s_%d_%d.glb.bin"%(i,j))
        if p.exists():
            for t,c in zip(*sheet(p)):
                n=names[c]
                if n.startswith("line") or n=="zebra": d.polygon([((x-x0)*k,(z-z0)*k) for x,z in t],fill=(255,60,0) if "centre" in n or "yellow" in n else (0,255,255))
q=[((436.6-75-x0)*k,(1229.9-75-z0)*k),((436.6+75-x0)*k,(1229.9+75-z0)*k)]; d.rectangle([*q[0],*q[1]],outline=(255,0,0),width=3)
o=Image.new("RGB",(s*k*2,s*k)); o.paste(im,(0,0)); o.paste(b,(s*k,0)); o.resize((2000,1000)).save("seamlook.jpg",quality=88)
im.crop((40*k,60*k,130*k,130*k)).resize((1400,1088)).save("seamzoom.jpg")
def z(a,b,w): return im.crop((int((a-x0)*k),int((b-z0)*k),int((a-x0+w)*k),int((b-z0+w)*k))).resize((660,660),3)
o=Image.new("RGB",(1980,1320))
for n,(a,b) in enumerate([(318,1160),(340,1195),(305,1250),(470,1130),(470,1245),(430,1195)]): o.paste(z(a,b,40),((n%3)*660,n//3*660))
o.save("seamzoom.jpg",quality=88)
