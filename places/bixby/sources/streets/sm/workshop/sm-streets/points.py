# joins laser/ into build/sm/houses.npz for tools/houses/scattered.py
from common import *
f=sorted(os.listdir(W+"laser")); d=[np.load(W+"laser/"+n) for n in f]
o={k+"0":np.concatenate([q[k] for q in d]) for k in("x","z","y","kind","nth")}
n=len(o["x0"]); o["x0"]=o["x0"].astype("f8"); o["z0"]=o["z0"].astype("f8")
# classes that neither ground nor house: noise goes; twenty points a square metre are more than enough
print(len(f),"files",n,"points",dict(zip(*np.unique(o["kind0"],return_counts=True))))
rng=np.random.default_rng(0); keep=(o["nth0"]==1)|(o["kind0"]==2); keep&=rng.random(n)<min(1,float(sys.argv[1]) if len(sys.argv)>1 else 1)
np.savez(R+"build/sm/houses.npz",names=np.array(["https://s3-us-west-2.amazonaws.com/usgs-lidar-public/CA_LosAngeles_1_B23"]),**{k:v[keep] for k,v in o.items()}); print(keep.sum())
