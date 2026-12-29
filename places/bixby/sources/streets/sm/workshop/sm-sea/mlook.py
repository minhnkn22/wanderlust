# mlook.py: points 4.8..7.6 m (orange to red) and lamps 8..12 (cyan), uprights 1..4.6 (green) over the photograph
import sys; from common import *
from points import around; from view import get; from tools.measuring import canopy; from PIL import Image,ImageDraw
def pts(s,R=36):
    c=np.array(WAY.interpolate(s).coords[0]); p,k=around(c[0]-R-6,c[1]-R-6,c[0]+R+6,c[1]+R+6); at=c-R-8; g=k==2; n=int(2*R+17)
    low=canopy.surface(p[g,0],p[g,1],p[g,2],at,1.0,(n,n)); a=(p[:,:2]-at).round().astype(int).clip(0,n-1); h=p[:,2]-low[a[:,1],a[:,0]]
    return c,np.c_[p[:,:2],h][(k!=2)&(k!=7)&(k!=18)&(h>.7)&(h<13)]
def draw(s,R=30,px=16,rows=(),lines=True):
    c,q=pts(s); gx,gz=np.meshgrid(c[0]-R+np.arange(2*R*px)/px,c[1]-R+np.arange(2*R*px)/px); im=np.clip(get(gx,gz)*.8,0,255)
    for lo,hi,col in((1.2,4.4,(0,220,0)),(4.8,7.6,(255,60,0)),(7.8,12,(0,230,255))):
        v=q[(q[:,2]>lo)&(q[:,2]<hi)]; i=((v[:,0]-c[0]+R)*px).astype(int); j=((v[:,1]-c[1]+R)*px).astype(int)
        for a in(0,1):
            for b in(0,1): m=(i>=0)&(j>=0)&(i<2*R*px-1)&(j<2*R*px-1); im[j[m]+a,i[m]+b]=col
    I=Image.fromarray(im.astype("u1")); d=ImageDraw.Draw(I)
    for g in range(-R,R+1,5): t=(g+R)*px; d.line([(t,0),(t,6)],fill=(255,255,0)); d.text((t+1,6),"%d"%(c[0]+g),fill=(255,255,0)); d.line([(0,t),(6,t)],fill=(255,255,0)); d.text((8,t-5),"%d"%(c[1]+g),fill=(255,255,0))
    T=lambda x,z:((x-c[0]+R)*px,(z-c[1]+R)*px)
    for n,(x,z,a,b,l,r) in enumerate(rows): d.line([T(x,z),T(x+a*l,z+b*l)],fill=(255,0,255),width=2); d.ellipse([*np.array(T(x,z))-6,*np.array(T(x,z))+6],outline=(255,0,255),width=3)
    d.text((40,20),str(s),fill=(255,0,0)); return I
if __name__=="__main__":
    out=sys.argv[1]; L=[draw(int(s)) for s in sys.argv[2:]]; S=Image.new("RGB",(L[0].width*2,L[0].height*((len(L)+1)//2))); [S.paste(I,(i%2*I.width,i//2*I.height)) for i,I in enumerate(L)]; S.save(out,quality=85)
