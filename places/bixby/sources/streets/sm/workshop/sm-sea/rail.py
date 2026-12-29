import sys,xml.etree.ElementTree as ET,json
from common import *
r=ET.parse(sys.argv[1] if len(sys.argv)>1 else R+'sources/streets/sm/map.osm').getroot()
n={k.get('id'):(float(k.get('lon')),float(k.get('lat'))) for k in r.iter('node')}
for w in r.iter('way'):
    t={k.get('k'):k.get('v') for k in w.iter('tag')}
    if 'railway' in t:
        p=[pl.metres(*n[d.get('ref')]) for d in w.iter('nd') if d.get('ref') in n]
        l=LineString(p); s=[WAY.project(__import__('shapely').Point(q)) for q in (p[0],p[-1])]; print(w.get('id'),t.get('railway'),t.get('bridge'),t.get('layer'),t.get('name'),round(l.length),'way s',[round(v) for v in s],'off',round(l.distance(WAY)))
