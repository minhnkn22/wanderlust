from cls import *
x0,z0,x1,z1=150,930,460,1270; st=.3; d=np.load("pts1.npz"); d={n:d[n].astype(float) for n in d.files}; d,W,H,key=grid(x0,z0,x1,z1,st,d)
o=np.lexsort((d["y"],key)); k=key[o]; e=np.r_[np.nonzero(np.diff(k))[0],len(k)-1]; v=np.full(W*H,np.nan); v[k[e]]=d["light"][o][e]; v=v.reshape(H,W); bad=np.isnan(v); n_=ndimage.distance_transform_edt(bad,return_distances=False,return_indices=True); L=ndimage.gaussian_filter(v[tuple(n_)],1.5); far=ndimage.distance_transform_edt(bad)<3
gx,gz=np.meshgrid(x0+(np.arange(W)+.5)*st,z0+(np.arange(H)+.5)*st)
hp=lambda a:a-ndimage.gaussian_filter(a,10)
for y in ("y2020","y2022","y2024"):
    a=hp(photo(gx,gz,y)[...,3]); b=hp(L); best=[]
    for i in range(-10,11):
        for j in range(-10,11):
            s=np.roll(a,(-j,-i),(0,1))[12:-12:3,12:-12:3]; m=far[12:-12:3,12:-12:3]; best.append((round(np.corrcoef(s[m],b[12:-12:3,12:-12:3][m])[0,1],4),round(i*st,1),round(j*st,1)))
    print(y,sorted(best)[-3:],[q for q in best if q[1]==0 and q[2]==0])
