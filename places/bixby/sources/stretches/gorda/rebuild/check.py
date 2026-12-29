from pathlib import Path
import json,sys,urllib.request,math
source=Path("sources/stretches/gorda")
Path("input").mkdir(exist_ok=True)
def get(url):return json.load(urllib.request.urlopen(urllib.request.Request(url,headers={"User-Agent":"Atum World map tool"}),timeout=25))
service="https://basemap.nationalmap.gov/arcgis/rest/services/USGSImageryOnly/MapServer"
if "images" in sys.argv:
 meta=get(service+'?f=json')
 print({k:meta.get(k) for k in ('copyrightText','maxScale','maxImageHeight','maxImageWidth','capabilities','serviceDescription')},flush=True)
 Path("input/tiles-source.json").write_text(json.dumps({k:meta.get(k) for k in ('copyrightText','maxScale','maxImageHeight','maxImageWidth','capabilities','serviceDescription')},indent=2)+'\n')
if "lidar" in sys.argv:
 def mercator(lon,lat):return (6378137*math.radians(lon),6378137*math.log(math.tan(math.pi/4+math.radians(lat)/2)))
 s,w,n,e=json.load(open(source/'map/map.json'))["box"]
 left,bottom=mercator(w,s);right,top=mercator(e,n)
 work=[]
 for url in json.load(open(source/'houses.json'))["surveys"]:
  meta=get(url+'/ept.json')
  bound=meta['bounds']; wide=bound[3]-bound[0]
  todo=['0-0-0-0']; nodes={}; seen=set()
  while todo:
   page=todo.pop()
   if page in seen:continue
   seen.add(page)
   for key,val in get(url+'/ept-hierarchy/'+page+'.json').items():
    lv,x,y,z=map(int,key.split('-'))
    step=wide/2**lv
    a=bound[0]+step*x;b=bound[1]+step*y
    if a+step<left or b+step<bottom or a>right or b>top:continue
    if val<0:todo.append(key)
    elif val>0:nodes[key]=val
  print(url.split('/')[-1],len(nodes),sum(nodes.values()),len(seen),meta.get("srs",{}).get('horizontal'),flush=True)
  work.append(dict(survey=url,meta=meta,nodes=nodes))
  Path("input/nodes.json").write_text(json.dumps(work)+'\n')
