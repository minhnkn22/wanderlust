import shapefile,shapely as sh, networkx as nx, math, json, numpy as np
from shapely.geometry import LineString,Point
s=shapefile.Reader('primary.zip')
def pt(x,y):return (round((x+118.497)*90600,1),round((34.011-y)*111100,1))
def ll(x,y):return (round(x/90600-118.497,6),round(34.011-y/111100,6))
G=nx.Graph()
for r in s.iterShapeRecords():
 if r.shape.bbox[1]>37.875 or r.shape.bbox[3]<33.94 or r.shape.bbox[0]>-118.45 or r.shape.bbox[2]<-122.65:continue
 name=r.record.FULLNAME
 coords=[pt(x,y) for x,y in r.shape.points]
 if min(abs(x-z*.85) for x,z in coords[::10])>160000:continue
 ratio=1 if name=='State Rte 1' else 1.2 if name=='Pacific Coast Hwy' else 2 if name=='US Hwy 101' else 9
 for a,b in zip(coords,coords[1:]):
  if a!=b and (not G.has_edge(a,b) or G[a][b]['r']>ratio):G.add_edge(a,b,r=ratio,w=ratio*math.dist(a,b),name=name)
for r in shapefile.Reader("SF.zip").iterShapeRecords():
 name=r.record.FULLNAME
 if not name or r.shape.bbox[1]<37.715 or r.shape.bbox[0]>-122.39: continue
 coords=[pt(x,y) for x,y in r.shape.points]
 ratio=2 if name in ["19th Ave","Park Presidio Blvd","Lombard St","Bay St","North Point St","Van Ness Ave","Beach St","Columbus Ave","Jefferson St"] else 4
 for a,b in zip(coords,coords[1:]):
  if a!=b and not G.has_edge(a,b):G.add_edge(a,b,r=ratio,w=ratio*math.dist(a,b),name=name)
print(G)
points=list(G.nodes)
tree=sh.STRtree(sh.points(points))
def snap(x,y):return points[tree.nearest(Point(pt(x,y)))]
# Connect nearby gaps in the TIGER linework.
ends=[n for n in G.nodes if G.degree(n)==1]
for a in ends:
 for j in tree.query(Point(a),predicate='dwithin',distance=55):
  b=points[j]
  if a!=b and not G.has_edge(a,b):G.add_edge(a,b,r=20,w=20*math.dist(a,b),name='join')
coords=[]
stops=[(-118.4975,34.012),(-118.78,34.02),(-119.7,34.42),(-120.454,34.64),(-121.12,35.56),(-121.8,36.25),(-122.03,36.975),(-122.43,37.46),(-122.47,37.793),(-122.42,37.807)]
for u,v in zip(stops,stops[1:]):
 a,b=snap(*u),snap(*v)
 try:path=nx.shortest_path(G,a,b,weight='w')
 except nx.NetworkXNoPath:
  print('no path',ll(*a),ll(*b));continue
 from collections import Counter
 c=Counter()
 for p,q in zip(path,path[1:]):c[G[p][q]['name']]+=round(math.dist(p,q))
 print(ll(*a),ll(*b),round(sum(c.values())/1000,2),c.most_common(6))
 coords+=path[:-1]
coords.append(b)
print(len(coords),LineString(coords).length)
json.dump([ll(*p) for p in coords],open('raw.json','w'))
