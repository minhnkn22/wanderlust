"""Pack station-aligned elevation, cover and infrastructure for a highway."""
import math, json, subprocess, sys, hashlib, concurrent.futures as futures
from pathlib import Path
import numpy as np
from PIL import Image
from get import get,url
from functools import lru_cache
from shapely.geometry import LineString,Point,Polygon,shape
from shapely.ops import transform
cfg=json.loads(Path('../src/builder/bigSur.json').read_text())
start,end=cfg['span']
points=json.loads(Path('../src/data/road.json').read_text())['points']
line=LineString([p[:2] for p in points])
lon,lat=cfg['tie']
x=0
rows=[]
for a,b,_ in points:
 lat=cfg['tie'][1]-b/110980
 lon+=(a-x)/(111320*math.cos(math.radians(lat)))
 rows.append([a,b,lon,lat]);x=a
xy=np.array(rows)
def merc(lon,lat):
 return (lon+180)/360*16384,(1-math.asinh(math.tan(math.radians(lat)))/math.pi)*8192
def near(x,z):
 return xy[np.argmin((xy[:,0]-x)**2+(xy[:,1]-z)**2)]
def gps(x,z):
 a,b,lon,lat=near(x,z)
 return lon+(x-a)/(111320*math.cos(math.radians(lat))),lat-(z-b)/110980
def ground(x,z):
 return merc(*gps(x,z))
dem,vec=set(),set()
for s in range(start-1300,end+1300,80):
 q=line.interpolate(s)
 u,v=ground(q.x,q.y)
 for dx in [-.43,0,.43]:
  for dy in [-.43,0,.43]:dem.add((int((u+dx)/2),int((v+dy)/2)))
 for dx in [-.09,0,.09]:
  for dy in [-.09,0,.09]:vec.add((int(u+dx),int(v+dy)))
def fetch(item):
 f,uri=item
 if Path(f).exists():return
 if subprocess.run(['curl','--max-time','32','--retry','1','-fsSL','--compressed',uri,'-o',f]).returncode:print('missing',f,flush=True)
tiles=[(f'13-{i}-{j}.png',f'https://s3.amazonaws.com/elevation-tiles-prod/terrarium/13/{i}/{j}.png') for i,j in sorted(dem)]+[(f'{i}-{j}.pbf',url.format(z=14,x=i,y=j)) for i,j in sorted(vec)]
print(len(dem),len(vec),flush=True)
with futures.ThreadPoolExecutor(max_workers=6) as pool:list(pool.map(fetch,tiles))

# Keep all distances in metres in the same local frame as the road.
from PIL import ImageDraw
from shapely.geometry import box
from collections import defaultdict
@lru_cache(None)
def raster(i,j):
 path=f'13-{i}-{j}.png'
 if not Path(path).exists():fetch((path,f'https://s3.amazonaws.com/elevation-tiles-prod/terrarium/13/{i}/{j}.png'))
 c=np.asarray(Image.open(path)).astype(float)
 return 256*c[:,:,0]+c[:,:,1]+c[:,:,2]/256-32768
