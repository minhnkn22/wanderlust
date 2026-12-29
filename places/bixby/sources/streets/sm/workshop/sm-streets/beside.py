# beside.py NAMES: the made street from above beside the photograph of the same place (NOAA where there is one, else NAIP)
import sys
from common import *
from PIL import Image
S=json.load(open(R+"tests/streets_views.json"))
# straight down from 90 m with 58 degrees: 99.8 m high, 177.4 m wide
H=2*90*np.tan(np.radians(29)); V=H*16/9
rows=[]
for n in sys.argv[1].split(","):
    x,y,z,a,b=S[n]; cx,cz=x+a*20,z+b*20; px=6; w,h=int(V*px),int(H*px)
    pic=Image.new("RGB",(w,h))
    for kind in("naip2022","noaa"):
        for i in range(int((cx-V/2)//64),int((cx+V/2)//64)+1):
            for j in range(int((cz-H/2)//64),int((cz+H/2)//64)+1):
                f="photo/%s/%d_%d.webp"%(kind,i,j)
                if os.path.exists(f): pic.paste(Image.open(f).resize((64*px,64*px),Image.BICUBIC),(round((i*64-cx+V/2)*px),round((j*64-cz+H/2)*px)))
    g=Image.open("shots/%s_above_%s.jpg"%(n,sys.argv[3] if len(sys.argv)>3 else "fp"))
    row=Image.new("RGB",(1920,540)); row.paste(pic.resize((960,540),Image.LANCZOS),(0,0)); row.paste(g.resize((960,540),Image.LANCZOS),(960,0)); rows.append(row)
o=Image.new("RGB",(1920,540*len(rows)))
for i,r in enumerate(rows): o.paste(r,(0,540*i))
o.save(sys.argv[2],quality=86)
