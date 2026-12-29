from common import *
from scipy import ndimage as nd
# name: s on the way there from, to; the line is smoothed and goes on a little at both ends
CUT={"23rd":(168,932),"ocean":(950,1606),"28th":(1636,2352),"stewart":(2360,3150),"nebraska":(3190,3478)}
def ref(name):
    a,b=CUT[name]; L=WAYS[0]; s=np.arange(a,b+.1,1.0); p=np.array([L.interpolate(v).coords[0] for v in s])
    q=np.stack([nd.gaussian_filter1d(p[:,k],8,mode="nearest") for k in(0,1)],-1); q[0]=p[0]; q[-1]=p[-1]
    q=np.stack([nd.gaussian_filter1d(q[:,k],4,mode="nearest") for k in(0,1)],-1)
    f=lambda u,v:u+(u-v)/np.linalg.norm(u-v)*20
    q=np.r_[[f(q[0],q[12])],q[2:-2:3],[f(q[-1],q[-13])]]
    return LineString(q)
if __name__=="__main__":
    d={n:ref(n) for n in CUT}; json.dump({n:[list(map(lambda v:round(v,2),p)) for p in l.coords] for n,l in d.items()},open("refs.json","w"))
    print({n:round(l.length) for n,l in d.items()})
    for n in d: json.dump(json.load(open("refs.json"))[n],open("ref_%s.json"%n,"w"))
