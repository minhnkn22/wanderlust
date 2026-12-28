# compare.py OUT NAMES: from the seat in Chrome, the made street from above, the photograph of 2022 of the same place
import sys
from common import *
from PIL import Image,ImageDraw
S=json.load(open(R+"tests/streets_views.json")); A="/Users/nmmacmini/Wanderlust-native/work/sm-streets/shots/"
H=2*90*np.tan(np.radians(29)); V=H*16/9; rows=[]
for n in sys.argv[2].split(","):
    x,y,z,a,b=S["sea"+n]; cx,cz=x+a*20,z+b*20; px=6; w,h=int(V*px),int(H*px); pic=Image.new("RGB",(w,h))
    for i in range(int((cx-V/2)//64),int((cx+V/2)//64)+1):
        for j in range(int((cz-H/2)//64),int((cz+H/2)//64)+1):
            for k in("naip2022",):
                f="photo/%s/%d_%d.webp"%(k,i,j)
                if os.path.exists(f): pic.paste(Image.open(f).convert("RGB").resize((64*px,64*px),Image.BICUBIC),(round((i*64-cx+V/2)*px),round((j*64-cz+H/2)*px)))
    row=Image.new("RGB",(1920,360))
    for k,im in enumerate((Image.open(A+"web/%s.jpg"%n),Image.open(A+"sea%s_above_fp.jpg"%n),pic)): row.paste(im.resize((640,360),Image.LANCZOS),(640*k,0))
    ImageDraw.Draw(row).text((8,6),"%d m"%int(n),fill=(255,255,255)); rows.append(row)
o=Image.new("RGB",(1920,360*len(rows)))
for i,r in enumerate(rows): o.paste(r,(0,360*i))
o.save(sys.argv[1],quality=82)
