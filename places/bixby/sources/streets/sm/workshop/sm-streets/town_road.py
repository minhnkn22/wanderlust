# town_road.py: the asphalt as the town has it, by section along the way: linear r g b after `light`
from common import *
import io
from pathlib import Path
from PIL import Image,ImageDraw
from tools.streets.coloured import sheet
lin=lambda v: np.where(v<=.04045,v/12.92,((v+.055)/1.055)**2.4)
T_=R+"game/data/story/sm/"; C=json.load(open(T_+"colours.json")); names=json.load(open(T_+"town.json"))["sheet"]; blob=open(T_+"colours.bin","rb").read(); out=[]
w=WAYS[0]
if w.coords[0][1]<w.coords[-1][1]: w=w.reverse()
for s in range(100,3500,100):
    q=w.interpolate(s); i,j=int(q.x//64),int(q.y//64); k="s_%d_%d"%(i,j)
    if k not in C["sections"]: k="%d_%d"%(i,j)
    if k not in C["sections"]: print(s,"none"); continue
    a,b=C["sections"][k][:2]; im=lin(np.asarray(Image.open(io.BytesIO(blob[a:a+b])).convert("RGB"),"f4")/255); n=im.shape[0]
    tri,kind=sheet(Path(T_+"s_%d_%d.glb.bin"%(i,j))); m=Image.new("1",(n,n)); d=ImageDraw.Draw(m)
    for t,c in zip(tri,kind):
        if names[c]=="road": d.polygon([((x-i*64)*n/64,(z-j*64)*n/64) for x,z in t],fill=1)
    m=np.asarray(m); v=np.median(im[m],0)*C["light"]["road"]; out.append(v); print(s,k,v.round(3),"r/b %.2f"%(v[0]/v[2]))
print(np.median(out,0).round(3))
