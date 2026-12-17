import subprocess,urllib.request,json,os,math,gzip
from mapbox_vector_tile import decode
url='https://tiles.openfreemap.org/planet/20261122_124456_pt/{z}/{x}/{y}.pbf'
def get(x,y):
 f=f'{x}-{y}.pbf'
 if not os.path.exists(f):subprocess.run(['curl','-fsSL','--compressed',url.format(z=14,x=x,y=y),'-o',f],check=True)
 b=open(f,'rb').read()
 if b[:2]==b'\x1f\x8b': b=gzip.decompress(b)
 return decode(b,default_options={"y_coord_down":True})
if __name__=='__main__':
 for (x,y) in [(2799,6544),(2798,6544),(2798,6543),(2799,6543),(2620,6330),(2620,6331),(2621,6330),(2621,6331)]:
  d=get(x,y)
  print(x,y,len(d['building']['features']),{f['properties']['class'] for f in d['water']['features']})
  print([(f['properties'].get('name'),f['geometry']['coordinates']) for f in d.get('poi',{'features':[]})['features'] if f['properties'].get('name') in ['Santa Monica Pier','Pacific Wheel','Pier 39','Fisherman’s Wharf','Santa Monica Looff Hippodrome','Santa Monica Pier Aquarium']])
