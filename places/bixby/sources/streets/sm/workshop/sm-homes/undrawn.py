import json,sys,numpy as np,shapely
from pathlib import Path
S=Path.cwd(); G=S.parents[2]/"game/data/story"; sys.path[:0]=[str(S),str(Path.home()/"Wanderlust-native/work/dewey-engine")]
from kerb import garden_walls
way=np.concatenate([np.array(json.load(open(S.parents[2]/"tests/streets_route.json"))[k]).reshape(-1,2) for k in("at","sea")])
for leg,par in(("","sm_houses"),("olympic","sm_houses_olympic"),("shore","sm_houses_shore")):
    E=garden_walls(json.load(open(S/leg/"edges.json"))["edges"]); d=json.load(open(G/par/"index.json")); R=np.frombuffer((G/par/"records.bin").read_bytes(),"<f4").reshape(-1,20)
    P=R[:,[3,11]].astype(float); T=shapely.STRtree(shapely.points(P)); n=0; far=[]
    for w in E:
        l=shapely.LineString([w["from"],w["to"]]); k=T.query(l.buffer(.25),predicate="intersects"); long=l.length
        # a record as long as the wall and on it
        ok=any(abs(R[i,16]-long)<.05 and l.distance(shapely.Point(P[i]))<.2 for i in k)
        n+=not ok
        if not ok: far.append((round(float(np.hypot(*(way-np.array(l.centroid.coords[0])).T).min()),1),w["high"],round(long,1)))
    print(par,len(E),"walls",n,"not drawn",sorted(far)[:6])
