from tiles import *
r=unary_union(roads)
o=unary_union(water)
os.chdir(Path(__file__).parent)
data=json.load(open('original.json'))
p=np.array(data['points'])
west,east=-19800,-11700
new=[]
for x in range(east,west,-5):
 ray=LineString([(x,-3800),(x,-2200)])
 hit=r.intersection(ray)
 if hit.is_empty:continue
 lo=hit.bounds[1];hi=hit.bounds[3]
 if hi-lo>26:lo=hi
 new.append([x,(lo+hi)/2])
new=np.array(new)
new[:,1]=nd.gaussian_filter1d(nd.median_filter(new[:,1],7),2)
full=LineString(p[:,:2])
start,end=[full.project(Point(x,z)) for x,z in new[[0,-1]]]
print(start,end,new[[0,-1]])
ss=np.r_[0,np.cumsum(np.linalg.norm(np.diff(p[:,:2],axis=0),axis=1))]
for a in [start,end]:
 k=abs(ss-a).argmin()
 print(p[k],k)
i=np.where(ss<start-20)[0][-1];j=np.where(ss>end+20)[0][0]
new=new[(new[:,0]<p[i,0]-3)&(new[:,0]>p[j,0]+3)]
t=np.clip(np.minimum(east-new[:,0],new[:,0]-west)/850,0,1)
t=t*t*(3-2*t)
new[:,1]=t*new[:,1]+(1-t)*np.interp(-new[:,0],-p[i:j+1,0],p[i:j+1,1])
new=np.array(LineString(new).simplify(.38).coords)
body=[]
for x,z in new:
 t=np.clip(min(east-x,x-west)/850,0,1)
 d=np.interp(-x,-p[i:j+1,0],p[i:j+1,2])
 body.append([round(x,1),round(z,1),round(d*(1-t)+min(490,Point(x,z).distance(o))*t,1)])
data['points']=data['points'][:i+1]+body+data['points'][j:]
path=LineString([a[:2] for a in data['points']])
for place in data['stops']:
 if place[1]>22000:place[1]+=round(path.length-full.length)
 if place[0]=='Malibu':place[1]=round(path.project(Point(-16710,-2640)))
print(len(body),path.length-full.length,'pier',path.project(Point(-16281.6,-2922.66)),path.distance(Point(-16281.6,-2922.66)), 'max angle',max(abs(np.diff(np.unwrap(np.arctan2(*np.diff(new,axis=0).T))))))
for a in range(15000,18700,300):print(a,path.interpolate(a),round(o.distance(path.interpolate(a))))
(src/'data'/'road.json').write_text(json.dumps(data,separators=(',',':')))
sectors={i:[]for i in range(18,38)}
for k in sectors:
 for a in json.load(open(src.parent/f"public/geo/{k}.json")):
  a[6]=round(path.project(Point(a[:2])),2)
  sectors[min(37,max(18,int(a[6]//600)))].append(a)
for k,v in sectors.items(): (src.parent/f'public/geo/{k}.json').write_text(json.dumps(v,separators=(',',':')))
