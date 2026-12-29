import json,sys,numpy as np
from pathlib import Path
S=Path.cwd(); sys.path[:0]=[str(S),str(Path.home()/"Wanderlust-native/work/dewey-engine")]
from kerb import *
b=Beside(); way=np.array(json.load(open(S.parents[2]/"tests/streets_route.json"))["sea"]).reshape(-1,2)
for leg in("olympic","shore"):
    E=garden_walls(json.load(open(S/leg/"edges.json"))["edges"]); K=on_yards(E,b,json.load(open(S/leg/"street.json"))["rails"],json.load(open(S/leg/"street.json"))["buses"]); at=sorted(int(np.hypot(*(way-np.add(w["from"],w["to"])/2).T).argmin()*5) for w in K)
    print(leg,len(E),"->",len(K),round(sum(float(np.hypot(*np.subtract(w["to"],w["from"]))) for w in K)),"m at",sorted(set(a//50*50 for a in at)))
