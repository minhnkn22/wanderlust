import numpy as np
from scipy import ndimage
m=np.load('moved.npy',mmap_mode='r'); P=.075; W=18.
def red(side,lo=11.6,hi=13.5):
    a,b=(lo,hi) if side>0 else (-hi,-lo)
    c=np.asarray(m[round((W-b)/P):round((W-a)/P)]).astype('f4')+4
    r=np.log(c[...,0]/np.sqrt(c[...,1]*c[...,2])); r=ndimage.gaussian_filter(r,(.6,5))
    q=5; e=r-np.maximum(np.roll(r,q,0),np.roll(r,-q,0)); e[:q]=-1; e[-q:]=-1
    k=e.argmax(0); u=np.abs(b-(k+.5)*P)
    return e.max(0),u,c.mean((0,2))
if __name__=='__main__':
    for side in (1,-1):
        v,u,l=red(side); print(side,np.percentile(v,[10,50,75,90,95,99]).round(3))
        for t in (.05,.08,.12,.16):
            on=v>t; print(t,on.mean().round(3),np.percentile(u[on],[5,25,50,75,95]).round(2))
