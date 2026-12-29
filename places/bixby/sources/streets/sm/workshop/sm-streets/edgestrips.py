import json,subprocess
from strips import *
g=shot("naip2022"); e=json.load(open("edge.json")); rows=json.load(open("roads.json")); im_=[]
o=np.array(pl.metres(-118.45631,34.00969)); from shapely.geometry import box as B
sq=B(o[0]-75,o[1]-75,o[0]+75,o[1]+75)
for k in ("17","165","577","578"):
    L=LineString(e[k]); s0=L.project(L.intersection(sq.exterior) if not hasattr(L.intersection(sq.exterior),"geoms") else L.intersection(sq.exterior).geoms[0])
    a,b=max(0,s0-60),min(L.length,s0+60); im,p,l=pull(L,a,b,14,.1,g); im=Image.fromarray(np.clip(im*1.25,0,255).astype("u1")); d=ImageDraw.Draw(im)
    for m in range(-14,15,2): d.line([(0,(14-m)/.1),(im.width,(14-m)/.1)],fill=(255,255,0) if m==0 else (110,110,30))
    d.line([((s0-a)/.1,0),((s0-a)/.1,280)],fill=(255,0,0)); d.text((4,2),k+" inside is "+("left" if sq.contains(Point(p[0])) else "right"),fill=(255,0,0))
    im_.append(im)
s=Image.new("RGB",(1200,284*len(im_)))
for i,m in enumerate(im_): s.paste(m,(0,i*284))
s.save("edges.jpg",quality=92)
