# lanecheck.py: lanes that lose their room to houses/drawn.json, without building the town (the check of tools/streets/build.py alone), and against commit 39816c4a
import sys,json,time,subprocess,numpy as np
sys.path.insert(0,"/Users/nmmacmini/Wanderlust-native/work/dewey-engine")
from pathlib import Path
from shapely.geometry import Polygon,box
from tools.streets import build as b
from tools.streets.town import Map,buildings,lanes,network,join,pull_back,less
R="/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d"; S=Path("/Users/nmmacmini/Wanderlust-native/work/snap3/sources/streets/sm"); 
rules=b.merged(json.load(open(b.HERE/"rules.json")),json.load(open(S/"rules.json"))); ch=json.load(open(S/"changes.json"))
if "--unmoved" in sys.argv: ch.pop("roads",None)
src=json.load(open(S/"map.json")); t=Map(S/"map.osm",ch); t.place(src["box"],src.get("strip")); made=lanes(t,rules); mapped=buildings(t,rules,None)
houses=b.redrawn(mapped,json.load(open(S/"homes/drawn.json")),t.plane)
hole=join([Polygon([t.plane.metres(*p) for p in r]) for r in ch["holes"]]); cut=lambda some:[h for h in some if h["shape"].intersection(hole).area<h["shape"].area/2]
houses,mapped=cut(houses),cut(mapped); near=box(-1300,-1500,900,1500); f=lambda some:join([h["shape"] for h in some if h["shape"].intersects(near)])
now=f(houses); rows=network(t,made,rules,now)
for _ in range(4):
    if not pull_back(made,rows): break
    rows=network(t,made,rules,now)
was=network(t,made,rules,f(mapped))
try: b.lost(rows,was,houses); print("no lane loses its room")
except SystemExit as e: print(e)
old=json.loads(subprocess.run(["git","-C",R,"show","39816c4a:places/bixby/game/data/story/sm/network.json"],capture_output=True).stdout)["lanes"]
print(len(old),"->",len(rows),"lanes")
from scipy.spatial import cKDTree
def key(l,k):
    p=np.asarray(l["points"]).reshape(-1,k)[:,[0,-1]]; g=LineString(p); m=g.interpolate(.5,normalized=True); d=p[-1]-p[0]; d=d/max(np.hypot(*d),1e-6); return [m.x,m.y,3*d[0],3*d[1],50*("junction" in l)]
from shapely.geometry import LineString
T=cKDTree([key(l,2) for l in rows]); d,at=T.query([key(l,3) for l in old]); lost_=[a for a,e in zip(old,d) if e>4]
print("not found again:",[(a["id"],a["name"],a["points"][:3]) for a in lost_][:12])
for a,e,k in zip(old,d,at):
    c=rows[k]
    if e<=4 and a["swept"]>=2.2>c["swept"]: print("  since 39816c4a:",a["id"],"now",int(k),a["name"],a["swept"],"->",c["swept"],np.round(c["points"][len(c["points"])//2],0).tolist())
    if a["id"] in (206,407,422,424,458,502,693): print(a["id"],a["name"],"clear",a["clear"],"->",c["clear"],"swept",a["swept"],"->",c["swept"])
if "--ways" in sys.argv:
    for i in map(int,sys.argv[sys.argv.index("--ways")+1:]):
        r=rows[i]; g=LineString(r["points"]); h=min(houses,key=lambda h:h["shape"].distance(g)); print(i,r["name"],made["roads"][r["road"]].ways if "road" in r and r["road"] is not None else [made["roads"][rows[k]["road"]].ways for k in (r["from"],r["next"][0])],"nearest",h["id"],round(h["shape"].distance(g),2),"frame" if h["id"] in {n for n in t.ways if any(q in t.by for q in t.ways[n])} else "not in frame")
