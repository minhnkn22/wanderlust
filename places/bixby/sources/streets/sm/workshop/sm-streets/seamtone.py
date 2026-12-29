import json,numpy as np,os,sys
from common import *
from PIL import Image
r=np.array(json.load(open(R+"tests/streets_route.json"))["at"]).reshape(-1,2)
S=json.load(open(R+"tests/streets_views.json")); x,y,z,a,b=S["0095"]; cx,cz=x+a*20,z+b*20; H=2*90*np.tan(np.radians(29)); V=H*16/9
im=np.asarray(Image.open("shots/0095_above_fp.jpg").convert("RGB"),float); h,w=im.shape[:2]
lin=lambda c:(c/255)**2.2
def at(px,pz):  # flat ground assumed near the eye's height
    return (px-cx+V/2)/V*w,(pz-cz+H/2)/H*h
def naip(px,pz):
    i,j=int(px//64),int(pz//64); f="photo/naip2022/%d_%d.webp"%(i,j)
    if not os.path.exists(f): return None
    g=np.asarray(Image.open(f).convert("RGB"),float); n=g.shape[0]; u,v=int((px-i*64)/64*n),int((pz-j*64)/64*n); return np.median(g[max(v-1,0):v+2,max(u-1,0):u+2].reshape(-1,3),0)
for k in range(0,60,2):
    p,q=r[k],r[k+1]; d=(q-p)/np.hypot(*(q-p)); n=np.array([-d[1],d[0]])
    row=[]
    m=p
    u,v=at(*m); inside=abs(p[0]-436.6)<75 and abs(p[1]-1229.86)<75
    c=np.median(im[int(v)-4:int(v)+5,int(u)-4:int(u)+5].reshape(-1,3),0) if 5<u<w-5 and 5<v<h-5 else None
    print(k*5,"square" if inside else "town  ",None if c is None else (c.round(),lin(c).mean().round(3)),"naip",naip(*m))
