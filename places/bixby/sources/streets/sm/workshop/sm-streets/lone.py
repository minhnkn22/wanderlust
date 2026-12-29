from common import *
import numpy as np
from scipy.spatial import cKDTree
from PIL import Image,ImageDraw
P=np.load("pw/up.npy").astype("f8"); Q=P[P[:,2]>6.8]; t=cKDTree(Q); n2=np.array([len(x) for x in t.query_ball_point(Q,2.0)]); D=n2
low=cKDTree(P[(P[:,2]>4)&(P[:,2]<30)]); 
F=Q[D<22]; 
# a wire runs on: within 7 m there are others on one straight line with it
tf=cKDTree(F); keep=np.zeros(len(F),bool); dirs=np.zeros((len(F),2))
for i,n in enumerate(tf.query_ball_point(F,15.0)):
    v=F[n]-F[i]; r=np.hypot(v[:,0],v[:,1]); k=r>.5
    if k.sum()<6: continue
    a=np.arctan2(v[k,1],v[k,0])%np.pi; best=0
    for th in np.arange(0,np.pi,np.pi/90):
        u=np.array([np.cos(th),np.sin(th)]); s=v[:,:2]@u; w=abs(v[:,0]*-u[1]+v[:,1]*u[0]); kk=(w<.18)&(abs(v[:,2])<.12*abs(s)+.35); c=len(set((s[kk]//2.0).astype(int)))
        if c>best: best=c; bu=u
    if best>=8: keep[i]=True; dirs[i]=bu
W_=F[keep]; print(len(F),len(W_)); np.save("pw/wirepts.npy",np.c_[W_,dirs[keep]])
x0,z0,x1,z1=-560,-1330,560,1330; k=1.4
def pic(z0,z1,name):
    k=1.7; im=Image.new("RGB",(int((x1-x0)*k),int((z1-z0)*k)),(0,0,0)); d=ImageDraw.Draw(im)
    for w in WAYS: d.line([((a-x0)*k,(b-z0)*k) for a,b in w.coords],fill=(90,90,90),width=2)
    for x,z,h in W_[np.argsort(W_[:,2])]:
        if z0<z<z1: u,v=(x-x0)*k,(z-z0)*k; c=(80,160,255) if h<9 else (255,200,0) if h<11.5 else (255,60,60); d.rectangle((u,v,u+1,v+1),fill=c)
    for g in range(-500,600,100): d.text(((g-x0)*k,2),str(g),fill="white")
    for g in range(int(z0//100)*100+100,int(z1),100): d.text((2,(g-z0)*k),str(g),fill="white")
    im.save(name)
pic(-1330,-150,"w1.png"); pic(-150,1330,"w2.png")
