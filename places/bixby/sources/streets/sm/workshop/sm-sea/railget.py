from common import *; import urllib.request,urllib.parse
p=np.array([WAY.interpolate(s).coords[0] for s in range(300,2000,50)]); a,b=p.min(0)-150,p.max(0)+150
(l0,t1),(l1,t0)=lonlat(*a),lonlat(*b); box_=f"{t0:.5f},{l0:.5f},{t1:.5f},{l1:.5f}"
q=f'[out:json][timeout:25];way["railway"~"light_rail|rail"]({box_});out geom tags;'
for u in ("https://overpass-api.de/api/interpreter","https://overpass.kumi.systems/api/interpreter"):
    try:
        d=json.load(urllib.request.urlopen(urllib.request.Request(u,urllib.parse.urlencode({"data":q}).encode(),{"User-Agent":"generic-client/1.0"}),timeout=40)); break
    except Exception as e: print(u,e)
json.dump(d,open('rail.json','w'))
from shapely.geometry import Point
for w in d['elements']:
    P=[pl.metres(g['lon'],g['lat']) for g in w['geometry']]; L=LineString(P); t=w['tags']
    print(w['id'],t.get('railway'),t.get('bridge'),t.get('layer'),t.get('name'),round(L.length),'way s',round(WAY.project(Point(P[0]))),round(WAY.project(Point(P[-1]))),'off',round(L.distance(WAY)))
