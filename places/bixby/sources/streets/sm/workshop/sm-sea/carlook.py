import sys; from common import *; from points import around
sys.path.insert(0,E); from tools.measuring import canopy; from PIL import Image
# pulled straight: heights .5-2.7 over the ground beside WAY from s0 to s1, 6 px a metre, +-20 m
s0,s1=float(sys.argv[1]),float(sys.argv[2]); F=6; ss=np.arange(s0,s1,1.); c=np.array([WAY.interpolate(s).coords[0] for s in ss]); t=np.gradient(c,axis=0); t/=np.hypot(*t.T)[:,None]
P,K=around(*(c.min(0)-22),*(c.max(0)+22)); g=P[K==2]; at=tuple(c.min(0)-24); n=(int(np.ptp(c[:,1])+50),int(np.ptp(c[:,0])+50))
low=canopy.surface(g[:,0],g[:,1],g[:,2],at,1.0,n); a=((P[:,0]-at[0]).round().astype(int).clip(0,n[1]-1),(P[:,1]-at[1]).round().astype(int).clip(0,n[0]-1)); h=P[:,2]-low[a[1],a[0]]
q=(K!=7)&(h>.45)&(h<2.7); from scipy.spatial import cKDTree; d,k=cKDTree(c).query(P[q][:,:2]); v=P[q][d<20]; hh=h[q][d<20]; k=k[d<20]; off=v[:,:2]-c[k]; s=ss[k]-s0+(off*t[k]).sum(1); o=t[k][:,0]*off[:,1]-t[k][:,1]*off[:,0]
I=np.zeros((40*F,int(s1-s0)*F,3),'u1'); y=((o+20)*F).astype(int).clip(0,40*F-1); x=(s*F).astype(int).clip(0,I.shape[1]-1); I[y,x]=np.c_[255*np.clip(hh/2.7,0,1),255*(hh<1.9),0*hh+90]
Image.fromarray(I).save(sys.argv[3])
