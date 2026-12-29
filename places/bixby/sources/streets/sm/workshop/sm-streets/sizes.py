import json,zlib,numpy as np
d=json.load(open("trees.json")); t=np.frombuffer(zlib.decompress(open("trees.bin","rb").read()),"f4").reshape(-1,6); p=json.load(open("sm_plants.json"))["plants"]
for i,k in enumerate(d["kinds"]):
    r=t[t[:,4]==i]; q=r[:,3]/r[:,2]; s=p[k]
    if len(r): print(f"{k:10s} {len(r):4d} high",np.percentile(r[:,2],[5,25,50,75,95]).round(1),"broad/high",np.percentile(q,[5,25,50,75,95]).round(2),"made",s["height"],round(2*s["reach"]/s["height"],2),s.get("twig"),s.get("clear"))
