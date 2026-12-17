"""Run with HM08 source directory, then directory of MPFB targets (.gz).
Targets expressed in metres × 100000 on the split UV head, shared by all faces."""
from pathlib import Path
import numpy as np,sys,zlib,hashlib,json
data=(Path(sys.argv[1])/'base.obj').read_text()
v=np.array([l.split()[1:] for l in data.splitlines() if l.startswith('v ')],float)
points={}
for l in data.split('g body\n')[1].split('g helper-tights')[0].splitlines():
 if not l.startswith('f '):continue
 f=[tuple(int(x)-1 for x in a.split('/')) for a in l.split()[1:]]
 if min(v[x][1] for x,_ in f)<5.77:continue
 for k in f:points.setdefault(k,len(points))
groups=['chin-width-incr','chin-height-incr','chin-prominent-incr','l-cheek-bones-incr r-cheek-bones-incr','l-cheek-volume-incr r-cheek-volume-incr','nose-scale-horiz-incr','nose-scale-depth-incr','mouth-scale-horiz-incr','mouth-upperlip-volume-incr mouth-lowerlip-volume-incr','mouth-angles-up','l-eye-height2-incr r-eye-height2-incr','l-eye-corner1-up r-eye-corner1-up','eyebrows-angle-up','eyebrows-trans-up','head-age-incr']
bank=[]
manifest=json.loads(Path('art/mpfb-targets.json').read_text())
for group in groups:
 d=np.zeros_like(v)
 for target in group.split():
  root=Path(sys.argv[2])
  asset=manifest['files'][target]
  file=root/asset['path']
  if not file.exists():file=root/(target+'.gz')
  assert hashlib.sha256(file.read_bytes()).hexdigest()==asset['sha256'],target
  t=np.loadtxt(file)
  d[t[:,0].astype(int)]+=t[:,1:]
 bank.append(d[[i for i,j in points]])
print(len(points))
Path('src/assets/sculpt.bin').write_bytes(zlib.compress(np.round(np.array(bank)*10300).astype('<i2').tobytes(),9))
