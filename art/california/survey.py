from pathlib import Path
import json, math, os, concurrent.futures as cf
import urllib.request as net
import numpy as np
from PIL import Image
import laspy

ept='https://s3-us-west-2.amazonaws.com/usgs-lidar-public/CA_LosAngeles_1_B23/'
def cached(name,url):
 f=Path(name)
 if f.exists():return f
 for i in range(3):
  try:
   b=net.urlopen(net.Request(url,headers={'User-Agent':'Coastline California scenery preparation'}),timeout=45).read()
   f.write_bytes(b)
   return f
  except Exception as exc:
   if i==2:raise
def get(name):
 return cached(name+'.json',ept+'ept-hierarchy/'+name+'.json')
def load(name):
 return cached(name+'.laz',ept+'ept-data/'+name+'.laz')
def valid(key):
 level,i,j,k=map(int,key.split('-'))
 w=254592/2**level
 x=-13350801+w*i
 y=3910051+w*j
 z=-125612+w*k
 return x<-13206400 and x+w>-13214400 and y<4035100 and y+w>4032800 and z<580 and z+w>-4
def image(pair):
 x,y=pair
 return cached(f'{x}_{y}.jpg',f'https://basemap.nationalmap.gov/arcgis/rest/services/USGSImageryOnly/MapServer/tile/16/{y}/{x}')
if __name__=='__main__':
 cached('ept.json',ept+'ept.json')
 levels=json.loads(get('0-0-0-0').read_text())
 with cf.ThreadPoolExecutor(6) as pool:
  for f in pool.map(get,[k for k,v in levels.items() if v==-1 and valid(k)]):levels.update(json.loads(f.read_text()))
  for depth in range(6,11):
   names=[k for k,v in levels.items() if v>0 and k.startswith(str(depth)+'-') and valid(k)]
   print(depth,len(names),sum(levels[k] for k in names),flush=True)
   if depth<=10:
    for f in pool.map(load,names):pass
  pairs=[(x,y) for x in range(11157,11172) for y in range(26169,26174)]
  for f in pool.map(image,pairs):pass
