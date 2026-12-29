import sys; from pathlib import Path; from PIL import Image,ImageDraw
d=Path(sys.argv[1]); s=Image.new("RGB",(1920,1080))
for i,p in enumerate(sorted(d.glob("free*.jpg"))[:9]):
    im=Image.open(p).resize((640,360)); ImageDraw.Draw(im).text((8,8),p.stem,fill=(255,255,0)); s.paste(im,(i%3*640,i//3*360))
s.save(d/"nine.jpg",quality=90)
