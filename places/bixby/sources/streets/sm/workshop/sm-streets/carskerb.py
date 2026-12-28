# cars along the kerb: the lane beside it pulled straight, and in it what is as high and as wide as a car
from common import *
import numpy as np,shapely
from scipy import ndimage
from scipy.spatial import cKDTree
P=np.load("pw/up.npy").astype("f8"); P=P[P[:,2]<2.7]; L=np.load("pw/lanes.npz"); road=L["road"]; at=L["at"]
edge=np.where(road,ndimage.distance_transform_edt(road),-ndimage.distance_transform_edt(~road))
i=np.rint(P[:,0]-at[0]).astype(int).clip(0,road.shape[1]-1); j=np.rint(P[:,1]-at[1]).astype(int).clip(0,road.shape[0]-1); e=edge[j,i]
Q=P[(e>-.6)&(e<3.9)]; print(len(Q)); out=[]; F=3
for nw,way in enumerate(WAYS):
    if nw: way=way.difference(WAYS[0].buffer(14)); 
    for line in getattr(way,"geoms",[way]):
        if line.length<20: continue
        ss=np.arange(0,line.length,1.0); c=np.array([line.interpolate(s).coords[0] for s in ss]); t=np.gradient(c,axis=0); t=ndimage.uniform_filter1d(t,9,axis=0,mode="nearest"); t/=np.hypot(*t.T)[:,None]
        d,k=cKDTree(c).query(Q[:,:2]); ok=d<17; v=Q[ok]; k=k[ok]; off=v[:,:2]-c[k]; s=ss[k]+(off*t[k]).sum(1); o=t[k][:,0]*off[:,1]-t[k][:,1]*off[:,0]
        n=int(line.length*F)+6; w=17*F*2; g=np.zeros((w,n),"f4"); a=((o+17)*F).astype(int).clip(0,w-1); b=(s*F).astype(int).clip(0,n-1); np.maximum.at(g,(a,b),v[:,2])
        m=ndimage.binary_closing(np.pad(g>0,4),np.ones((3,3)))[4:-4,4:-4]
        full=ndimage.uniform_filter(m.astype("f4"),(5,11)); lab,N=ndimage.label(ndimage.binary_opening(m,np.ones((3,4))))
        for q,sl in enumerate(ndimage.find_objects(lab)):
            z=lab[sl]==q+1
            if z.sum()<26: continue
            h=g[sl][z]; h=h[h>0]
            if len(h)<12: continue
            rows=np.nonzero(z.sum(1)>=.3*z.shape[1])[0]
            if not len(rows): continue
            wide=(rows[-1]-rows[0]+1)/F; long=z.shape[1]/F; top=np.percentile(h,92); fill=z.sum()/z.size
            mid_o=(sl[0].start+(rows[0]+rows[-1]+1)/2)/F-17; s0=sl[1].start/F
            if not(1.2<=wide<=2.7 and 1.1<top<2.6 and long>=2.6 and long<60 and fill>.5): continue
            m_=max(1,round((long+.4)/5.5)) if long>6.6 else 1; one=long/m_
            if one<3.0 : continue
            for u in range(m_):
                s1=s0+(u+.5)*one; p=np.array(line.interpolate(s1).coords[0]); tt=t[min(int(s1),len(t)-1)]; x=p+mid_o*np.array([-tt[1],tt[0]])
                out.append([*x,np.arctan2(tt[0],-tt[1]),min(max(one-(.5 if m_>1 else 0),3.9),6.2),wide,top,1,abs(mid_o),s1,1 if mid_o>0 else -1,nw])
o=np.array(out); keep=[]
for i in range(len(o)):
    if all(np.hypot(*(o[i,:2]-o[k,:2]))>3.5 for k in keep) and not(abs(o[i,0]-436.6)<77 and abs(o[i,1]-1229.86)<77): keep.append(i)
o=o[keep]; print("cars",len(o),"tops",np.histogram(o[:,5],[1,1.3,1.5,1.7,1.9,2.1,2.4,2.7])[0]); np.save("pw/cars.npy",o)
