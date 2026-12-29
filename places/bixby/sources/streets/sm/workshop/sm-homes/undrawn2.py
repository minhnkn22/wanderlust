import json,sys,numpy as np,shapely,collections
from pathlib import Path
S=Path.cwd(); G=S.parents[2]/"game/data/story"; sys.path[:0]=[str(S),str(Path.home()/"Wanderlust-native/work/dewey-engine")]
from kerb import garden_walls
from tools.streets import gardens
k=gardens.Kinds(G/"sm")
way=np.array(json.load(open(S.parents[2]/"tests/streets_route.json"))["sea"]).reshape(-1,2)
for leg in("olympic","shore"):
    st=json.load(open(S/leg/"street.json")); print(leg,json.load(open(S/leg/"leg.json")).get("way")); rails=[(shapely.LineString(r["line"]),r["style"]) for r in st["rails"]]; print([ (s,round(l.length)) for l,s in rails],[k_ for k_ in st if st[k_]])
    E=garden_walls(json.load(open(S/leg/"edges.json"))["edges"]); runs=collections.defaultdict(list)
    for w in E: runs[w.get("run")].append(w)
    for r,ws in sorted(runs.items(),key=lambda q:np.hypot(*(way-np.array(q[1][0]["from"])).T).argmin()):
        L=shapely.union_all([shapely.LineString([w["from"],w["to"]]) for w in ws]); m=np.array([(np.add(w["from"],w["to"])/2) for w in ws]); d=np.hypot(*(way-m[0]).T); near=[(s,round(l.distance(L),1)) for l,s in rails if l.distance(L)<6]
        print(d.argmin()*5,"m; off %.1f"%d.min(),"run",r,len(ws),"pieces %.1f m"%L.length,"high",[w["high"] for w in ws][:5],"on",collections.Counter(k(*m.T).tolist()).most_common(3),near)
