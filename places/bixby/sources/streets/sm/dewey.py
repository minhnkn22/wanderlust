"""The survey of the bend of Dewey Street as heights for the town's ground: dewey.py GROUND.npy OUT.npz THIS_FOLDER. It also writes the ring of the hole into ground.json and changes.json. Smoothed over 1.5 m, so that a grid of 8 m does not catch a kerb."""
import sys, json, numpy as np
from scipy.ndimage import gaussian_filter
y=np.load(sys.argv[1]).astype(float)
o=np.array([436.5965,1229.8561]); step=150/y.shape[0]
y=gaussian_filter(y,1.5/step,mode="nearest")[::4,::4]
np.savez_compressed(sys.argv[2],height=np.pad(y,((0,1),(0,1)),mode="edge").astype("f4"),at=o-75,step=step*4)
lon,lat,E,N=-118.461037,34.0207775,92362.28680743914,110922.76133504452
ll=lambda h:[[round(lon+(o[0]+a)/E,7),round(lat-(o[1]+b)/N,7)] for a,b in ((-h,-h),(h,-h),(h,h),(-h,h))]
S=sys.argv[3]
g=json.load(open(S+'/ground.json'));g['level']=[l for l in g['level'] if 'heights' not in l]+[{"about":"The bend of Dewey Street, as its own laser survey has it","ring":ll(74),"heights":"dewey.npz","ease":40}]
json.dump(g,open(S+'/ground.json','w'),indent=1,ensure_ascii=False)
c=json.load(open(S+'/changes.json'));c['holes']=[ll(75)];c['about']=c['about'].split(' The bend of Dewey')[0]+" The bend of Dewey Street, 150 m square, brings its own ground, streets and houses."
json.dump(c,open(S+'/changes.json','w'),indent=1,ensure_ascii=False)
