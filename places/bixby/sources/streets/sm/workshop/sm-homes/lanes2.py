import json,numpy as np,shapely,sys,xml.etree.ElementTree as ET
from shapely.geometry import Polygon,LineString,Point
from PIL import Image,ImageDraw
B="/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/"; S=B+"sources/streets/sm/"
sys.path.insert(0,"/Users/nmmacmini/Wanderlust-native/work/dewey-engine")
from tools.streets.town import Plane
plan=json.load(open(B+"game/data/story/sm/town.json")); pl=Plane(plan["latitude"],plan["longitude"])
lanes={l["id"]:l for l in json.load(open(B+"game/data/story/sm/network.json"))["lanes"]}
d=json.load(open(S+"homes/drawn.json")); hs=[Polygon([pl.metres(*p) for p in h["rings"][0]]).buffer(0) for h in d["houses"]]; T=shapely.STRtree(hs)
t=ET.parse(S+"map.osm").getroot(); at={e.get("id"):pl.metres(float(e.get("lon")),float(e.get("lat"))) for e in t.iter("node")}
osm=[Polygon([at[r.get("ref")] for r in w.iter("nd") if r.get("ref") in at]) for w in t.iter("way") if any(g.get("k")=="building" for g in w.iter("tag")) and sum(1 for _ in w.iter("nd"))>3]
pts=[]
for i in (206,407,422,424,458,502,693,1838,1842):
    p=np.array(lanes[i]["points"]).reshape(-1,3)[:,[0,2]]; l=LineString(p); near=[hs[k] for k in T.query(l.buffer(3))]
    if not near: continue
    c=min(near,key=lambda h:h.distance(l)); q=shapely.ops.nearest_points(l,c)[0]; pts.append((i,q,c.distance(l),c.buffer(0).area))
photos=[np.load(f"s{n}/homes_photo.npz") for n in "123456"]
tiles=[]
for i,q,dist,area in pts:
    for z in photos:
        a,st=z["at"],float(z["step"]); h,w=z["y2022"].shape[1:]
        if a[0]+15<q.x<a[0]+w*st-15 and a[1]+15<q.y<a[1]+h*st-15: break
    x0,y0=q.x-15,q.y-15; j=int((x0-a[0])/st),int((y0-a[1])/st); im=Image.fromarray(np.moveaxis(z["y2022"][:3,j[1]:j[1]+100,j[0]:j[0]+100],0,2).astype("u1")).resize((600,600),Image.BICUBIC); dr=ImageDraw.Draw(im); f=lambda c:[((x-x0)*20,(y-y0)*20) for x,y in c]
    b=shapely.box(x0,y0,x0+30,y0+30)
    for o in osm:
        if o.intersects(b): dr.line(f(o.exterior.coords),fill=(255,230,0),width=2)
    for o in hs:
        if o.intersects(b): dr.line(f(o.exterior.coords),fill=(255,40,40),width=3)
    for l in lanes.values():
        p=np.array(l["points"]).reshape(-1,3)[:,[0,2]]
        if "junction" not in l and LineString(p).intersects(b): dr.line(f(p),fill=(60,160,255),width=2)
    dr.text((8,8),f"{i} {dist:.2f} m, {area:.0f} m2",fill=(255,255,255)); tiles.append(im)
s=Image.new("RGB",(1800,600*((len(tiles)+2)//3)))
for k,i in enumerate(tiles): s.paste(i,(k%3*600,k//3*600))
s.save("lanes.jpg",quality=88)
