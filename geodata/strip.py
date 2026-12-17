# Preprocess local streaming tiles in the route's metre coordinate system.
import math,json,shapely as sh
from pathlib import Path
from shapely.geometry import LineString,shape,box
from shapely.ops import transform
from get import get
road=json.load(open('../src/data/road.json'))['points']
route=LineString([p[:2] for p in road])
def project(x,z):
 return (x/90600+61.503)/360*16384,(1-math.asinh(math.tan(math.radians(34.011-z/111100)))/math.pi)*8192
tiles=set()
for s in range(5600,43200,300):
 a=route.interpolate(s)
 for dx in [-430,430]:
  for dz in [-430,430]:tiles.add(tuple(map(int,project(a.x+dx,a.y+dz))))
out=Path('../public/geo');out.mkdir(exist_ok=True,parents=True)
sectors={}
for i,j in sorted(tiles, key=lambda p:abs(p[0]-2792)):
 def ground(x,y):return ((i+x/4096)/16384*360-61.503)*90600,(34.011-math.degrees(math.atan(math.sinh(math.pi*(1-(j+y/4096)/8192)))))*111100
 try:d=get(i,j)
 except Exception as e:print(e);continue
 n=0
 for f in d.get('building',{}).get('features',[]):
  p=f['properties']
  if p.get('render_min_height',0)>1:continue
  g=shape(f['geometry'])
  if not g.is_valid:g=g.buffer(0)
  for g in sh.get_parts(g):
   if g.is_empty or not box(0,0,4096,4096).contains(g.centroid):continue
   rect=transform(ground,g).minimum_rotated_rectangle
   if rect.area<37:continue
   c=rect.centroid
   offset=route.project(c);dist=c.distance(route)
   if dist>370:continue
   a,b,e,*_=list(rect.exterior.coords)
   w=math.dist(a,b);l=math.dist(b,e)
   if min(w,l)<3 or max(w,l)>160:continue
   angle=math.atan2(a[1]-b[1],b[0]-a[0])
   sectors.setdefault(int(offset//600),[]).append([round(u,2) for u in [c.x,c.y,w,l,angle,p.get('render_height',6),offset]])
   n+=1
 print(i,j,n,flush=True)
for k,v in sectors.items():(out/f'{k}.json').write_text(json.dumps(v,separators=(',',':')))
Path('../src/data/sectorKeys.json').write_text(json.dumps(sorted(sectors)))
print(len(sectors),sum(map(len,sectors.values())))
