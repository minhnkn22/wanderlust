from coord import *
import os,sys,math
from shapely.geometry import shape
from shapely.ops import transform,unary_union
import scipy.ndimage as nd
cache=Path.cwd()
os.chdir(src.parent/'geodata')
sys.path.insert(0,str(Path.cwd()))
from get import get
roads=[]
water=[]
for i in range(2788,2795):
 for j in [6542,6543]:
  if not Path(f'{i}-{j}.pbf').exists(): continue
  t=get(i,j)
  def geo(x,y):return ((i+x/4096)/16384*360-61.503)*90600,(34.011-math.degrees(math.atan(math.sinh(math.pi*(1-(j+y/4096)/8192)))))*111100
  for key,name,target in [('transportation','trunk',roads),('water','ocean',water)]:
   for a in t.get(key,{}).get('features',[]):
    if a['properties']['class']==name:target.append(transform(geo,shape(a['geometry'])))
os.chdir(cache)
