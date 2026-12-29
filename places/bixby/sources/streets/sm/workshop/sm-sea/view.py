# view.py OUT KEY FROM TO [HALF] [what]: photograph pulled straight with the laser's steps beside it, 160 m a row, left side up
import sys
from common import *
from scipy import ndimage
from PIL import Image,ImageDraw
c={}
def get(x,z,kinds=("noaa","naip2022")):
    out=np.zeros(x.shape+(3,),"f4"); i,j=np.floor(x/64).astype(int),np.floor(z/64).astype(int)
    for a,b in set(zip(i.ravel(),j.ravel())):
        for k in kinds:
            f=W+f"photo/{k}/{a}_{b}.webp"
            if f not in c: c[f]=np.asarray(Image.open(f).convert("RGB"),"f4") if os.path.exists(f) else None
            im=c[f]
            if im is None: continue
            m=(i==a)&(j==b); n=im.shape[0]
            got=np.stack([ndimage.map_coordinates(im[...,q],[(z[m]-b*64)/64*n-.5,(x[m]-a*64)/64*n-.5],order=1,mode="nearest") for q in range(3)],-1)
            if (got.max(-1)<9).mean()>.3: continue
            out[m]=got; break
    return out
class Street:
    def __init__(self,key):
        self.p=np.array(json.load(open(W+"lines.json"))[key]); self.s=np.r_[0,np.cumsum(np.hypot(*np.diff(self.p,axis=0).T))]; d=np.load(W+"pulled/%s.npz"%key); self.h=d["h"].astype("f4"); self.h[self.h>32000]=np.nan; self.h/=100; self.step=d["step"]/200.; self.half=float(d["half"])
        w=np.diff(self.p,axis=0); w=np.vstack([w[:1],w[:-1]+w[1:],w[-1:]]); self.w=w/np.hypot(*w.T)[:,None]
    def at(self,s,o):
        s,o=np.broadcast_arrays(np.asarray(s,float),np.asarray(o,float)); w=np.stack([np.interp(s,self.s,self.w[:,k]) for k in(0,1)],-1); w/=np.hypot(w[...,0],w[...,1])[...,None]
        return np.stack([np.interp(s,self.s,self.p[:,k]) for k in(0,1)],-1)+np.stack([w[...,1],-w[...,0]],-1)*o[...,None]
def rows(st,f,t,half,px=10,long=160,kinds=("noaa","naip2022"),relief=True,marks=None):
    out=[]
    for a in np.arange(f,t,long):
        S,O=np.meshgrid(np.arange(a,min(a+long,t),1/px),np.arange(half,-half,-1/px)); q=st.at(S,O); im=np.clip(get(q[...,0],q[...,1],kinds)*1.2,0,255)
        layers=[im]
        if relief:
            u=np.clip((S/.25).astype(int),0,st.step.shape[0]-1); v=np.clip(((st.half-O)/.1).astype(int),0,st.step.shape[1]-1); e=st.step[u,v]; h=st.h[u,v]
            g=np.full(S.shape+(3,),235.,"f4"); g[np.isnan(h)]=(190,205,225); g[...,1]-=np.clip(np.abs(e)*1500,0,235); g[...,2]-=np.clip(e*1500,0,235); g[...,0]-=np.clip(-e*1500,0,235); layers.append(np.clip(g,0,255))
        for L in layers:
            I=Image.fromarray(L.astype("u1")); d=ImageDraw.Draw(I)
            for m in range(-int(half)//5*5,int(half)+1,5): d.line([(0,(half-m)*px),(I.width,(half-m)*px)],fill=(255,220,0) if m==0 else (150,150,40)); d.text((1,(half-m)*px-5),str(m),fill=(255,0,255))
            for m in range(int(a//10+1)*10,int(min(a+long,t)),10): d.line([((m-a)*px,0),((m-a)*px,7)],fill=(255,0,0)); d.text(((m-a)*px+2,0),str(m),fill=(255,0,0))
            if marks: marks(d,lambda s,o:((s-a)*px,(half-o)*px),a,min(a+long,t))
            out.append(I)
    return out
def sheet(out,R):
    w=max(r.width for r in R); y=0; I=Image.new("RGB",(w,sum(r.height+4 for r in R)))
    for r in R: I.paste(r,(0,y)); y+=r.height+4
    I.save(out,quality=88); print(I.size)
if __name__=="__main__":
    out,key,f,t=sys.argv[1],sys.argv[2],float(sys.argv[3]),float(sys.argv[4]); half=float(sys.argv[5]) if len(sys.argv)>5 else 18; sheet(out,rows(Street(key),f,t,half))
