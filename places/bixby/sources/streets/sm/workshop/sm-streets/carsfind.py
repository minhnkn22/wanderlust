from common import *
import numpy as np,shapely,json
from scipy import ndimage
P=np.load("pw/up.npy").astype("f8"); L=np.load("pw/lanes.npz"); road=L["road"]; at=L["at"]
# asphalt that the town draws; nearness to its edge
def onroad(x,z): i=np.rint(x-at[0]).astype(int).clip(0,road.shape[1]-1); j=np.rint(z-at[1]).astype(int).clip(0,road.shape[0]-1); return road[j,i]
edge=ndimage.distance_transform_edt(road)
def ed(x,z): i=np.rint(x-at[0]).astype(int).clip(0,road.shape[1]-1); j=np.rint(z-at[1]).astype(int).clip(0,road.shape[0]-1); return edge[j,i]
s=.25; x0,z0=P[:,0].min()-1,P[:,1].min()-1; W=int((P[:,0].max()-x0)/s)+4; H=int((P[:,1].max()-z0)/s)+4
i=((P[:,0]-x0)/s).astype(int); j=((P[:,1]-z0)/s).astype(int)
low=(P[:,2]<2.7); m=np.zeros((H,W),"u1"); m[j[low],i[low]]=1
top=np.zeros((H,W),"f4"); np.maximum.at(top,(j[low],i[low]),P[low,2])
m=ndimage.binary_closing(m,np.ones((3,3)),iterations=1); m=ndimage.binary_opening(m,np.ones((3,3)))
lab,n=ndimage.label(m); print(n); out=[]; why={}
for k,sl in enumerate(ndimage.find_objects(lab)):
    c=lab[sl]==k+1
    if c.sum()<50: continue
    jj,ii=np.nonzero(c); X=x0+(sl[1].start+ii+.5)*s; Z=z0+(sl[0].start+jj+.5)*s
    if not onroad(X,Z).mean()>.45: continue
    r=shapely.MultiPoint(np.c_[X,Z]).minimum_rotated_rectangle
    q=np.array(r.exterior.coords); a,b=q[1]-q[0],q[2]-q[1]; la,lb=np.hypot(*a)+s,np.hypot(*b)+s
    if la<lb: a,la,lb=b,lb,la
    d=a/np.hypot(*a); mid=q[:4].mean(0); hh=np.percentile(top[sl][c][top[sl][c]>0],95); fill=c.sum()*s*s/(la*lb)
    out.append([*mid,*d,la,lb,hh,fill,ed(np.array([mid[0]]),np.array([mid[1]]))[0],WAY.distance(shapely.Point(mid))])
o=np.array(out); np.save("pw/lumps.npy",o); print(len(o)); print("long",np.histogram(o[:,4],[0,3,3.8,4.4,5,5.6,6.5,8,10,12,15,30,90])); print("wide",np.histogram(o[:,5],[0,1.4,1.7,2,2.3,2.6,3,4,9]))
c=(o[:,4]>3.4)&(o[:,4]<6.8)&(o[:,5]>1.4)&(o[:,5]<2.7)&(o[:,6]>1.1)&(o[:,7]>.6); print("car like",c.sum()); print("to edge",np.histogram(o[c,8],[0,1,2,3,4,5,6,8,20])); print("way",np.histogram(o[c,9],[0,2,4,6,8,10,15,20,30]))
print("row like",((o[:,4]>=6.8)&(o[:,5]<2.8)).sum())
