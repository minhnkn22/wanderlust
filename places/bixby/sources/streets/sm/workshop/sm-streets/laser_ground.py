# laser_ground.py OUT.tif: bare ground beside the route from the points that the survey calls ground, every 2 m, holes where it saw none
from common import *
import rasterio
from rasterio.transform import from_origin
from scipy import ndimage
f=sorted(os.listdir(W+"laser")); X=[];
for n in f:
    d=np.load(W+"laser/"+n); k=d["kind"]==2; X.append(np.column_stack([d["x"][k],d["z"][k],d["y"][k]]))
P=np.concatenate(X); print(len(P),"ground points")
S=2.0; x0,z0,nx,nz=-660.0,-1420.0,660,1420
i=((P[:,0]-x0)/S).astype(int); j=((P[:,1]-z0)/S).astype(int); k=(i>=0)&(i<nx)&(j>=0)&(j<nz); c=j[k]*nx+i[k]; y=P[k,2]
o=np.lexsort((y,c)); c,y=c[o],y[o]; u,a,n=np.unique(c,return_index=True,return_counts=True)
g=np.full(nx*nz,np.nan); g[u]=y[a+n//2]; g=g.reshape(nz,nx)   # the middle one of each cell
from tools.measuring.ground import under
near=ndimage.binary_dilation(np.isfinite(g),iterations=1)
import shapely
cx,cz=np.meshgrid(x0+S*(np.arange(nx)+.5),z0+S*(np.arange(nz)+.5)); far=shapely.distance(WAY,shapely.points(cx,cz))
# cars, trees and houses leave holes: within 60 m of the way they are closed from their rim, however wide
in_=far<60; ind=ndimage.distance_transform_edt(~np.isfinite(g),return_distances=False,return_indices=True)
m=np.isfinite(g).astype(float); a=np.where(m>0,g,0); fill=None
for s in (1,2,4,8,16):
    w=ndimage.gaussian_filter(m,s); v=ndimage.gaussian_filter(a,s)/np.maximum(w,1e-9); ok=w>.05
    fill=np.where(ok,v,np.nan) if fill is None else np.where(np.isfinite(fill),fill,np.where(ok,v,np.nan))
out=np.where(in_,np.where(np.isfinite(g),g,fill),np.nan)
print("known %.2f of the strip"%np.isfinite(g[in_]).mean(),"left open",np.isnan(out[in_]).sum())
lon,lat=lonlat(x0,z0)
with rasterio.open(sys.argv[1],"w",driver="GTiff",width=nx,height=nz,count=1,dtype="float32",crs="EPSG:4326",nodata=float("nan"),transform=from_origin(lon,lat,S/pl.east,S/pl.north),compress="deflate",predictor=3,tiled=True) as d:
    d.write(np.round(out,2).astype("f4"),1); d.set_band_unit(1,"metre")
from scipy.ndimage import map_coordinates
for q in ("heights_before.npz","heights_new.npz"):
    h=np.load(W+q); e=map_coordinates(h["height"],[(cz-h["at"][1])/8,(cx-h["at"][0])/8],order=1)-g
    for r in (8,30,60): v=e[(far<r)&np.isfinite(g)]; print(q,"within",r,"m: median %.2f, 5/95 %.2f %.2f, worst %.1f"%(np.median(v),*np.percentile(v,(5,95)),abs(v).max()))
