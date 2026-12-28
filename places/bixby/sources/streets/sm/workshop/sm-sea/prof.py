# heights of the 8 m grid across a street: prof.py KEY FROM TO STEP
import sys,json,numpy as np
from scipy.interpolate import RegularGridInterpolator as R
B='/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/sources/streets/sm/'
from tools.streets.town import Plane
from tools.streets.traced import Along
F=json.load(open(B+'ground.json'))['frame']; pl=Plane(F['at'][1],F['at'][0]); M=json.load(open(B+'kerbs_sea.json'))
h=np.load(B+'heights.npz'); H=h['height']; x=h['at'][0]+8*np.arange(H.shape[1]); z=h['at'][1]+8*np.arange(H.shape[0]); r=R((z,x),H)
L=Along([pl.metres(*p) for p in M['lines'][sys.argv[1]]]); a,b,c=map(float,sys.argv[2:5]); o=[float(v) for v in sys.argv[5].split(',')]
for s in np.arange(a,b,c):
    p=L.at(np.full(len(o),s),np.array(o)); print(int(s),np.round(r(p[:,::-1]),2))
