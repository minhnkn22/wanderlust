# moved.py A B: what between two metres of the way stands elsewhere than at f4cf8513: trees, posts, parked cars, within 40 m
import sys,json,zlib,subprocess,numpy as np
from scipy.spatial import cKDTree
R="/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d"; G="places/bixby/game/data/story/"
def old(f): return subprocess.run(["git","-C",R,"show","f4cf8513:"+G+f],capture_output=True).stdout
new=lambda f:open(R+"/"+G+f,"rb").read()
way=np.array(json.load(open(R+"/places/bixby/tests/streets_route.json"))["at"]).reshape(-1,2); T=cKDTree(way); A,B=map(int,sys.argv[1:3])
def trees(r):
    s=json.loads(r("sm_plants/trees.json")); t=np.frombuffer(zlib.decompress(r("sm_plants/trees.bin"),15),"<f4").reshape(-1,6)[:s["trees"]-s["beds"]]; return t[:,:2]
def cars(r): return np.array([c["at"][:2] if "at" in c else c["foot"][:2] for l in ("sm_street","sm_street_olympic","sm_street_shore") for c in json.loads(r(l+"/block.json"))["cars"]])
for name,f in (("trees",trees),("cars",cars)):
    try: a,b=f(old),f(new)
    except Exception as e: print(name,repr(e)); continue
    for x,y,w in ((a,b,"gone or moved"),(b,a,"come or moved")):
        d,_=cKDTree(y).query(x); q=x[d>.02]; dd=d[d>.02]; e,k=T.query(q) if len(q) else ([],[])
        print(name,len(x),w,len(q),"here:",[(k_*5,p.round(1).tolist(),round(float(v),1)) for p,v,e_,k_ in zip(q,dd,e,k) if e_<40 and A<=k_*5<B])
