# the block's square and 40 m round it: photograph, my kerbs (red), the town's kerbs (yellow) and lanes (blue)
import sys
from common import *
from PIL import Image,ImageDraw
sys.path.insert(0,R+"sources/venues/sm_dewey")
import importlib,plan
o=np.array(pl.metres(-118.45631,34.00969)); H=115;K=8
im=Image.new("RGB",(2*H*K,2*H*K))
i0,i1=int((o[0]-H)//64),int((o[0]+H)//64); j0,j1=int((o[1]-H)//64),int((o[1]+H)//64)
for i in range(i0,i1+1):
    for j in range(j0,j1+1):
        f=W+f"photo/naip2022/{i}_{j}.webp"
        if os.path.exists(f): im.paste(Image.open(f).resize((64*K,64*K),Image.BICUBIC),(round((i*64-o[0]+H)*K),round((j*64-o[1]+H)*K)))
im=im.point(lambda v:min(255,int(v*1.25)))
d=ImageDraw.Draw(im); f=lambda p:[((x+H)*K,(z+H)*K) for x,z in p]
if len(sys.argv)<2:
    for n in dir(plan):
        if n.startswith("KERB"): d.line(f(getattr(plan,n)),fill=(255,60,60),width=2)
    for l in json.load(open(R+"game/data/story/sm/network.json"))["lanes"]:
        p=np.array(l["points"]).reshape(-1,3)[:,[0,2]]-o
        if (np.abs(p).min(0)<H).all() and "junction" not in l: d.line(f(p),fill=(60,160,255),width=1)
d.rectangle([(H-75)*K]*2+[(H+75)*K]*2,outline=(255,255,0))
for v in range(-110,111,10):
    d.text(((v+H)*K,2),str(v),fill=(255,255,0)); d.text((2,(v+H)*K),str(v),fill=(255,255,0))
im.save("seam%s.jpg"%("" if len(sys.argv)<2 else "_plain"),quality=92); print(o)
