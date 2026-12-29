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
