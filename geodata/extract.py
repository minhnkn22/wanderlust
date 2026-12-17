import math, json, shapely as S
from shapely.geometry import shape,box,LineString,Point
from shapely.ops import transform
from get import get
from collections import defaultdict
from pathlib import Path
out=Path('../src/data')
out.mkdir(exist_ok=True)
def parts(sh):
 if sh.is_empty:return
 if hasattr(sh,'geoms'):
  for i in sh.geoms:yield from parts(i)
 else:yield sh
def flat(coords):
 return [round(v,1) for p in coords for v in p]
def build(key,source):
 tx,ty=source['tile']
 px,py=source['origin']
 angle,tiles=source['rotation'],source['tiles']
 factor=40075016.69/(16384*4096)/math.cosh(math.pi*(1-2*(ty+py/4096)/16384))
 a=math.radians(angle);c=math.cos(a)*factor;s=math.sin(a)*factor
 def project(x,y):return ((x-px)*c-(y-py)*s,(x-px)*s+(y-py)*c)
 def gps(lon,lat):return project(((lon+180)/360*16384-tx)*4096,((1-math.asinh(math.tan(math.radians(lat)))/math.pi)*8192-ty)*4096)
 d=defaultdict(list)
 extent=source.get('extent',[-810,-808,810,808])
 if 'extent' in source:d['extent']=extent
 bounds=box(*extent)
 for dx,dy in tiles:
  data=get(tx+dx,ty+dy)
  for k in ['transportation','transportation_name','building','landcover','water']:
   for f in data.get(k,{}).get('features',[]):
    p=f['properties'];kind=p.get('class')
    if k=='transportation' and kind in ['ferry','transit','service_construction']:continue
    if k=='water' and kind!='ocean':continue
    if k=='building' and p.get('render_min_height',0)>1:continue
    if k=='transportation_name' and (not p.get('name') or kind in ['path','service','ferry']):continue
    feat=shape(f['geometry'])
    if not feat.is_valid:feat=feat.buffer(0)
    feat=feat.intersection(box(0,0,4096,4096))
    if feat.is_empty:continue
    geom=transform(lambda x,y:project(x+dx*4096,y+dy*4096),feat)
    if not geom.intersects(bounds):continue
    if k=='transportation' and kind=='pier' and geom.area==0:geom=geom.buffer(5)
    for g in parts(geom.intersection(bounds).simplify(.6)):
     if k=='transportation_name':
      if g.length>12 and g.geom_type=='LineString':d['labels'].append([p['name'],flat(g.coords)])
     elif k=='transportation' and kind!='pier':
      if g.geom_type!='LineString' or g.length<1:continue
      w=dict(motorway=12,trunk=13,primary=17,secondary=14,tertiary=12,minor=9,service=5,path=2.5,bridge=10).get(kind,4)
      if p.get('oneway') and w>=12:w=8
      if p.get('brunnel')=='tunnel':continue
      # Retain the source routing tags alongside each rendered polyline.
      direction=int(p.get('oneway',0) or 0)
      layer=int(p.get('layer',1 if p.get('brunnel')=='bridge' else 0))
      allowed=kind in ('motorway','trunk','primary','secondary','tertiary','minor','service') and p.get('access') not in ('no','private')
      d['roads'].append([w,flat(g.coords),direction,layer,kind if allowed else None])
     elif g.geom_type=='Polygon' and g.area>10:
      if k=='building':
       if g.area>31:d['blocks'].append([max(p.get('render_height',6),4),flat(g.exterior.coords)])
      elif k=='water':d['sea'].append(g)
      elif k=='transportation':d['pier'].append(g)
      elif k=='landcover' and g.area>80:d[kind].append(flat(g.exterior.coords))
 for k in ['sea','pier']:
  d[k]=[flat(g.exterior.coords) for g in parts(S.union_all(d[k]).simplify(.6)) if g.geom_type=='Polygon']
 for layer in ['grass','wood','sand','blocks','labels','roads']:d.setdefault(layer,[])
 if 'entry' in source:d['entry']=source.get('outbound',gps(*source['entry']))
 for name,point in source.get('markers',{}).items():d[name]=project(*point)
 print(key,{k:len(v) for k,v in d.items()},d['entry'])
 (out/(key+'.json')).write_text(json.dumps(d,separators=(',',':')))

if __name__=='__main__':
 import sys
 files=sorted(Path('../src/builder/districts').glob('*.json'))
 targets=set(sys.argv[1:])
 if targets-set(p.stem for p in files):raise ValueError('Unknown district')
 for path in files:
  if targets and path.stem not in targets:continue
  spec=json.loads(path.read_text())
  assert spec['id']==path.stem
  build(spec['id'],{**spec['geo'],**spec.get('gateway',{})})
