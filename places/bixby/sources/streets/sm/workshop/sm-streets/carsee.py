from common import *
import numpy as np,shapely
from PIL import Image,ImageDraw
import sys as _s; _s.argv=["x"]
from postview import view
P=np.load("pw/up.npy"); cars=np.load("pw/cars.npy"); a=np.array([WAYS[0].project(shapely.Point(c[:2])) for c in cars]); d=np.array([WAYS[0].distance(shapely.Point(c[:2])) for c in cars]); print(np.histogram(a[d<25],np.arange(0,3751,250))[0])
O=Image.new("RGB",(1800,1800)); n=0
C=[c for c in cars]; cent=[]
for _ in range(4):
    best=max(cars,key=lambda c:sum(np.hypot(*(c[:2]-q[:2]))<30 for q in C)); cent.append(best[:2]); C=[q for q in C if np.hypot(*(q[:2]-best[:2]))>75]
for n,(cx,cz) in enumerate(cent[:2]):
    im,b=view(cx,cz,30,30); im=im.resize((900,900)); q=np.zeros((900,900,3),"u1"); m=(abs(P[:,0]-cx)<30)&(abs(P[:,1]-cz)<30)&(P[:,2]<2.7); u=((P[m][:,:2]-(cx-30,cz-30))*15).astype(int).clip(0,898); v=(P[m][:,2]/2.7*200+55).astype("u1")
    for e in(0,1): q[u[:,1]+e,u[:,0]]=np.c_[v,v,v]
    b=Image.fromarray(q)
    for t in (im,b):
        d_=ImageDraw.Draw(t)
        for c in cars:
            f=np.array([np.sin(c[2]),-np.cos(c[2])]); w=np.array([-f[1],f[0]]); d_.polygon([tuple((c[:2]+f*x*c[3]/2+w*e*c[4]/2-(cx-30,cz-30))*15) for x,e in((1,1),(1,-1),(-1,-1),(-1,1))],outline=(0,255,0))
    O.paste(im,(0,900*n)); O.paste(b,(900,900*n))
O.save("cars.jpg",quality=85); print(cent)
