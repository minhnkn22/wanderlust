import json,subprocess,numpy as np,sys,shapely,os
from PIL import Image,ImageDraw
R="/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d"; B=R+"/places/bixby/"; rel="places/bixby/game/data/story/sm/network.json"
old=json.loads(subprocess.run(["git","-C",R,"show","39816c4a:"+rel],capture_output=True).stdout)["lanes"]
for name,p in (("snap2","../snap2/game/data/story/sm/network.json"),("now",B+"game/data/story/sm/network.json")):
    new=json.load(open(p))["lanes"]; assert len(old)==len(new); bad=[]
    for a,b in zip(old,new):
        assert a["id"]==b["id"]
        for k in("clear","swept"):
            if a.get(k) is not None and b.get(k) is not None and b[k]<a[k]-.05 and b[k]<2.2: bad.append((a["id"],a.get("name"),k,a[k],b[k],a["points"][:3]))
    print(name,len(bad)); [print("  ",x) for x in bad]
print({k:v for k,v in old[458].items() if k!="points"})
