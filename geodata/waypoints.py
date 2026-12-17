"""Run in geodata. Regenerate the drive stops and local height and roof samples."""
from pathlib import Path
import json,math,subprocess
from PIL import Image
from get import get
from shapely.geometry import LineString,Point,Polygon
from functools import lru_cache

points=json.loads(Path('../src/data/road.json').read_text())['points']
route=LineString([p[:2] for p in points])
# Invert prepare.py's local metre increments from the known Santa Monica tie.
lon,lat=-118.497242,34.012294
x=z=0
gps=[]
for a,b,_ in points:
 lat=34.012294-b/110980
 lon+=(a-x)/(111320*math.cos(math.radians(lat)))
 gps.append((lon,lat));x,z=a,b

@lru_cache(None)
def terrain(i,j):
 f=Path(f'13-{i}-{j}.png')
 if not f.exists():
  subprocess.run(['curl','-fsSL',f'https://s3.amazonaws.com/elevation-tiles-prod/terrarium/13/{i}/{j}.png','-o',str(f)],check=True)
 return Image.open(f).convert('RGB')
def merc(lon,lat):
 return (lon+180)/360*16384,(1-math.asinh(math.tan(math.radians(lat)))/math.pi)*8192
def sample(lon,lat):
 u,v=merc(lon,lat)
 x,y=int(u*128),int(v*128)
 r,g,b=terrain(x//256,y//256).getpixel((x%256,y%256))
 return max(-12,round(r*256+g+b/256-32768))
def stop(spec):
 name=spec['marker']
 i,j=spec['tile']
 tile=get(i,j)
 poi=next(f for f in tile['poi']['features'] if f['properties'].get('name')==name and f['geometry']['type']=='Point')
 u,v=poi['geometry']['coordinates']
 a=(i+u/4096)*360/16384-180;b=math.degrees(math.atan(math.sinh(math.pi*(1-(j+v/4096)/8192))))
 scale=111320*math.cos(math.radians(b))
 k=min(range(len(points)),key=lambda k:math.hypot((gps[k][0]-a)*scale,(gps[k][1]-b)*110980))
 x,z,_=points[k]
 def xy(lon,lat):return (x+(lon-gps[k][0])*scale,z-(lat-gps[k][1])*110980)
 spot=Point(xy(a,b))
 s=round(route.project(spot))
 o=route.interpolate(s)
 print(spec['id'],s,round(spot.distance(o)),flush=True)
 result={**spec,'s':s,'gps':[round(a,6),round(b,6)],'offset':round(spot.distance(o))}
 if not spec.get('scan'):return result
 startX,startZ=round(o.x),round(o.y)
 def ll(x,z):return gps[k][0]+(x-points[k][0])/scale,gps[k][1]-(z-points[k][1])/110980
 # Survey a 2.4 km square at approximately the native resolution.
 n=60;step=20
 elev=[sample(*ll(startX+h*step,startZ+l*step)) for l in range(-n,n+1) for h in range(-n,n+1)]
 result['surface']={'x':startX,'z':startZ,'radius':n,'step':step,'base':elev[len(elev)//2],'elev':elev}
 roofs=[]
 for f in tile.get('building',{}).get('features',[]):
  g=f['geometry']
  if g['type'] not in ['Polygon','MultiPolygon'] or f['properties'].get('render_min_height',0):continue
  def point(t):
   u,v=t[:2]
   return xy((i+u/4096)*360/16384-180,math.degrees(math.atan(math.sinh(math.pi*(1-(j+v/4096)/8192)))))
  for poly in (g['coordinates'] if g['type']=='MultiPolygon' else [g['coordinates']]):
   p=Polygon([point(t) for t in poly[0]])
   if p.distance(o)>195 or p.area<21 or p.distance(route)<10:continue
   rings=[[round(x-startX,1),round(z-startZ,1)] for x,z in list(p.exterior.coords)[:-1]]
   roofs.append([f['properties'].get('render_height',5),rings])
 result['roofs']=roofs
 print(len(roofs),'roofs, elevation',result['surface']['base'])
 return result
guide=json.loads(Path('../src/builder/coastStops.json').read_text())
Path('../src/routeStops.json').write_text(json.dumps([stop(v) for v in guide],separators=(',',':')))
