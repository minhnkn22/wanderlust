import numpy as np,json
from PIL import Image
z=np.load("s7/homes_photo.npz"); print(z.files, z["step"], z["y2022"].shape)
q=np.load("s7/homes_points.npz"); print(q.files,[q[k].shape for k in q.files])
zero=np.array([-167.,-605.75]); w=np.array([.95578,-.29409]); w/=np.hypot(*w); s_=np.array([-w[1],w[0]])
a,st=z["at"],float(z["step"]); N=1500; k=.06
ss,oo=np.meshgrid((np.arange(N)-N/2)*k,(np.arange(1000)-500)*k)
P=zero+ss[...,None]*w+oo[...,None]*s_; im=z["y2022"]
i=((P[...,0]-.6-a[0])/st).astype(int); j=((P[...,1]-.7-a[1])/st).astype(int)
ok=(i>=0)&(j>=0)&(i<im.shape[2])&(j<im.shape[1]); print(ok.mean())
out=np.moveaxis(im[:3,j.clip(0,im.shape[1]-1),i.clip(0,im.shape[2]-1)],0,2); Image.fromarray(out.astype("u1")).save("bridge.jpg",quality=92)
key=[f for f in q.files if q[f].ndim==2][0] if any(q[f].ndim==2 for f in q.files) else None
if key:
    p=q[key]; p=p if p.shape[1]<p.shape[0] else p.T; print(p[:3])
    d=p[:,[0,2]]-zero if p.shape[1]>2 and abs(np.median(p[:,1])-50)<20 else p[:,:2]-zero; y=p[:,1] if abs(np.median(p[:,1])-50)<20 else p[:,2]
    s,o=d@w,d@s_; m=(abs(s)<60)&(abs(o)<27); np.savez("bridge_pts.npz",s=s[m],o=o[m],y=y[m]); print(m.sum())
    for side in (-1,1):
        for b in np.arange(18,25,.25):
            n=m&(abs(o*side-b-.125)<.125)&(abs(s)<14)
            if n.sum()>3: print(side,b,n.sum(),np.percentile(y[n],[5,50,95,100]).round(2))
