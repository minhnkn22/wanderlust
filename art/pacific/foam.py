"""Tileable foam density, bubble walls and wind ripples for the coastal shader."""
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter,map_coordinates
from scipy.spatial import cKDTree

rng=np.random.default_rng(614)
n=768
y,x=np.mgrid[:n,:n]/n
def noise(scale):
    a=gaussian_filter(rng.normal(size=x.shape),scale,mode='wrap')
    return a/a.std()
def fractal():
    return sum((.6**i)*noise(45/(2**i)) for i in range(7))
u=x+fractal()*.022
v=y+fractal()*.022
def cells(size):
    t=cKDTree(rng.random((size*size,2)),boxsize=1)
    q=t.query(np.stack([u%1,v%1],axis=-1),k=2)[0]*size
    return np.exp(-(q[:,:,1]-q[:,:,0])*11)
froth=fractal()*.146+.48
net=cells(16)*.69+cells(54)*.53+noise(.83)*.077+.078
ripples=gaussian_filter(rng.normal(size=x.shape),[1.25,6],mode='wrap')
ripples=map_coordinates(ripples,[v*n,u*n],order=1,mode='grid-wrap')
o=np.stack([froth,net,.5+ripples/ripples.std()*.16],axis=-1)
Image.fromarray((np.clip(o,0,1)*255).astype('uint8')).save('src/assets/spindrift.webp',lossless=True,method=6)
