# across.py SM_FOLDER: where the middle of the way, and a metre to both sides of it, is no asphalt
import json,sys,numpy as np
from pathlib import Path
sys.path.insert(0,str(Path.home()/"Wanderlust-native/work/dewey-engine"))
from tools.streets import gardens
B=Path("/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby"); r=json.load(open(B/"tests/streets_route.json"))
k=gardens.Kinds(Path(sys.argv[1]))
for key in r:
    if key not in("at","sea"): continue
    w=np.array(r[key]).reshape(-1,2); s=np.arange(0,(len(w)-1)*5,.25); p=np.stack([np.interp(s/5,np.arange(len(w)),w[:,i]) for i in (0,1)],-1); d=np.gradient(p,axis=0); d/=np.hypot(*d.T)[:,None]; n=np.stack([-d[:,1],d[:,0]],-1)
    bad=np.zeros(len(s),bool)
    for o in (-1,0,1):
        f=k(*(p+n*o).T); bad|=np.isin(f,["pavement","kerb","ground","grass","path","sand"])
    i=np.flatnonzero(bad); runs=np.split(i,np.flatnonzero(np.diff(i)>8)+1) if len(i) else []
    print(key,[(float(s[q[0]]),float(s[q[-1]]),np.round(p[q[0]],1).tolist()) for q in runs])
