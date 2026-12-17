"""Extract contact-relative articulations from CMU ASF/AMC. python3 art/gestures.py <cache>"""
from pathlib import Path
import sys, hashlib, json, urllib.request
import numpy as np
cache = Path(sys.argv[1])
cache.mkdir(parents=True, exist_ok=True)

def take(key, digest):
    file = cache / (key + '.amc')
    if not file.exists():
        urllib.request.urlretrieve('http://mocap.cs.cmu.edu/subjects/'+key.split('_')[0]+'/'+file.name, file)
    if hashlib.sha256(file.read_bytes()).hexdigest() != digest:
        raise ValueError('Unexpected capture bytes: ' + key)
    lines = file.read_text().splitlines()
    return lambda bone: np.array([line.split()[1:] for line in lines if line.startswith(bone+' ')], float)

# Take 113 turns before sitting. Crop to sagittal weight transfer. Remove
# endpoint attitude drift so either end can blend to the game's neutral pose.
a = take('113_15','b79c8ca94eb6b42c457780aac0bc13355144a2c56d2f3bec13ce666db9e3effa')
def relative(v):
    return v - np.linspace(v[0],v[-1],len(v))
def chair(start,end):
    idx = np.linspace(start,end,49).round().astype(int)
    root = a('root')[idx]
    height = root[:,1]
    sit = np.maximum.accumulate(np.clip((height-height[0])/(height[-1]-height[0]),0,1))
    pitch = relative(root[:,3]+sum(a(j)[idx,0] for j in ('lowerback','upperback','thorax')))
    tilt = relative(root[:,5]+a('lowerback')[idx,2])
    neck = relative(sum(a(j)[idx,0] for j in ('lowerneck','upperneck','head')))
    return np.c_[sit,np.radians(np.c_[pitch,tilt,neck])].round(5).tolist()
b = take('13_08','b3e9f75aa1c6e40deccbcb9125c0717a5811405e1f69217f565285ffbdebc1fb')
sip = sum(b(j)[376:737:9] for j in ('lowerneck','upperneck','head'))
out = dict(sit=chair(135,375),rise=chair(735,495),sip=np.radians(np.array([relative(col) for col in sip.T]).T).round(5).tolist())
(Path(__file__).resolve().parents[1]/'src/data/gestures.json').write_text(json.dumps(out,separators=(',',':'))+'\n')
