import urllib.request as net,os,json,concurrent.futures as cf
from pathlib import Path
def cache(f,url):
 f=Path(f);f.parent.mkdir(parents=True,exist_ok=True)
 if not f.exists(): f.write_bytes(net.urlopen(net.Request(url,headers={'User-Agent':'Coastline offline game preparation'}),timeout=45).read())
 return f
def catalog(n):return json.loads(cache(n+'.json','https://api.polyhaven.com/files/'+n).read_text())
def get(n):
 try:
  d=catalog(n)
  if 'hdri' in d:
   cache(n+'.hdr',d['hdri']['1k']['hdr']['url'])
  elif 'gltf' in d:
   f=d['gltf']['1k']['gltf']
   cache(n+'/src.gltf',f['url'])
   for a,b in f['include'].items():cache(n+'/'+a,b['url'])
   print(n,[(k['name'],k.get('alphaMode'))for k in json.load(open(n+'/src.gltf'))['materials']],flush=True)
 except Exception as e:print(n,str(e),flush=True)
if __name__=='__main__':
 with cf.ThreadPoolExecutor(5) as pool:list(pool.map(get,'island_tree_01 island_tree_02 jacaranda_tree tree_small_02 wild_rooibos_bush grass_medium_01'.split()))
