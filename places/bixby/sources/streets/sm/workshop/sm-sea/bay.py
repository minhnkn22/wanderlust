# bay.py: the seabed and beach, 8 m cells, NAVD88, into bay.npz
from common import *
import rasterio,urllib.request,re
from rasterio.vrt import WarpedVRT
from rasterio.windows import from_bounds
os.environ.update(GDAL_DISABLE_READDIR_ON_OPEN="EMPTY_DIR",CPL_VSIL_CURL_ALLOWED_EXTENSIONS=".tif,.vrt",GDAL_HTTP_USERAGENT="generic-client/1.0")

U="/vsicurl/https://noaa-nos-coastal-lidar-pds.s3.amazonaws.com/dem/CA_Southern_CoNED_DEM_2016_8658/CA_Southern_CoNED_DEM_2016_m8658_EPSG-26911.vrt"
from rasterio.transform import from_origin
from rasterio.enums import Resampling
x0,z0,w,d,step=-6400.,-1700.,5120.,5120.,8.
nx,nz=int(w/step),int(d/step); lon,lat=lonlat(x0,z0)
with rasterio.open(U) as src, WarpedVRT(src,crs="EPSG:4326",transform=from_origin(lon,lat,step/pl.east,step/pl.north),width=nx,height=nz,resampling=Resampling.average) as v: h=v.read(1,masked=True).filled(np.nan)
np.savez_compressed(W+"bay.npz",h=h.astype("f4"),at=[x0+step/2,z0+step/2],step=step); print(h.shape,np.nanmin(h),np.nanmax(h),np.isnan(h).mean())
