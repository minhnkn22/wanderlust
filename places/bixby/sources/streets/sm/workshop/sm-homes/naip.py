import sys,os,json,numpy as np,urllib.request
sys.path.insert(0,os.path.expanduser("~/Wanderlust-native/work/sm-streets")); from common import *
import rasterio; from rasterio.vrt import WarpedVRT; from rasterio.warp import Resampling
from concurrent.futures import ThreadPoolExecutor
x0,z0,x1,z1=map(float,sys.argv[1:5]); st=.3; n,m=round((x1-x0)/st),round((z1-z0)/st); p,q=lonlat(x0,z0); r,s=lonlat(x1,z1)
tk=json.load(urllib.request.urlopen("https://planetarycomputer.microsoft.com/api/sas/v1/token/naip",timeout=30))["token"]
F={"2020":"m_3411861_sw_11_060_20200515","2022":"m_3411861_sw_11_060_20220511","2024":"m_3411861_sw_11_060_20240506"}
def one(y):
    with rasterio.Env(GDAL_DISABLE_READDIR_ON_OPEN="TRUE",GDAL_HTTP_USERAGENT="generic-client/1.0",GDAL_HTTP_MAX_RETRY=3):
        with rasterio.open("/vsicurl/https://naipeuwest.blob.core.windows.net/naip/v002/ca/%s/ca_060cm_%s/34118/%s.tif?"%(y,y,F[y])+tk) as src, WarpedVRT(src,crs="EPSG:4326",transform=rasterio.transform.from_bounds(p,s,r,q,n,m),width=n,height=m,resampling=Resampling.cubic) as v: return v.read()
with ThreadPoolExecutor(3) as e: a=list(e.map(one,F))
np.savez_compressed(sys.argv[5],at=[x0,z0],step=st,**dict(zip(["y"+k for k in F],a))); print([v.shape for v in a])
