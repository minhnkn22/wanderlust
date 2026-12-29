# how much of the picture from above is crown, against the circles that the rows ask for
from cover import *
S=json.load(open(R+"tests/streets_views.json")); H=2*90*np.tan(np.radians(29)); V=H*16/9
rows=np.array([[r[0],r[1],r[2],(r[3] or r[2]*2*s[b["kinds"][int(r[4])]]["reach"]/s[b["kinds"][int(r[4])]]["height"])] for r in t])
for n in "0500 1000 2000 2500 3000".split():
    x,y,z,a,c=S[n]; cx,cz=x+a*20,z+c*20
    im=np.asarray(Image.open("shots/%s_above_fp.jpg"%n).convert("RGB"),float); hh,ww=im.shape[:2]
    r_,g_,b_=np.moveaxis(im,-1,0); leaf=(g_>b_*1.25)&(g_+r_+b_<330)&(g_>=r_*.95)
    m=np.zeros((hh,ww),bool); jj,ii=np.mgrid[:hh,:ww]
    for X,Z,T,W_ in rows:
        k=90/(90-T*.75); u,v=((X-cx)*k+V/2)/V*ww,((Z-cz)*k+H/2)/H*hh; q=W_/2*k/V*ww
        if -50<u<ww+50 and -50<v<hh+50: m|=np.hypot(ii-u,jj-v)<q
    print(n,"leaf pixels %.3f circles %.3f leaf inside circles %.2f"%(leaf.mean(),m.mean(),leaf[m].mean()))
