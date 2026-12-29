# zoom.py OUT ref FROM TO ROW HALF PX [plan]: closer strips, brightened by the place itself, ruler every metre at the left edge, and what traced.json draws there
import sys,json,os
from strips import *
from scipy import ndimage as nd
out,ref,f,t,row,half,px=sys.argv[1],sys.argv[2],*map(float,sys.argv[3:8])
line=LineString(json.load(open(f"ref_{ref}.json"))); g=shot("best"); rows=[]
P=json.load(open(sys.argv[8])) if len(sys.argv)>8 else None
P=next((s for s in P["streets"] if s["key"]==ref),None) if P else None
for a in np.arange(f,t-1,row):
    b=min(a+row,t); im,_,_=pull(line,a,b,half,1/px,g)
    v=im/255; m=nd.gaussian_filter(v.mean(2),px*7)[...,None]; v=np.clip(v*(.45/(m+.05))**.7,0,1); v=v+(v-nd.gaussian_filter(v,(px*.5,px*.5,0)))*.7
    im=Image.fromarray((np.clip(v,0,1)*255).astype("u1")); d=ImageDraw.Draw(im); X=lambda s:(s-a)*px; Y=lambda o:(half-o)*px
    for o in range(-int(half),int(half)+1):
        k=o%5==0; d.line([(0,Y(o)),(26 if k else 10,Y(o))],fill=(255,255,0)); d.line([(im.width/2,Y(o)),(im.width/2+(26 if k else 10),Y(o))],fill=(255,255,0))
        if k: d.text((28,Y(o)-6),str(o),fill=(255,255,0)); d.text((im.width/2+28,Y(o)-6),str(o),fill=(255,255,0))
    for s in range(int(np.ceil(a/5))*5,int(b),5): d.line([(X(s),0),(X(s),12 if s%10==0 else 6)],fill=(255,60,60)); s%10==0 and d.text((X(s)+3,2),str(s),fill=(255,60,60))
    if P:
        q=lambda r:[(X(s),Y(o)) for s,o in r]
        for side in("left","right"):
            d.line(q(P["kerbs"][side]),fill=(255,40,40),width=2)
            for part in [[]]+[p for p in __import__("tools.streets.traced",fromlist=["x"]).stretches(P.get("backs",{}).get(side) or [])]:
                if part: d.line(q(part),fill=(255,160,40),width=1)
        for i in P.get("islands",[]): d.line(q(i["ring"]+i["ring"][:1]),fill=(255,0,255),width=2)
        for i in [i for i in P.get("paint",[]) if "at" not in i]:
            c=(0,255,255) if "line" in i else (80,255,80)
            r=i.get("line") or i.get("bars") or i["ring"]+i["ring"][:1]; d.line(q(r),fill=c,width=1)
    rows.append(im)
w=max(r.width for r in rows); h=rows[0].height; s=Image.new("RGB",(w,(h+4)*len(rows)))
for k,r in enumerate(rows): s.paste(r,(0,k*(h+4)))
s.save(out,quality=88); print(s.size)
