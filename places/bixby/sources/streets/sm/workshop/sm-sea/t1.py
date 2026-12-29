import rasterio,time,sys
from rasterio.windows import Window
t=time.time()
with rasterio.Env(GDAL_DISABLE_READDIR_ON_OPEN="TRUE",GDAL_HTTP_USERAGENT="generic-client/1.0",CPL_VSIL_CURL_CHUNK_SIZE=1048576,GDAL_HTTP_MERGE_CONSECUTIVE_RANGES="YES"):
    u="/vsicurl/https://noaa-eri-pds.s3.amazonaws.com/2025_California_Fires/20250128a_RGB/20250128aC1182915w340130n.tif"
    s=rasterio.open(u,OVERVIEW_LEVEL=0); print(s.shape,s.block_shapes[0],s.compression,"open %.1f"%(time.time()-t)); t=time.time()
    a=s.read(window=Window(512,512,2048,2048)); print(a.shape,a.mean(),"read %.1f"%(time.time()-t))
