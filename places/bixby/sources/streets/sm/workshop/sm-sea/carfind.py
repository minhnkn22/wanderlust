# parked cars out of NAIP 2022 along WAY: carfind.py -> cars_shore.json, carfind.png. Bands [s0,s1,off]
from common import *; from PIL import Image,ImageDraw
from scipy.ndimage import map_coordinates as mc,uniform_filter1d as u,median_filter,label,find_objects,uniform_filter
d=W+'photo/naip2022/'; F=6; cache={}
def tile(i,j):
    if (i,j) not in cache:
        p=d+f'{i}_{j}.webp'; cache[i,j]=np.asarray(Image.open(p).convert('RGB')) if os.path.exists(p) else None
    return cache[i,j]
def strip(s0,s1,wide=18):
    ss=np.arange(s0,s1,1/F); c=np.array([WAY.interpolate(s).coords[0] for s in ss]); t=u(np.gradient(c,axis=0),60,axis=0); t/=np.hypot(*t.T)[:,None]; r=np.c_[-t[:,1],t[:,0]]
    o=np.arange(-wide,wide,1/F); X=c[None,:,0]+o[:,None]*r[None,:,0]; Z=c[None,:,1]+o[:,None]*r[None,:,1]; I=np.zeros((*X.shape,3),'f4'); ii=np.floor(X/64).astype(int); jj=np.floor(Z/64).astype(int)
    for a,b in set(zip(ii.ravel(),jj.ravel())):
        g=tile(a,b); m=(ii==a)&(jj==b)
        if g is None: continue
        I[m]=np.stack([mc(g[...,k].astype(float),[(Z[m]/64-b)*128-.5,(X[m]/64-a)*128-.5],order=1,mode='nearest') for k in range(3)],-1)
    return ss,o,I,c,t,r
BANDS=json.loads(sys.argv[1]) if len(sys.argv)>1 else [[3640,4440,-9.8],[3640,4440,5.9],[4460,4840,-5.0],[4840,5090,-6.0],[4460,4760,11.2],[4760,5090,9.9]]
cars=[]; pics=[]
for s0,s1,off in BANDS:
    ss,o,I,c,t,r=strip(s0,s1); m=(abs(o-off)<.75); b=I[m].mean(0); base=np.stack([median_filter(b[:,k],F*45,mode='nearest') for k in range(3)],-1)
    e=abs(b-base).max(1); on=uniform_filter(np.float32(e>13),F//2)>.5; n,_=label(np.convolve(on,np.ones(5),'same')>0)
    for sl in find_objects(n):
        long=(sl[0].stop-sl[0].start)/F
        if long<2.8: continue
        many=max(1,round(long/5.9))
        if many>3: continue
        for k in range(many):
            q=int(sl[0].start+(k+.5)*(sl[0].stop-sl[0].start)/many); seg=b[int(q-F*1.5):int(q+F*1.5)].mean(0); cars.append({"s":float(ss[q]),"off":off,"rgb":seg.round().tolist(),"long":round(long/many,1)})
for s0 in range(3640,5090,300):
    ss,o,I,*_=strip(s0,s0+300); im=Image.fromarray(I.clip(0,255).astype('u1')); D=ImageDraw.Draw(im)
    for a in cars:
        if s0<=a['s']<s0+300: x=(a['s']-s0)*F; y=(a['off']+18)*F; D.rectangle([x-14,y-7,x+14,y+7],outline=(255,0,0))
    pics.append(np.asarray(im))
Image.fromarray(np.concatenate(pics)).save('carfind.png'); json.dump(cars,open('cars_shore.json','w')); print(len(cars),[(b,sum(a['off']==b[2] and b[0]<=a['s']<b[1] for a in cars)) for b in BANDS])
