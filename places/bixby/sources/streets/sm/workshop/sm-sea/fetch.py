# fetch.py KIND STEP FAR: photographs of the sections beside the route, one webp each, kept
import sys,os,time
from concurrent.futures import ThreadPoolExecutor
from common import *
import rasterio
from rasterio.warp import reproject,Resampling
from PIL import Image
kind,step,far=sys.argv[1],float(sys.argv[2]),float(sys.argv[3]); out=W+"photo/%s"%kind; os.makedirs(out,exist_ok=True)
N="https://noaa-eri-pds.s3.amazonaws.com/2025_California_Fires/20250128a_RGB/20250128aC%s.tif"
SRC={"noaa":[N%(a+b) for a in ("1183044w","1183000w","1182915w","1182830w","1182745w") for b in ("340130n","340215n")]}
def token():
    import urllib.request
    return json.load(urllib.request.urlopen("https://planetarycomputer.microsoft.com/api/sas/v1/token/naip",timeout=30))["token"]
if kind.startswith("naip"):
    y=kind[4:]; f={"2022":["m_3411861_sw_11_060_20220511","m_3411860_se_11_060_20220511"],"2024":["m_3411861_sw_11_060_20240506","m_3411860_se_11_060_20240506"]}[y]
    t_=token(); SRC[kind]=["https://naipeuwest.blob.core.windows.net/naip/v002/ca/%s/ca_060cm_%s/34118/%s.tif?"%(y,y,g)+t_ for g in f]
n=round(64/step)
def one(t):
    d,i,j=t; name="%s/%d_%d.webp"%(out,i,j)
    if os.path.exists(name): return 0
    a,b=lonlat(i*64,j*64); c,e=lonlat(i*64+64,j*64+64)
    tr=rasterio.transform.from_bounds(a,e,c,b,n,n); got=np.zeros((3,n,n),"u1")
    with rasterio.Env(GDAL_DISABLE_READDIR_ON_OPEN="TRUE",GDAL_HTTP_USERAGENT="generic-client/1.0",GDAL_HTTP_MAX_RETRY=3,GDAL_CACHEMAX=64,VSI_CACHE=False):
        for u in SRC[kind]:
            with rasterio.open("/vsicurl/"+u,**({"OVERVIEW_LEVEL":0} if kind=="noaa" and step>.13 else {})) as s:
                part=np.zeros_like(got)
                from rasterio.vrt import WarpedVRT
                with WarpedVRT(s,crs="EPSG:4326",transform=tr,width=n,height=n,resampling=Resampling.cubic if s.res[0]>1e-6*6 or not s.crs.is_geographic else Resampling.average) as v: part=v.read([1,2,3])
                k=part.max(0)>8; m=k&(got.max(0)<=8); got[:,m]=part[:,m]
            if (got.max(0)>8).all(): break
    if (got.max(0)>8).mean()<.02: return 0
    Image.fromarray(got.transpose(1,2,0)).save(name,quality=88); return 1
ts=tiles(far); t0=time.time(); k=0
with ThreadPoolExecutor(16) as p:
    for r in p.map(lambda t: one(t) if time.time()-t0<float(os.environ.get("MOST","75")) else -1,ts): k+=r==1
print(kind,"fetched",k,"have",len(os.listdir(out)),"of",len(ts),"%.0f s"%(time.time()-t0))
