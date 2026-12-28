from common import *
import glob,shapely
from scipy import ndimage
from scipy.spatial import cKDTree
# every cross-arm within 85 m of the way: lumps 9 to 24 m up, 1.6 to 4.5 m long, thin, few echoes round them
near=shapely.buffer(WAY,85); shapely.prepare(near); out=[]
for f in sorted(glob.glob("laser/*.npz")):
    z=np.load(f); x,Z,y,k=z["x"].astype("f8"),z["z"].astype("f8"),z["y"],z["kind"]
    x0,z0=x.min(),Z.min(); c=2.; nx,nz=int((x.max()-x0)/c)+1,int((Z.max()-z0)/c)+1
    g=np.full((nx,nz),np.nan); q=k==2; i,j=((x[q]-x0)/c).astype(int),((Z[q]-z0)/c).astype(int)
    s=np.bincount(i*nz+j,y[q],nx*nz); n=np.bincount(i*nz+j,minlength=nx*nz); g=np.where(n>0,s/np.maximum(n,1),np.nan).reshape(nx,nz)
    ix=ndimage.distance_transform_edt(np.isnan(g),return_distances=False,return_indices=True); g=g[tuple(ix)]
    q=k==1; X,Y,H=x[q],Z[q],y[q]-g[((x[q]-x0)/c).astype(int),((Z[q]-z0)/c).astype(int)]
    w=(H>9)&(H<26); X,Y,H=X[w],Y[w],H[w]
    if len(X)<9: continue
    a,b=((X-x0)/.35).astype(int),((Y-z0)/.35).astype(int); G=np.zeros((a.max()+1,b.max()+1),bool); G[a,b]=1
    lb,_=ndimage.label(G,np.ones((3,3))); lab=lb[a,b]-1; cnt=np.bincount(lab); od=np.argsort(lab,kind="stable"); at=np.r_[0,np.cumsum(cnt)]; t=cKDTree(np.c_[X,Y])
    for m in np.flatnonzero((cnt>=14)&(cnt<400)):
        v=od[at[m]:at[m+1]]; p=np.c_[X[v],Y[v]]; o=p.mean(0)
        if not near.contains(shapely.Point(o)): continue
        d=p-o; u=np.linalg.svd(d,full_matrices=False)[2][0]; l=d@u; e=abs(d@[-u[1],u[0]]); L=np.percentile(l,98)-np.percentile(l,2)
        if not 1.5<L<5.2 or np.percentile(e,80)>.42: continue
        far=len(t.query_ball_point(o,4.))-len(v)
        out.append([*o,*u,L,np.percentile(H[v],97),np.percentile(H[v],10),len(v),far,WAY.distance(shapely.Point(o))])
o=np.array(out); o=o[o[:,8]<1.2*o[:,7]]; np.save("pw/arms.npy",o); print(len(o))
for r in o[np.argsort(o[:,0])]: print("%4d %5d dir %.2f %.2f long %.1f h %.1f..%.1f n%d/%d way %.0f"%(*r[:5],r[6],r[5],*r[7:]))
