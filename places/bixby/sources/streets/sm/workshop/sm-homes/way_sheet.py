# way_sheet.py DIR: sheets of twelve, each picture with its metre
import sys; from pathlib import Path; from PIL import Image,ImageDraw,ImageFont
d=Path(sys.argv[1]); f=sorted(d.glob("[0-9]*.jpg")); F=ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc",22)
for n in range(0,len(f),12):
    s=Image.new("RGB",(1920,1440))
    for i,p in enumerate(f[n:n+12]):
        im=Image.open(p).resize((640,360)); ImageDraw.Draw(im).text((8,6),p.stem,fill=(255,255,0),font=F,stroke_width=2,stroke_fill=(0,0,0)); s.paste(im,(i%3*640,i//3*360))
    s.save(d/f"sheet{n//12}.jpg",quality=88); print(d/f"sheet{n//12}.jpg")
