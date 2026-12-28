from homes import *
def grid(x0,z0,x1,z1,st,d):
    k=(d["x"]>x0)&(d["x"]<x1)&(d["z"]>z0)&(d["z"]<z1); d={n:v[k] for n,v in d.items()}; W=int((x1-x0)/st); H=int((z1-z0)/st); i=((d["x"]-x0)/st).astype(int).clip(0,W-1); j=((d["z"]-z0)/st).astype(int).clip(0,H-1)
    return d,W,H,j*W+i
if __name__=="__main__":
    x0,z0,x1,z1=map(float,sys.argv[1:5]); st=.25; d=np.load("pts1.npz"); d={n:d[n].astype(float) for n in d.files}; d,W,H,key=grid(x0,z0,x1,z1,st,d)
    g=soil(d); over=d["y"]-g(d["x"],d["z"]); m=(over<.25)&(d["nth"]==1); c=np.bincount(key[m],minlength=W*H); v=np.bincount(key[m],d["light"][m],W*H)/np.maximum(c,1); v[c==0]=np.nan; v=v.reshape(H,W)
    n_=ndimage.distance_transform_edt(np.isnan(v),return_distances=False,return_indices=True); light=ndimage.median_filter(v[tuple(n_)],3)
    lo,hi=np.nanpercentile(v,[2,98]); print(lo,hi)
    gx,gz=np.meshgrid(x0+(np.arange(W)+.5)*st,z0+(np.arange(H)+.5)*st); A=[photo(gx,gz,y) for y in ("y2020","y2022","y2024")]
    nd=[(a[...,3]-a[...,0])/(a[...,3]+a[...,0]+1) for a in A]
    f=lambda a:np.repeat((np.clip(a,0,1)*255).astype("u1")[...,None],3,-1)
    q=3; rows=[f((light-lo)/(hi-lo)),A[1][...,:3].clip(0,255).astype("u1"),f(nd[1]*1.6+.25),A[2][...,:3].clip(0,255).astype("u1")]
    ims=[Image.fromarray(r).resize((W*q,H*q),Image.BICUBIC) for r in rows]; o=Image.new("RGB",(W*q*2,H*q*2))
    for k,im in enumerate(ims): o.paste(im,((k%2)*W*q,(k//2)*H*q))
    o.save(sys.argv[5],quality=88); print(o.size)
