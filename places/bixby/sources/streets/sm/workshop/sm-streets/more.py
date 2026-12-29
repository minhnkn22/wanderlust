import sys; from common import *
exec(open("postview.py").read().split("if __name__")[0]); from PIL import ImageDraw
import xml.etree.ElementTree as ET,shapely
t=ET.parse(R+"sources/streets/sm/map.osm").getroot(); J=[]
for n in t.iter("node"):
    g={k.get("k"):k.get("v") for k in n.iter("tag")}; p=pl.metres(float(n.get("lon")),float(n.get("lat")))
    if g.get("highway")=="bus_stop" or g.get("public_transport")=="platform":
        d=WAY.distance(shapely.Point(p))
        if d<30: print("bus",n.get("id"),"s%d"%WAYS[0].project(shapely.Point(p)),[round(v,1) for v in p],{k:g[k] for k in("shelter","bench","bin","lit") if k in g}); J.append((p[0],p[1],"bus s%d"%WAYS[0].project(shapely.Point(p))))
exec(open("lampsfind.py").read().split("o=np.array(out)")[0]); o=np.array(out)
q=(o[:,4]>10.6)&(o[:,6]>1.9)&(o[:,11]>7)
for r in o[q]: print("arm s%d h%.1f long %.1f n%d/%d at %.0f %.0f"%(r[12],r[4],r[6],r[7],r[8],r[2],r[3])); J.append(((r[0]+r[2])/2,(r[1]+r[3])/2,"arm s%d %.1f"%(r[12],r[4])))
S=300;h=11;k=S/2/h;C=6; O=Image.new("RGB",(S*C,S*((len(J)*2+C-1)//C)))
for i,(cx,cz,n) in enumerate(J):
    im,b=view(cx,cz,h,k)
    for j,a in enumerate((im,b)):
        a=a.resize((S,S)); d=ImageDraw.Draw(a); d.ellipse([S/2-5,S/2-5,S/2+5,S/2+5],outline=(255,0,255)); d.text((4,4),n,fill=(255,255,0)); u=i*2+j; O.paste(a,(S*(u%C),S*(u//C)))
O.save("more.jpg",quality=85)