def measure(u,v):
 x,y=u*128-.5,v*128-.5
 a,b=math.floor(x),math.floor(y)
 def h(i,j):return raster(i//256,j//256)[j%256,i%256]
 value=sum(h(i,j)*(1-abs(x-i))*(1-abs(y-j)) for i in [a,a+1] for j in [b,b+1])
 return -5 if value<=.5 else round(value)
def inverse(u,v):
 return (u/16384*360-180,math.degrees(math.atan(math.sinh(math.pi*(1-v/8192)))))
def pieces(g):return list(g.geoms) if hasattr(g,'geoms') else [g]
wood=defaultdict(list)
bays=[]; spans=[]; homes=[]
for i,j in sorted(vec):
 layers=get(i,j)
 lon,lat=inverse(i+.5,j+.5)
 a,b,l,t=xy[np.argmin((xy[:,2]-lon)**2+(xy[:,3]-lat)**2)]
 def local(u,v):
  lon,lat=inverse(i+u/4096,j+v/4096)
  return (a+(lon-l)*111320*math.cos(math.radians(t)),b-(lat-t)*110980)
 for layer in ('transportation','landcover','building'):
  for f in layers.get(layer,{}).get('features',[]):
   props=f['properties'];cls=props.get('class')
   if layer=='landcover' and cls!='wood':continue
   if layer=='transportation' and cls not in ('service','minor','tertiary','primary','track'):continue
   for g in pieces(transform(local,shape(f['geometry']))):
    if g.is_empty:continue
    if layer=='landcover' and isinstance(g,Polygon):
     x1,z1,x2,z2=g.bounds
     for r in range(math.floor(x1/320),math.floor(x2/320)+1):
      for k in range(math.floor(z1/320),math.floor(z2/320)+1):wood[r,k].append(g)
    if layer=='building' and isinstance(g,Polygon) and 42<g.area<1600:
     s=round(line.project(g.centroid));d=line.distance(g)
     if not start+500<s<end-500 or not 20<d<175:continue
     if any(g.centroid.distance(Point(*p[1:3]))<4 for p in homes):continue
     homes.append([s,round(g.centroid.x),round(g.centroid.y),round(props.get('render_height',4)),[[round(x,1),round(z,1)] for x,z in g.exterior.coords[:-1]]])
    if not isinstance(g,LineString):continue
    if cls=='primary' and props.get('brunnel')=='bridge' and g.distance(line)<48:
     spans.append(sorted([round(line.project(Point(p))) for p in (g.coords[0],g.coords[-1])]))
    elif cls in ('minor','service','tertiary','track') and g.length>10:
     for direction in (1,-1):
      p=Point(g.coords[::direction][0]);s=round(line.project(p))
      if not start<s<end or p.distance(line)>13:continue
      q=g.interpolate(20*direction);base=line.interpolate(s)
      tangent=line.interpolate(s+2);side=1 if (q.y-base.y)*(tangent.x-base.x)>(q.x-base.x)*(tangent.y-base.y) else -1
      if q.distance(line)>9 and all(abs(s-w[0])>12 or side!=w[1] for w in bays):bays.append([s,side,cls])
bridges=[]
for a,b in sorted(spans):
 if not start<a<b<end:continue
 if bridges and a-bridges[-1][1]<12:bridges[-1][1]=max(b,bridges[-1][1])
 elif b-a>6:bridges.append([a,b])
print('bridges',bridges,'entries',len(bays),'homes',len(homes),flush=True)
samples=[]; cells=set()
for s in range(start,end+1,20):
 p=line.interpolate(s)
 samples.append(measure(*ground(p.x,p.y)))
 for i in range(int(p.x//320)-3,int(p.x//320)+4):
  for j in range(int(p.y//320)-3,int(p.y//320)+4):
   if math.hypot(i*320+160-p.x,j*320+160-p.y)<880:cells.add((i,j))
for a,b in bridges:
 i=(a-start)//20-1;j=(b-start)//20+2
 samples[i:j+1]=np.linspace(samples[i],samples[j],j-i+1).tolist()
kernel=np.exp(-.5*(np.arange(-12,13)/3.35)**2)
profile=np.maximum(5,np.convolve(np.pad(samples,12,'edge'),kernel/kernel.sum(),'valid'))
for seq in [profile,profile[::-1]]:
 for i in range(1,len(seq)):seq[i]=np.clip(seq[i],seq[i-1]-1.4,seq[i-1]+1.4)
print('height',profile.min(),profile.max(),'cells',len(cells),flush=True)
tiles={}
for i,j in sorted(cells):
 mask=Image.new('1',(16,16))
 draw=ImageDraw.Draw(mask)
 for g in wood[i,j]:
  for ring,c in [(g.exterior,1)]+[(h,0) for h in g.interiors]:
   draw.polygon([((x-320*i)/20,(z-320*j)/20) for x,z in ring.coords],fill=c)
 a,b,l,t=near(i*320+160,j*320+160)
 data=[]
 for k in range(256):
  x,z=i*320+(k%16)*20,j*320+(k//16)*20
  h=measure(*merc(l+(x-a)/(111320*math.cos(math.radians(t))),t-(z-b)/110980))
  data.append(h*2+mask.getpixel((k%16,k//16)))
 tiles[f'{i}:{j}']=data
pack=dict(id=cfg['id'],version=1,step=20,tiles=tiles,profile=profile.round(2).tolist(),bridges=bridges,access=sorted(bays),buildings=sorted(homes))
Path('../src/data/highland.json').write_text(json.dumps(pack,separators=(',',':')))

# Bake a sparse atlas at 10 m/pixel. An extra sample along each edge lets
# adjacent terrain tiles sample the same colour at block boundaries.
stride=33
columns=42
atlas=np.zeros((math.ceil(len(cells)/columns)*stride,columns*stride,3),dtype=np.uint8)
def aerial(i,j):
 return (f'ortho-{i}-{j}.jpg',f'https://basemap.nationalmap.gov/arcgis/rest/services/USGSImageryOnly/MapServer/tile/14/{j}/{i}')
photos=set()
def pixel(i,j):
 a,b,l,t=near(i*320+160,j*320+160)
 x,z=np.meshgrid(i*320+np.arange(stride)*10,j*320+np.arange(stride)*10)
 lat=t-(z-b)/110980
 lon=l+(x-a)/(111320*math.cos(math.radians(t)))
 u=(lon+180)*(16384*256/360)
 v=(1-np.arcsinh(np.tan(np.radians(lat)))/math.pi)*8192*256
 return u.astype(int),v.astype(int)
for i,j in cells:
 u,v=pixel(i,j)
 photos.update((a,b) for a in np.unique(u//256) for b in np.unique(v//256))
print('imagery',len(photos),flush=True)
with futures.ThreadPoolExecutor(max_workers=6) as pool:list(pool.map(fetch,[aerial(i,j) for i,j in sorted(photos)]))
@lru_cache(None)
def photo(i,j):
 return np.asarray(Image.open(aerial(i,j)[0]).convert('RGB'))
for index,(i,j) in enumerate(sorted(cells)):
 x=index%columns*stride;y=index//columns*stride
 part=atlas[y:y+stride,x:x+stride]
 u,v=pixel(i,j)
 for a in np.unique(u//256):
  for b in np.unique(v//256):
   select=(u//256==a)&(v//256==b)
   part[select]=photo(a,b)[v[select]%256,u[select]%256]
Image.fromarray(atlas).save('../src/assets/highland.webp',quality=87)
print('atlas',atlas.shape)
