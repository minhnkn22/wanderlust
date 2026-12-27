# The road pulled straight, 18 m to either side, 7.5 cm a pixel, moved so that its painted lines lie on the game's.
import sys,json,time,numpy as np
from pathlib import Path
sys.path.insert(0,'$HOME/anka-world')
from tools.streets import worn
R=Path('$HOME/wanderlust/godot/regions')
NOAA="https://noaa-eri-pds.s3.amazonaws.com/2025_California_Fires/20250128a_RGB/20250128aC{}w{}n.tif"
p=json.loads((R/'malibu_road/road.json').read_text())
p['photo']={"photo":[NOAA.format(w,n) for n in ("340300","340215") for w in ("1183900","1183945","1184030","1184115")],"frame":json.loads((R/'malibu_beach/photo.json').read_text())['frame']}
p['line']=json.loads((R/'malibu_highway/plan.json').read_text())['line']
p['wide']=18.0; p['step']=.075
t=time.time()
c,first=worn.kept(p,Path('.'),Path('.')); print(c.shape,first,time.time()-t,flush=True)
m,by,ok=worn.straightened(c,p,p['step'],p['wide'])
np.save('moved.npy',m.astype('u1')); print(m.shape,by.min(),by.max(),time.time()-t)
