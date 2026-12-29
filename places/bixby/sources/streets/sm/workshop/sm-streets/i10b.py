from common import *
import glob
r=[]
for f in glob.glob("laser/*.npz"):
    z=np.load(f); x,Z=z["x"],z["z"]
    if x.min()<-20 and x.max()>-300 and Z.min()<-520 and Z.max()>-690:
        q=(x>-300)&(x<-20)&(Z<-520)&(Z>-690); r.append(np.c_[x,z["y"],Z,z["kind"],z["nth"]][q])
P=np.vstack(r).astype("f8"); print(P.shape, P.min(0),P.max(0), np.unique(P[:,3],return_counts=True))
np.save("pw/i10.npy",P[(P[:,0]>-300)&(P[:,0]<-20)&(P[:,2]>-690)&(P[:,2]<-520)])
# frame: s along freeway from west to east?? axis from the two ways
a,b=np.array([-179,-592.]),np.array([-140,-604.]); a2,b2=np.array([-194,-607.]),np.array([-155,-620.])
d=(b-a)/np.hypot(*(b-a)); n=np.array([-d[1],d[0]]); m=(a+b+a2+b2)/4; print("mid",m,"dir",d)
s=(P[:,[0,2]]-m)@d; o=(P[:,[0,2]]-m)@n; K=P[:,3]; y=P[:,1]
road=lambda k:None
print("cross-section, mean height by kind at s -40, -15, 0, 15, 40")
for c in (-60,-30,-15,0,15,30,60):
    q=abs(s-c)<2.5
    print("s",c)
    line=[]
    for u in np.arange(-26,27,1.):
        w=q&(abs(o-u)<.5); v=y[w]
        line.append("%d:%s"%(u,"/".join("%.1f"%t for t in np.percentile(v,(3,50,97)))+"k%d"%np.bincount(K[w].astype(int)).argmax() if len(v)>2 else "-"))
    print("  ".join(line))
