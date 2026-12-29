# pull.py KEY: the ground along a street's line, 0.25 m along, 0.1 m across, from the laser: pulled/KEY.npz h (cm int16, 32767 none), step
from common import *
from points import square
from scipy import ndimage
from scipy.spatial import cKDTree
key=sys.argv[1]; HALF=float(sys.argv[2]) if len(sys.argv)>2 else 32; p=np.array(json.load(open("lines.json"))[key]); L=LineString(p); s_=np.r_[0,np.cumsum(np.hypot(*np.diff(p,axis=0).T))]
A,B=.25,.1; n,m=int(L.length/A),int(2*HALF/B); tot=np.zeros((n,m)); cnt=np.zeros((n,m)); hi=np.zeros((n,m),"f4"); 
s=np.arange(0,L.length,.5); c=np.stack([np.interp(s,s_,p[:,k]) for k in(0,1)],-1); t=np.gradient(c,axis=0); t/=np.hypot(*t.T)[:,None]; tree=cKDTree(c); a,b,cc,d=L.buffer(HALF).bounds
for i in range(int(a//128),int(cc//128)+1):
    for j in range(int(b//128),int(d//128)+1):
        if box(i*128,j*128,i*128+128,j*128+128).distance(L)>HALF: continue
        q=square(i,j)
        if q is None: continue
        P,K,_=q; P=P[K==2] if key!="bridge" else P
        e,k=tree.query(P[:,:2],distance_upper_bound=HALF+1); g=np.isfinite(e); P,k=P[g],k[g]
        r=P[:,:2]-c[k]; S=s[k]+(r*t[k]).sum(1); O=r[:,0]*t[k,1]-r[:,1]*t[k,0]; u=(S/A).astype(int); v=((HALF-O)/B).astype(int); w=(u>=0)&(u<n)&(v>=0)&(v<m)
        np.add.at(tot,(u[w],v[w]),P[w,2]); np.add.at(cnt,(u[w],v[w]),1)
h=np.where(cnt>0,tot/np.maximum(cnt,1),np.nan)
def mean(a,w):   # mean of what is known over a window
    k=np.isfinite(a); return ndimage.uniform_filter(np.where(k,a,0),w,mode="nearest")/np.maximum(ndimage.uniform_filter(k.astype(float),w,mode="nearest"),1e-6),ndimage.uniform_filter(k.astype(float),w,mode="nearest")
f,q=mean(h,(9,4)); f[q<.06]=np.nan
step=np.full((n,m),np.nan); g=3; far=9     # up towards the left (smaller column) across 0.6 m, less the slope on either side
step[:,far:m-far]=(f[:,far-g:m-far-g]-f[:,far+g:m-far+g])-.5*((f[:,0:m-2*far]-f[:,far-g:m-far-g])+(f[:,far+g:m-far+g]-f[:,2*far:]))
os.makedirs("pulled",exist_ok=True); np.savez_compressed("pulled/%s.npz"%key,h=np.where(np.isnan(f),32767,np.round(f*100)).astype("i2"),step=np.where(np.isnan(step),0,np.clip(step*200,-127,127)).astype("i1"),half=HALF)
print(key,n,m,"known %.2f"%np.isfinite(f).mean())
