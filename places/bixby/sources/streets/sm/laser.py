"""laser.tif: bare ground beside the route, every 2 m, from the points that the laser survey calls ground.

    python3 laser.py POINTS.npz laser.tif [ATUM]        # from this folder; ATUM is a checkout of Atum World

POINTS.npz has x0, z0, y0 and kind0 in the town's metres, as tools/measuring/lidar.py fetches them from CA_LosAngeles_1_B23 (USGS 3DEP, 2023, public domain) within 70 m of the route.
"""
import json
import sys

import numpy as np
import rasterio
import shapely
from rasterio.transform import from_origin
from scipy import ndimage

sys.path.insert(0, sys.argv[3] if len(sys.argv) > 3 else "../../../atum")
from tools.streets.town import Plane  # noqa: E402

LON, LAT = json.load(open("ground.json"))["frame"]["at"]
pl = Plane(LAT, LON)
WAY = shapely.union_all([shapely.LineString([pl.metres(*p) for p in r]) for r in json.load(open("map.json"))["strip"]["route"]])
with np.load(sys.argv[1]) as d: k = d["kind0"] == 2; P = np.column_stack([d["x0"][k], d["z0"][k], d["y0"][k]])
S=2.0; x0,z0,nx,nz=-660.0,-1420.0,660,1420
i=((P[:,0]-x0)/S).astype(int); j=((P[:,1]-z0)/S).astype(int); k=(i>=0)&(i<nx)&(j>=0)&(j<nz); c=j[k]*nx+i[k]; y=P[k,2]
o=np.lexsort((y,c)); c,y=c[o],y[o]; u,a,n=np.unique(c,return_index=True,return_counts=True)
g=np.full(nx*nz,np.nan); g[u]=y[a+n//2]; g=g.reshape(nz,nx)   # the middle one of each cell
cx,cz=np.meshgrid(x0+S*(np.arange(nx)+.5),z0+S*(np.arange(nz)+.5)); far=shapely.distance(WAY,shapely.points(cx,cz))
# cars, trees and houses leave holes: within 60 m of the way they are closed from their rim, however wide
in_=far<60
m=np.isfinite(g).astype(float); a=np.where(m>0,g,0); fill=None
for s in (1,2,4,8,16):
    w=ndimage.gaussian_filter(m,s); v=ndimage.gaussian_filter(a,s)/np.maximum(w,1e-9); ok=w>.05
    fill=np.where(ok,v,np.nan) if fill is None else np.where(np.isfinite(fill),fill,np.where(ok,v,np.nan))
out=np.where(in_,np.where(np.isfinite(g),g,fill),np.nan)
print("known %.2f of the strip"%np.isfinite(g[in_]).mean(),"left open",np.isnan(out[in_]).sum())
lon,lat=LON+x0/pl.east,LAT-z0/pl.north
with rasterio.open(sys.argv[2],"w",driver="GTiff",width=nx,height=nz,count=1,dtype="float32",crs="EPSG:4326",nodata=float("nan"),transform=from_origin(lon,lat,S/pl.east,S/pl.north),compress="deflate",predictor=3,tiled=True) as d:
    d.write(np.round(out,2).astype("f4"),1); d.set_band_unit(1,"metre")
