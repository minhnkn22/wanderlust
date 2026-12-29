# stations.py: places in the lanes along the route every 250 m, with where they look: tests/streets_views.json
from common import *
net=json.load(open(R+"game/data/story/sm/network.json"))
L=[np.array(l["points"]).reshape(-1,3) for l in net["lanes"]]
for k,w in enumerate(WAYS): print(k,w.length,np.round(w.coords[0]),np.round(w.coords[-1]))
def lane(p,d):
    best=None
    for l in L:
        a,b=l[:-1],l[1:]; v=b-a; n=np.hypot(v[:,0],v[:,2]); t=np.clip(((p[0]-a[:,0])*v[:,0]+(p[1]-a[:,2])*v[:,2])/np.maximum(n*n,1e-9),0,1)
        q=a+v*t[:,None]; far=np.hypot(q[:,0]-p[0],q[:,2]-p[1]); far=far+np.where((v[:,0]*d[0]+v[:,2]*d[1])/np.maximum(n,1e-6)>.7,0,99)
        i=far.argmin()
        if best is None or far[i]<best[0]: best=(far[i],q[i],v[i]/max(n[i],1e-9))
    return best
out={}
w=WAYS[0]
fwd=np.hypot(w.coords[0][0]-430,w.coords[0][1]-1230)<np.hypot(w.coords[-1][0]-430,w.coords[-1][1]-1230)
if not fwd: w=w.reverse()
for s in range(0,int(w.length),250):
    s=max(s,95); a,b=w.interpolate(s),w.interpolate(s+4); d=np.array([b.x-a.x,b.y-a.y]); d/=np.hypot(*d)
    f,q,v=lane((a.x,a.y),d); print(s,round(f,1),q.round(1),v.round(2)); out["%04d"%s]=[*[round(float(x),2) for x in q],round(float(v[0]),4),round(float(v[2]),4)]
json.dump(out,open(R+"tests/streets_views.json","w"),indent=0)
