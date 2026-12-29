import sys,json,math,numpy as np,shapely,collections; from pathlib import Path
from shapely.geometry import Polygon
sys.path.insert(0,str(Path.home()/"Wanderlust-native/work/dewey-engine")); from tools.houses import planes
S=Path("/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/sources/streets/sm/homes")
H=[{**h,"of":n} for n in "123456" for h in json.load(open(S/n/"homes.json"))]
P=[];T=[];K=[]
for h in H:
    s=shapely.unary_union([Polygon(r["shape"][0],r["shape"][1:]).buffer(.01) for r in h["roofs"]]); c,q=math.cos(h["yaw"]),math.sin(h["yaw"]); P.append(shapely.affinity.affine_transform(s,[c,-q,q,c,*h["at"]]))
    st=[r for r in h["roofs"] if math.hypot(*r["plane"][:2])>=.07 and r["tone"] and Polygon(r["shape"][0]).area>4]; T.append(np.median([r["tone"] for r in st],0) if st else None); K.append(np.median([math.hypot(*r["plane"][:2]) for r in st]) if st else 0)
e=planes.estates(P,T,K); c=collections.Counter(e.tolist())
for g,n in c.items():
    if g>=0: w=[i for i in range(len(H)) if e[i]==g]; print(g,n,"stretch",collections.Counter(H[i]["of"] for i in w),"at",np.mean([H[i]["at"] for i in w],0).round(),"area",np.percentile([P[i].area for i in w],[0,50,100]).round(),"tone",np.mean([T[i] for i in w],0).round(2))
import xml.etree.ElementTree as ET
R=S.parent; sys.path.insert(0,str(R)); 
from tools.streets.town import Map
from tools.streets.build import merged
t=Map(R/"map.osm",json.loads((R/"changes.json").read_text())); src=json.loads((R/"map.json").read_text()); t.place(src["box"],src.get("strip"))
g=[k for k,n in c.items() if k>=0][0]
for i in range(len(H)):
    if e[i]!=g: continue
    s=P[i]; o=(H[i]["id"] or "").split("/")[-1].split("-")[0].rstrip("abcdefghijklmnop"); w=t.ways.get("way/"+o) or t.ways.get(o); ring=Polygon([t.at[n] for n in w]) if w else None
    m=s.minimum_rotated_rectangle; full=s.area/m.area; 
    if full<.93: print(np.round(H[i]["at"]).astype(int),H[i]["id"],"area",round(s.area),"of rect",round(full,2),"ring",round(ring.area) if ring else None,round(ring.area/ring.minimum_rotated_rectangle.area,2) if ring else None,"iou",round(s.intersection(ring).area/s.union(ring).area,2) if ring else None,"roofs",len(H[i]["roofs"]))
