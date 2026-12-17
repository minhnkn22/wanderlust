import urllib.request as u,json,concurrent.futures,os
def get(url):
 return u.urlopen(u.Request(url,headers={'User-Agent':'Coastline browser game development'}),timeout=45).read()
def fetch(key):
 try:
  os.makedirs(key,exist_ok=True)
  d=json.loads(get('https://api.polyhaven.com/files/'+key))['gltf']['1k']['gltf']
  def write(path,link):
   name=key+'/'+path
   os.makedirs(os.path.dirname(name),exist_ok=True)
   if not os.path.exists(name):open(name,'wb').write(get(link))
   print(name,os.path.getsize(name),flush=True)
  write('src.gltf',d['url'])
  for p,v in d['include'].items():write(p,v['url'])
 except Exception as e:print(key,e,flush=True)
with concurrent.futures.ThreadPoolExecutor(4) as ex:list(ex.map(fetch,['coastal_cliff_01','coast_rocks_02','shrub_02','grass_bermuda_01','coastal_cliff_02']))
if not os.path.exists('car.glb'):
 data=get('https://raw.githubusercontent.com/KhronosGroup/glTF-Sample-Assets/main/Models/CarConcept/glTF-Binary/CarConcept.glb')
 assert data[:4]==b'glTF'
 open('car.glb','wb').write(data)
