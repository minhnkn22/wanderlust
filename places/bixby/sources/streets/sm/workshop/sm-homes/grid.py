import sys; from PIL import Image,ImageDraw; from pathlib import Path
d,out,*n=sys.argv[1:]; f=[Path(d)/(x+".jpg") for x in n] if n else sorted(Path(d).glob("*.jpg")); c=3; w,h=660,371
o=Image.new("RGB",(c*w,-(-len(f)//c)*h))
for i,p in enumerate(f): im=Image.open(p).resize((w,h)); ImageDraw.Draw(im).text((5,5),p.stem,fill="red"); o.paste(im,(i%c*w,i//c*h))
o.save(out,quality=88)
