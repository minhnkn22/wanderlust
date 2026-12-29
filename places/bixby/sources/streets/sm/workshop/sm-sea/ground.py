# ground.py OUT.tif: bare ground within 60 m of the way, every 2 m, square by square; with what the first leg already has
from common import *
import rasterio, shapely
from rasterio.transform import from_origin
from scipy import ndimage
S=2.0; x0,z0,nx,nz=-5120.0,-1440.0,2900,1440
g=np.full((nz,nx),np.nan,"f4"); n64=64
for f in sorted(os.listdir(W+"laser")):
    i,j=map(int,f[:-4].split("_")); d=np.load(W+"laser/"+f); k=d["kind"]==2
    x=d["x"][k]//200; z=d["z"][k]//200; y=d["y"][k]; ok=(x>=0)&(x<64)&(z>=0)&(z<64); c=z[ok].astype(int)*64+x[ok]; y=y[ok]; o=np.lexsort((y,c)); c,y=c[o],y[o]; u,a,n=np.unique(c,return_index=True,return_counts=True)
    t=np.full(64*64,np.nan,"f4"); t[u]=y[a+n//2]/100.; X=int((i*128-x0)//2); Z=int((j*128-z0)//2)
    if X<0 or Z<0 or X+64>nx or Z+64>nz: print("outside",f); continue
    g[Z:Z+64,X:X+64]=t.reshape(64,64)
cx,cz=np.meshgrid(x0+S*(np.arange(nx)+.5),z0+S*(np.arange(nz)+.5)); near=ndimage.binary_dilation(np.isfinite(g),iterations=20); far=np.full(g.shape,999.); far[near]=shapely.distance(WAY,shapely.points(cx[near],cz[near]))
in_=far<60; m=np.isfinite(g).astype("f4"); a=np.where(m>0,g,0); fill=np.full(g.shape,np.nan,"f4")
for s in (1,2,4,8,16):
    w=ndimage.gaussian_filter(m,s); v=ndimage.gaussian_filter(a,s)/np.maximum(w,1e-9); ok=(w>.05)&~np.isfinite(fill); fill[ok]=v[ok]
out=np.where(in_,np.where(np.isfinite(g),g,fill),np.nan)
print("known %.2f"%np.isfinite(g[in_]).mean(),"open",int(np.isnan(out[in_]).sum()))
with rasterio.open(R+"sources/streets/sm/laser.tif") as q: old=q.read(1)      # its first cell lies at -660, -1420
X,Z=int((-660-x0)/2),int((-1420-z0)/2); part=out[Z:Z+old.shape[0],X:X+old.shape[1]]; both=np.isfinite(part)&np.isfinite(old); print("where both know it: median %.2f, 95 %% within %.2f"%(np.median(part[both]-old[both]),np.percentile(abs(part[both]-old[both]),95)))
part[:]=np.where(np.isfinite(old),old,part)
lon,lat=lonlat(x0,z0)
with rasterio.open(sys.argv[1],"w",driver="GTiff",width=nx,height=nz,count=1,dtype="float32",crs="EPSG:4326",nodata=float("nan"),transform=from_origin(lon,lat,S/pl.east,S/pl.north),compress="deflate",predictor=3,tiled=True) as d: d.write(np.round(out,2).astype("f4"),1); d.set_band_unit(1,"metre")
print(os.path.getsize(sys.argv[1])//1000,"KB")
