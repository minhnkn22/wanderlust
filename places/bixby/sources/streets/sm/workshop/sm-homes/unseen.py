# unseen.py: every garden wall that stops somebody (block.json) against the walls that are drawn (records.bin)
import json,numpy as np,shapely
from pathlib import Path
G=Path.cwd().parents[2]/"game/data/story"
for leg in("","_olympic","_shore"):
    W=json.load(open(G/("sm_street"+leg)/"block.json"))["walls"]; R=np.frombuffer((G/("sm_houses"+leg)/"records.bin").read_bytes(),"<f4").reshape(-1,20); T=shapely.STRtree(shapely.points(R[:,[3,11]].astype(float))); n=0
    for w in W:
        l=shapely.LineString([w[:2],w[2:4]]); k=T.query(l.buffer(.25),predicate="intersects"); n+=not any(abs(R[i,16]-l.length)<.05 for i in k)
    print(leg or "first",len(W),"walls,",n,"not drawn")
