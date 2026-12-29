# route.py: the line that whoever drives follows, every 5 m from Dewey Street to Berkeley Street, in the lane: tests/streets_route.json
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from common import *
from scipy.ndimage import gaussian_filter1d
exec(open(W+"stations.py").read().split("out={}")[0].split("for k,w in")[0]+"def lane"+open(W+"stations.py").read().split("def lane")[1].split("out={}")[0])
w=WAYS[0]
if np.hypot(w.coords[0][0]-430,w.coords[0][1]-1230)>=np.hypot(w.coords[-1][0]-430,w.coords[-1][1]-1230): w=w.reverse()
P=[]
for s in np.arange(95,w.length-4,5):
    a,b=w.interpolate(s),w.interpolate(s+4); d=np.array([b.x-a.x,b.y-a.y]); d/=np.hypot(*d); f,q,v=lane((a.x,a.y),d)
    P.append([q[0],q[2]] if f<9 else [a.x-d[1]*3,a.y+d[0]*3])
P=np.array(P); P=np.column_stack([gaussian_filter1d(P[:,k],2.0,mode="nearest") for k in (0,1)])
print(len(P),np.hypot(*np.diff(P,axis=0).T).sum())
json.dump({"about":"Every 5 m from Dewey Street to Berkeley Street in the right lane, x and z","step":5,"at":P.round(2).ravel().tolist()},open(R+"tests/streets_route.json","w"))
