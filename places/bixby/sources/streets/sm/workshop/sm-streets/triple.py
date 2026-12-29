# triple.py OUT NAMES: driver's seat | photograph from the air | the made street from above
import sys
argv=sys.argv[:]; sys.argv=["beside",argv[2],"/tmp/_b.png"]
exec(open("beside.py").read())
b=Image.open("/tmp/_b.png"); names=argv[2].split(","); out=Image.new("RGB",(1920,360*len(names)))
from PIL import ImageDraw
d=ImageDraw.Draw(out)
for i,n in enumerate(names):
    web="shots/web/%04d.jpg"%(int(n)-95); f=web if os.path.exists(web) else "shots/%s_fp.jpg"%n
    out.paste(Image.open(f).resize((640,360),Image.LANCZOS),(0,360*i)); out.paste(b.crop((0,540*i,1920,540*i+540)).resize((1280,360),Image.LANCZOS),(640,360*i)); d.text((8,360*i+6),n+" m"+("" if f==web else " (Forward+)"),fill="white")
out.save(argv[1],quality=84); os.remove("/tmp/_b.png")
