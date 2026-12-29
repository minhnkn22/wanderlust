from carsfind import *
from PIL import Image,ImageDraw
g=np.asarray(Image.open("pw/seen.png"))[...,3]/255.; C0=(-660,-1424)
def green(x,z): return g[int(z-C0[1]),int(x-C0[0])]
from posts_find import outl
hm=json.load(open(R+"sources/streets/sm/houses_measured.json"))["houses"]; HO=shapely.union_all([q for o_ in hm for q in outl(o_,.3)]); shapely.prepare(HO)
cars=[]
for k,sl in enumerate(ndimage.find_objects(lab)):
    c=lab[sl]==k+1
    if c.sum()<70: continue
    jj,ii=np.nonzero(c); X=x0+(sl[1].start+ii+.5)*s; Z=z0+(sl[0].start+jj+.5)*s
    r=shapely.MultiPoint(np.c_[X,Z]).minimum_rotated_rectangle; q=np.array(r.exterior.coords); a,b=q[1]-q[0],q[2]-q[1]; la,lb=np.hypot(*a)+s,np.hypot(*b)+s
    if la<lb: a,b,la,lb=b,a,lb,la
    d=a/np.hypot(*a); mid=q[:4].mean(0); tt=top[sl][c]; hh=np.percentile(tt[tt>0],95); fill=c.sum()*s*s/(la*lb); on=onroad(X,Z).mean(); e=ed(mid[:1],mid[1:])[0]; way=WAY.distance(shapely.Point(mid)); gr=np.median([green(*p) for p in zip(X[::7],Z[::7])])
    if way>29 or HO.contains(shapely.Point(mid)) or not 1.15<hh<2.68: continue
    kerbside=on>.45
    if kerbside:
        if e>3.3 or not 1.4<lb<2.75 or la<3.4 or fill<.6: continue
    else:
        # a yard or a car park: only what is a car beyond doubt
        if not(3.9<la<6.1 and 1.6<lb<2.4 and fill>.76 and hh<2.25 and gr<.12): continue
    n=max(1,round((la+.5)/5.4)) if la>6.7 else 1
    for u in range(n):
        p=mid+d*((u+.5)/n-.5)*la; cars.append([*p,np.arctan2(d[0],-d[1]),la/n-(.5 if n>1 else 0),lb,hh,int(kerbside),way])
cars=np.array(cars)
if __name__=="__main__":
    print(len(cars),"kerb",(cars[:,6]==1).sum(),"yard",(cars[:,6]==0).sum()); np.save("pw/cars.npy",cars)
    from postview import view
    O=Image.new("RGB",(1800,1800))
    for n,(cx,cz) in enumerate([(120,900),(-330,-1100),(60,-420),(-180,-600)]):
        im,b=view(cx,cz,45,10); q=np.asarray(b).copy(); m=(abs(P[:,0]-cx)<45)&(abs(P[:,1]-cz)<45)&(P[:,2]<2.7); u=((P[m][:,:2]-(cx-45,cz-45))*10).astype(int).clip(0,899); v=(P[m][:,2]/2.7*200+55).astype("u1")
        q[u[:,1],u[:,0]]=np.c_[v,v,v]; b=Image.fromarray(q); d_=ImageDraw.Draw(b)
        for c in cars:
            f=np.array([np.sin(c[2]),-np.cos(c[2])]); w=np.array([-f[1],f[0]]); pts=[tuple((c[:2]+f*a*c[3]/2+w*e*c[4]/2-(cx-45,cz-45))*10) for a,e in((1,1),(1,-1),(-1,-1),(-1,1))]; d_.polygon(pts,outline=(0,255,0) if c[6] else (255,0,255))
        O.paste(b,(n%2*900,n//2*900))
    O.save("cars.jpg",quality=85)
