from common import *
import json,os,sys,numpy as np
from pathlib import Path
from PIL import Image,ImageDraw
from tools.streets.coloured import sheet
from scipy.spatial import cKDTree
names=json.load(open(R+"game/data/story/sm/town.json"))["sheet"]; print(names)
K=json.load(open(R+"sources/streets/sm/trees_known.json"))["trees"]
def draw(cx,cz,half=55,k=9):
    im=Image.new("RGB",(2*half*k,2*half*k)); x0,z0=cx-half,cz-half
    for i in range(int(x0//64),int((x0+2*half)//64)+1):
        for j in range(int(z0//64),int((z0+2*half)//64)+1):
            f="photo/naip2022/%d_%d.webp"%(i,j)
            if os.path.exists(f): im.paste(Image.open(f).convert("RGB").resize((64*k,64*k)),(int((i*64-x0)*k),int((j*64-z0)*k)))
    b=Image.new("RGB",im.size); d=ImageDraw.Draw(b)
    for i in range(int(x0//64),int((x0+2*half)//64)+1):
        for j in range(int(z0//64),int((z0+2*half)//64)+1):
            p=Path(R+"game/data/story/sm/s_%d_%d.glb.bin"%(i,j))
            if p.exists():
                for t,c in zip(*sheet(p)):
                    n=names[int(c)]; col=(60,60,64) if "asph" in n or n in("road","lane") else (240,220,60) if n.startswith("line") or n=="zebra" else (150,150,150) if "walk" in n or "conc" in n or "kerb" in n else (90,130,60)
                    d.polygon([((x-x0)*k,(z-z0)*k) for x,z in t],fill=col)
    for a in (im,b):
        d=ImageDraw.Draw(a)
        for o in K:
            x,z=(o[1]-x0)*k,(o[2]-z0)*k; d.ellipse((x-6,z-6,x+6,z+6),outline=(255,0,0),width=3)
    o=Image.new("RGB",(im.size[0]*2,im.size[1])); o.paste(im,(0,0)); o.paste(b,(im.size[0],0)); return o
draw(343,298).save("lossb.jpg",quality=85)
