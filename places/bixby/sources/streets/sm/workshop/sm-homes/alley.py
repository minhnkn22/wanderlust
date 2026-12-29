import sys,json,numpy as np,shapely
sys.path.insert(0,"/Users/nmmacmini/Wanderlust-native/work/dewey-engine")
from pathlib import Path
from shapely.geometry import Polygon,LineString,Point
from shapely import affinity
from tools.streets.build import merged,HERE
from tools.streets.town import Map,buildings
S=Path("/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/sources/streets/sm")
ch=json.load(open(S/"changes.json")); t=Map(S/"map.osm",ch); s=json.load(open(S/"map.json")); t.place(s["box"],s.get("strip"))
old={b["id"]:b["shape"] for b in buildings(t,merged(json.load(open(HERE/"rules.json")),json.load(open(S/"rules.json"))))}
way=np.array(json.load(open(S/"../../../tests/streets_route.json"))["at"]).reshape(-1,2)[:513]; line=LineString(way)
d=json.load(open(S/"homes/drawn.json")); hs=[Polygon([t.plane.metres(*p) for p in h["rings"][0]]).buffer(0) for h in d["houses"]]
ids=list(old); T=shapely.STRtree([old[i] for i in ids]); off=[]
for h in hs:
    k=max(T.query(h),key=lambda k:old[ids[k]].intersection(h).area,default=None)
    if k is None: continue
    o=old[ids[k]]
    if o.intersection(h).area/o.union(h).area>.6: off.append((line.project(h.centroid),h.centroid.x-o.centroid.x,h.centroid.y-o.centroid.y))
off=np.array(off)
for a in range(0,2560,427):
    q=off[(off[:,0]>=a)&(off[:,0]<a+427)]; print("houses",a,len(q),np.median(q[:,1:],0).round(2),"spread",np.percentile(q[:,1:],[10,90],0).round(1).tolist())
walls=shapely.STRtree(hs)
rest=[affinity.translate(o,.73,.81) for i,o in old.items() if o.distance(line)<250 and not any(hs[k].intersects(o) for k in walls.query(o))]
al=hs+rest; A=shapely.STRtree(al)
for w,nodes in t.ways.items():
    tg=t.tags.get(w,{})
    if tg.get("highway") not in("service","residential","tertiary","secondary","unclassified","primary"): continue
    p=[t.at[n] for n in nodes if n in t.at]
    if len(p)<2: continue
    l=LineString(p)
    if l.distance(line)>120 or l.length<40: continue
    g=[]
    for m in np.arange(5,l.length-5,2):
        a,b=np.array(l.interpolate(m-1).coords[0]),np.array(l.interpolate(m+1).coords[0]); u=(b-a)/np.hypot(*(b-a)); n=np.array([-u[1],u[0]]); c=(a+b)/2; f=[]
        for sgn in(1,-1):
            ray=LineString([c-sgn*n*1.5,c+sgn*n*9]); q=[al[k].intersection(ray).distance(Point(c-sgn*n*1.5))-1.5 for k in A.query(ray) if al[k].intersects(ray)]
            f.append(min(q) if q else np.nan)
        g.append(f)
    g=np.array(g)
    if (~np.isnan(g)).sum(0).min()<5: continue
    L,Rr=np.nanpercentile(g[:,0],8),np.nanpercentile(g[:,1],8)
    print(w,tg.get("name","-")[:24],tg.get("highway"),tg.get("service",""),round(l.length),"left/right free",round(L,1),round(Rr,1),"should move",(n*(L-Rr)/2).round(2),"along n",round(n@np.array([.73,.81]),2), "at", round(line.project(l.centroid)))
