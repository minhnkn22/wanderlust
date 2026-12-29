import json,sys,numpy as np,shapely
from pathlib import Path
from shapely.geometry import Polygon,LineString,Point
E=Path.home()/"Wanderlust-native/work/dewey-engine"; H=Path.home()/"Wanderlust-native/work/sm-homes"; sys.path.insert(0,str(E))
from tools.streets.town import Plane
t=json.load(open("game/data/story/sm/town.json")); pl=Plane(t["latitude"],t["longitude"])
w=np.frombuffer(open("game/data/story/sm/walls.bin","rb").read(),"<f4").reshape(-1,5); T=shapely.STRtree(shapely.linestrings(w[:,[[0,1],[2,3]]]))
way=np.array(json.load(open("tests/streets_route.json"))["at"]).reshape(-1,2)
H_=json.load(open("sources/streets/sm/homes/drawn.json"))["houses"]; polys=[]
for h in H_:
    for ring in h["rings"]:
        p=Polygon([pl.metres(*q) for q in ring]).buffer(0); polys.append((h["id"],p))
        for a,b in zip(p.exterior.coords,p.exterior.coords[1:]):
            l=LineString([a,b])
            if l.length>.5 and not len(T.query(l.centroid,predicate="dwithin",distance=.1)):
                near=T.geometries[T.nearest(l.centroid)].distance(l.centroid); e=np.hypot(*(way-np.array(a)).T)
                print(h["id"],"area %.0f"%p.area,"edge",np.round([*a,*b],1).tolist(),"%.1f m"%l.length,"nearest wall %.2f"%near,"way",e.argmin()*5,"off %.0f"%e.min())
box=np.frombuffer(open("game/data/story/sm_houses/boxes.bin","rb").read(),"<f4").reshape(-1,6)[:,[[0,1],[2,3]]].astype(float); P=shapely.linestrings(box); deep=shapely.unary_union([p for _,p in polys]).buffer(-.5); into=shapely.length(shapely.intersection(P,deep))
for k in np.where(into>.1)[0]:
    c=shapely.centroid(P[k]); print("plain wall",box[k].round(1).tolist(),"%.1f in"%into[k],"of",[(i,round(p.area)) for i,p in polys if p.distance(c)<.5])
for h in json.load(open(H/"houses_left.json"))["houses"]:
    if np.hypot(h["at"][0]-247,h["at"][1]-20)<30: print("left",h["id"],h.get("use"),np.round(h["at"],1).tolist(),"ring" in h, len(h.get("parts",[])))
print("----")
for i in ("home/305","home/335"): print(i,[(round(p.area,1),np.round(p.bounds,1).tolist()) for n,p in polys if n==i])
sys.path.insert(0,"sources/streets/sm"); sys.argv=["x",str(E),str(H)]
from kerb import outlines as parts_of
d=shapely.unary_union([p for _,p in polys])
for h in json.load(open(H/"houses_left.json"))["houses"]:
    if h["id"]=="relation/6562620":
        for q,r in parts_of(h):
            g=Polygon(r); o=g.intersection(d).area
            if o>.05: print("part area %.1f overlap %.2f eave %.1f"%(g.area,o,q["eave"]),np.round(g.bounds,1).tolist())
hs=[]
for h in hs:
    a=np.array(h["at"][:2])
    if np.hypot(*(a-[247,12]))<14 or np.hypot(*(a-[183,-150]))<14: print("measured",h["id"],h.get("use"),"area",h["area"],"seen",h["seen"],"firm",h["firm"],np.round(a,1).tolist(),[round(Polygon(r["shape"][0]).area,1) for r in h["roofs"]])
