# hills.py: 1" elevation round the bay, 60 m cells -> hills.npz (heights by metres x east, z south of the town's zero)
from common import *
import rasterio
from rasterio.vrt import WarpedVRT
from rasterio.transform import from_origin
from rasterio.enums import Resampling
os.environ.update(GDAL_DISABLE_READDIR_ON_OPEN="EMPTY_DIR",CPL_VSIL_CURL_ALLOWED_EXTENSIONS=".tif",GDAL_HTTP_USERAGENT="generic-client/1.0")
x0,z0,w,d,step=-49000.,-26000.,76000.,64000.,80.
nx,nz=int(w/step),int(d/step); lon,lat=lonlat(x0,z0); out=np.full((nz,nx),np.nan,"f4")
for t in ("n35w119","n34w119","n35w120"):
    with rasterio.open(f"/vsicurl/https://prd-tnm.s3.amazonaws.com/StagedProducts/Elevation/1/TIFF/current/{t}/USGS_1_{t}.tif") as src, WarpedVRT(src,crs="EPSG:4326",transform=from_origin(lon,lat,step/pl.east,step/pl.north),width=nx,height=nz,resampling=Resampling.average) as v: h=v.read(1,masked=True).filled(np.nan); out=np.where(np.isfinite(out),out,h); print(t,np.nanmax(h),np.isfinite(out).mean(),flush=True)
np.savez_compressed(W+"hills.npz",h=out,at=[x0+step/2,z0+step/2],step=step)
