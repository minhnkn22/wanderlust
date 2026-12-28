from common import *
import numpy as np
from PIL import Image,ImageDraw
P=np.load("pw/up.npy").astype("f8")
def side(a,b,name,wide=2.2,up=22,k=9):
    a,b=np.array(a,float),np.array(b,float); L=np.hypot(*(b-a)); u=(b-a)/L; w=np.array([-u[1],u[0]])
    v=P[:,:2]-a; s=v@u; o=v@w; m=(s>-2)&(s<L+2)&(abs(o)<wide); s,o,h=s[m],o[m],P[m][:,2]
    im=Image.new("RGB",(int((L+4)*k),int((up+4*wide+2)*k))); d=ImageDraw.Draw(im)
    for x,y,z in zip(s,o,h):
        c=tuple(int(q) for q in (255*(y+wide)/2/wide,200,255*(wide-y)/2/wide)); p=((x+2)*k,(up-z)*k); d.ellipse((p[0]-1.5,p[1]-1.5,p[0]+1.5,p[1]+1.5),fill=c)
        if z>7: q=((x+2)*k,(up+2+(y+wide))*k); d.point(q,fill=(255,255,255) if z>10 else (120,160,255))
    for g in range(0,int(L),10): d.text(((g+2)*k,0),str(g),fill="white"); 
    for g in range(0,up,5): d.line((0,(up-g)*k,im.size[0],(up-g)*k),fill=(50,50,50))
    im.save(name); print(name,im.size,L)
side((-385,-1044),(-174,-1249),"nb.png",3,20,6.5)
side((215,993),(178,1019),"c23.png",3,20,14)
side((-432,-996),(-380,-1024),"oly.png",3,20,14)
