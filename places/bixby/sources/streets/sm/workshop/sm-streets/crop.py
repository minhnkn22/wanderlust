# crop.py OUT x0 z0 x1 z1 [lines.json]: a piece of seam_plain.jpg with a grid every 5 m
import sys,json
from PIL import Image,ImageDraw,ImageEnhance
o,x0,z0,x1,z1=sys.argv[1],*map(float,sys.argv[2:6]); H,K=115,8; S=int(1100/max(x1-x0,z1-z0)); 
im=Image.open("seam_plain.jpg").crop([int((v+H)*K) for v in (x0,z0,x1,z1)]).resize((int((x1-x0)*S),int((z1-z0)*S)),Image.LANCZOS)
im=ImageEnhance.Contrast(im).enhance(1.35); d=ImageDraw.Draw(im)
v=int(x0//5+1)*5
while v<x1: d.line([((v-x0)*S,0),((v-x0)*S,im.height)],fill=(255,255,0) if v%10==0 else (150,150,60)); d.text(((v-x0)*S+2,2),str(v),fill=(255,0,0)); v+=5
v=int(z0//5+1)*5
while v<z1: d.line([(0,(v-z0)*S),(im.width,(v-z0)*S)],fill=(255,255,0) if v%10==0 else (150,150,60)); d.text((2,(v-z0)*S+2),str(v),fill=(255,0,0)); v+=5
if len(sys.argv)>6:
    for p in json.load(open(sys.argv[6])): d.line([((a-x0)*S,(b-z0)*S) for a,b in p],fill=(255,40,40),width=2)
im.save(o,quality=92)
