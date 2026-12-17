"""Measure transverse sections of the two CC0 MPFB body targets used for the portraits.
Run python3 art/frames.py path/to/base.obj path/to/targets with male.gz and female.gz."""
from pathlib import Path
import sys, hashlib, json
import numpy as np

def checked(path, digest):
    if hashlib.sha256(path.read_bytes()).hexdigest()!=digest:
        raise ValueError(str(path))
    return path

data=checked(Path(sys.argv[1]),json.loads(Path('art/driver-inputs.json').read_text())['base.obj']['sha256']).read_text()
verts=np.array([l.split()[1:] for l in data.splitlines() if l.startswith('v ')], float)
edges=set()
for line in data.split('g body\n')[1].split('g helper-tights')[0].splitlines():
    if not line.startswith('f '):continue
    ids=[int(t.split('/')[0])-1 for t in line.split()[1:]]
    for a,b in zip(ids,ids[1:]+ids[:1]): edges.add(tuple(sorted([a,b])))
a,b=np.array(sorted(edges)).T
result={}
for kind,sha in [('male','0928ed8b9f08f60afb9884cf9e9f33a939ed3a85d7f136de9ccc88a76981d6d7'),('female','ee17da733288434e5b6fa120497f1fa6e72bf7faad5d694b0431d7275139170d')]:
    v=verts.copy()
    t=np.loadtxt(checked(Path(sys.argv[2])/(kind+'.gz'),sha))
    v[t[:,0].astype(int)]+=t[:,1:]
    def joint(name):
        ids={int(t.split('/')[0])-1 for l in data.split('g joint-'+name+'\n')[1].split('\ng ')[0].splitlines() if l.startswith('f ') for t in l.split()[1:]}
        return v[sorted(ids)].mean(0)
    pelvis,shoulder=joint('pelvis'),joint('l-shoulder')
    result[kind]=rows=[]
    # Retarget the interval from pelvis to shoulder onto the player rig.
    for h in [.93,.98,1.03,1.08,1.12,1.16,1.185,1.21,1.24,1.27]:
        u=(h-.93)/.345
        y=pelvis[1]*(1-u)+shoulder[1]*u
        m=(v[a,1]>y)!=(v[b,1]>y)
        p,q=v[a[m]],v[b[m]]
        s=p+(q-p)*((y-p[:,1])/(q[:,1]-p[:,1]))[:,None]
        s=s[np.abs(s[:,0])<shoulder[0]]
        # Horizontal decimetres. Remove rest-pose sway around the spine.
        rows.append([h, round(s[:,0].max()/10,5), round(np.ptp(s[:,2])/20,5)])
Path('src/data/frames.json').write_text(json.dumps(result,indent=2)+'\n')
print(result)
