import json,sys,numpy as np
from pathlib import Path
B=Path("/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby"); way=np.array(json.load(open(B/"tests/streets_route.json"))["at"]).reshape(-1,2)
print("bridge",np.hypot(*(way-[-167,-605.75]).T).argmin()*5)
p=way[2620//5]
for w in json.load(open(B/"game/data/story/sm_street/block.json"))["walls"]:
    m=(np.array(w[:2])+w[2:4])/2
    d=np.hypot(*(way-m).T)
    if 2500<d.argmin()*5<3410: print(d.argmin()*5,"off %.1f"%d.min(),"long %.1f"%np.hypot(w[2]-w[0],w[3]-w[1]),"high",w[4])
for leg in("","_olympic","_shore"):
  for c in json.load(open(B/("game/data/story/sm_street"+leg+"/block.json")))["cars"]:
    if np.hypot(c["at"][0]-14,c["at"][1]-70.3)<14: print(leg,c)
