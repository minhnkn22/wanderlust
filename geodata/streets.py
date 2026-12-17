# Supplement the highway map with the local streets & green spaces in Malibu.
import json,math
from pathlib import Path
from shapely.geometry import shape,box
from shapely.ops import transform
from get import get
features=[]
def parts(g):
 if hasattr(g,'geoms'):
  for p in g.geoms: yield from parts(p)
 elif not g.is_empty: yield g
for i in range(2778,2797):
 for j in range(6542,6545):
  if not Path(f'{i}-{j}.pbf').exists():continue
  tile=get(i,j)
  def ground(x,y):return ((i+x/4096)/16384*360-61.503)*90600,(34.011-math.degrees(math.atan(math.sinh(math.pi*(1-(j+y/4096)/8192)))))*111100
  for layer in ['landcover','transportation','transportation_name']:
   for f in tile.get(layer,{}).get('features',[]):
    p=f['properties'];cl=p.get('class')
    if cl in ('path','ferry','primary','motorway','trunk','footway','pier','track'):continue
    name=p.get('name','') if layer=='transportation_name' else ''
    if layer=='transportation_name' and not name:continue
    if layer=='landcover' and cl not in ('wood','grass','farmland','forest'):continue
    g=shape(f['geometry'])
    if not g.is_valid:g=g.buffer(0)
    for q in parts(transform(ground,g.intersection(box(0,0,4096,4096))).simplify(2)):
     if q.geom_type=='Polygon' and layer=='landcover' and q.area>2500:coords=q.exterior.coords;kind=0
     elif q.geom_type=='LineString' and q.length>20:coords=q.coords;kind=1 if cl=='service' else 2
     else:continue
     pts=[round(f) for point in coords for f in point]
     if name:
      if q.length<80:continue
      a=q.interpolate(.5,normalized=True);pts=[round(a.x),round(a.y)]
     features.append([*map(round,q.bounds),kind,name,pts])
Path('../src/data/streets.json').write_text(json.dumps(sorted(features,key=lambda f:f[4]),separators=(',',':')))
print(len(features))
