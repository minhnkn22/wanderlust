import math, json, shapefile, shapely as S,numpy as np
path=json.load(open('raw.json'))
state=next(S.geometry.shape(r.shape.__geo_interface__) for r in shapefile.Reader('coastline.zip').iterShapeRecords() if r.record.STUSPS=='CA')
pts=np.array(path)
lon,lat=pts.T
xy=np.column_stack([np.diff(lon)*111320*np.cos(np.radians(lat[1:])),np.diff(lat)*-110980])
xy=np.vstack([[0,0],np.cumsum(xy,axis=0)])
# Preserve local metre distances along the trip.
line=S.LineString(xy)
print('raw',line.length)
simp=line.simplify(1.6,preserve_topology=False)
ids={tuple(p):i for i,p in enumerate(xy)}
points=np.array(simp.coords)
paths=pts[[ids[tuple(p)] for p in points]]
coast=S.get_parts(state.boundary)
lines=[S.LineString([p,q]) for l in coast if l.length>.1 for a in [list(l.coords)] for p,q in zip(a,a[1:])]
index=S.STRtree(lines)
dist=index.query_nearest(S.points(paths),all_matches=False,return_distance=True)[1]*98000
lengths=np.r_[0,np.cumsum(np.linalg.norm(np.diff(points,axis=0),axis=1))]
print(len(points),lengths[-1],np.percentile(dist,[0,10,20,40,50,70,90]))
stops=[]
for place,x,y in [('Santa Monica',-118.497,34.012),('Malibu',-118.678,34.036),('Ventura',-119.29,34.28),('Santa Barbara',-119.695,34.42),('Lompoc',-120.45,34.64),('Pismo Beach',-120.64,35.14),('Morro Bay',-120.85,35.37),('San Simeon',-121.18,35.64),('Big Sur',-121.80,36.25),('Monterey',-121.89,36.6),('Santa Cruz',-122.03,36.97),('Half Moon Bay',-122.43,37.46),('San Francisco',-122.42,37.807)]:
 i=int(np.linalg.norm(paths-[x,y],axis=1).argmin())
 stops.append([place,round(lengths[i])])
print(stops)
json.dump(dict(stops=stops,points=np.column_stack([points,np.clip(dist,0,1000)]).round(1).tolist()),open('../src/data/road.json','w'),separators=(',',':'))
