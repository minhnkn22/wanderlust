"""Road surface between its kerbs: ground grid against the laser, and how level it lies across."""
import sys,json,numpy as np,rasterio
from scipy import ndimage as nd
from rasterio.warp import transform
d=np.load(sys.argv[1]);h=d["height"].astype(float);at=d["at"];s=float(d["step"])
g=json.load(open("ground.json"))["frame"];E,N=g["metres"];LO,LA=g["at"]
t=json.load(open("traced.json"))
def G(x,z): return nd.map_coordinates(h,[(z-at[1])/s,(x-at[0])/s],order=1,mode="nearest")
r=rasterio.open("laser.tif");a=r.read(1).astype(float);
if r.nodata is not None:a[a==r.nodata]=np.nan
def L(x,z):
    e,n=map(np.asarray,transform("EPSG:4326",r.crs,(LO+x/E).tolist(),(LA-z/N).tolist()))
    c,q=~r.transform*(e,n);c=np.clip(c.astype(int),0,a.shape[1]-1);q=np.clip(q.astype(int),0,a.shape[0]-1);return a[q,c]
rows=t["streets"] if isinstance(t,dict) and "streets" in t else t
for k,w in (("incline",7.5),("pch",13),("ocean_avenue",12)):
    for o in rows:
        if (o.get("key") if isinstance(o,dict) else None)!=k: continue
        p=np.array(o["line"],float);
        if abs(p[0][0]+118)<2: p=np.c_[(p[:,0]-LO)*E,-(p[:,1]-LA)*N]
        q=np.r_[0,np.cumsum(np.hypot(*np.diff(p[:,:2],axis=0).T))];u=np.arange(0,q[-1],2)
        x,z=np.interp(u,q,p[:,0]),np.interp(u,q,p[:,1]);dx,dz=np.gradient(x),np.gradient(z);l=np.hypot(dx,dz);nx,nz=-dz/l,dx/l
        v=np.linspace(-w,w,9);gr=np.array([G(x+nx*b,z+nz*b) for b in v]);la=np.array([L(x+nx*b,z+nz*b) for b in v])
        lean=np.ptp(gr,0);off=np.abs(gr-la)
        print(k,len(u)*2,"m  across max %.2f at %d m, over .3: %d m | off laser median %.2f p95 %.2f max %.2f"%(lean.max(),u[lean.argmax()],(lean>.3).sum()*2,np.nanmedian(off),np.nanpercentile(off,95),np.nanmax(off)))
