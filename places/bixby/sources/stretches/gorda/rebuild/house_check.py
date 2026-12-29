"""Inspect proposed laser registration in the same plane as the calibrated roads."""
from pathlib import Path
from tools.streets.town import Map
from shapely import LineString
import numpy as np
import json
s=Path('sources/stretches/gorda')
t=Path('game/data/stretches/gorda/town')
def read(path):return json.loads(path.read_text())
shift={
    "way/1118738540":[4.,0.],"way/1286135156":[2.,1.],"way/1286135158":[2.5,.5],
    "way/255485289":[3.5,0.],"way/255485317":[4.,1.5],"way/924323312":[4.,-.5]}
changes=read(s/'map/changes.json')
waylines=[]
for row in read(t/'network.json')['lanes']:
    waylines.append((row['id'],float(row['width']),LineString(np.reshape(row['points'],(-1,3))[:,::2])))
def inspect(moved):
    maps=Map(s/'map/map.osm',changes|{'shift':moved})
    maps.place(read(s/'map/map.json')['box'])
    bits={b['id']:maps.area(b['id']) for b in read(t/'buildings.json')}
    for i in sorted(shift):
        shape=bits[i]
        v,lane=min((float(shape.distance(line))-wide/2,n) for n,wide,line in waylines)
        n,id=min((float(shape.distance(b)),j) for j,b in bits.items() if j!=i)
        print(i,'edge',round(v,2),'lane',lane,'gap',round(n,2),'house',id,'area',round(shape.area,1))
    return bits
print('Current')
before=inspect({})
print('Lidar')
after=inspect(shift)
for n in shift:
    assert abs(before[n].area-after[n].area)<.005
    assert np.max(abs(np.array(after[n].centroid.coords)-before[n].centroid.coords-shift[n]))<.005
