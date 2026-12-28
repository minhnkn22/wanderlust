import json,numpy as np
from pathlib import Path
B=Path("/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby"); way=np.array(json.load(open(B/"tests/streets_route.json"))["at"]).reshape(-1,2)
for f in("houses_left.json",):
    H=json.load(open(f))["houses"]
    for h in H:
        at=np.array(h.get("at") or np.mean(h["ring"],0)); d=np.hypot(*(way-at).T)
        if d.min()<45 and (2770<d.argmin()*5<2830 or 3280<d.argmin()*5<3345): print(d.argmin()*5,"off %.0f"%d.min(),h["id"],h.get("style"),"ring" if "ring" in h else [np.round(p["box"],1).tolist()+[p.get("eave")] for p in h.get("parts",[])][:4],{k:v for k,v in h.items() if k in("use","seen","high","off")})
