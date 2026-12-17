import urllib.request as u,json,concurrent.futures,os
def get(url):
 return u.urlopen(u.Request(url,headers={'User-Agent':'Coastline browser game development'}),timeout=45).read()
def save(filename,url):
 if not os.path.exists(filename):
  data=get(url);open(filename,'wb').write(data)
def fetch(k):
 try:
  save(k+'.json','https://api.polyhaven.com/files/'+k)
  d=json.load(open(k+'.json'))
  if 'gltf' in d:
   f=d['gltf']['1k']['gltf']
   os.makedirs(k+'/textures',exist_ok=True)
   save(k+'/src.gltf',f['url'])
   for name,im in f['include'].items():save(k+'/'+name,im['url'])
   if 'shrub' in k:save(k+'alpha.png','https://dl.polyhaven.org/file/ph-assets/Models/png/1k/'+k+'/'+k+'_alpha_1k.png')
  else:
   for typ in ['Diffuse','nor_gl','Rough']:
    if typ in d:
     save(k+'-'+typ+'.jpg',d[typ]['1k']['jpg']['url'])
  print(k,'OK',flush=True)
 except Exception as e:print(k,e,flush=True)
with concurrent.futures.ThreadPoolExecutor(6) as pool:
 list(pool.map(fetch,'shrub_02 shrub_03 shrub_04 coast_land_rocks_04 sand_rocks_small_01 coastal_cliff_04 white_stucco palm_tree_bark worn_asphalt asphalt_06 coast_sand_02 damp_beach_sand gravel_road leather_white fabric_leather_01 olive_veneer'.split()))
