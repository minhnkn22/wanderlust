# strips.py OUT line.json|route FROM TO [kind] [HALF]: the photograph pulled straight, 160 m a row, left side up, with rulers and the town's present kerbs
import sys
from common import *
from scipy import ndimage
from PIL import Image,ImageDraw
import shapely
from shapely.geometry import Point
def shot(kind):
    c={}
    def get(x,z):
        out=np.zeros(x.shape+(3,),"f4"); n=None
        i,j=np.floor(x/64).astype(int),np.floor(z/64).astype(int)
        for a,b in set(zip(i.ravel(),j.ravel())):
            for k in ([kind] if kind!="best" else ["noaa","naip2022"]):
                f=W+f"photo/{k}/{a}_{b}.webp"
                if f not in c: c[f]=np.asarray(Image.open(f).convert("RGB"),"f4") if os.path.exists(f) else None
                im=c[f]
                if im is None: continue
                m=(i==a)&(j==b); n=im.shape[0]
                got=np.stack([ndimage.map_coordinates(im[...,q],[(z[m]-b*64)/64*n-.5,(x[m]-a*64)/64*n-.5],order=1,mode="nearest") for q in range(3)],-1)
                if (got.max(-1)<9).mean()>.3: continue
                out[m]=got; break
        return out
    return get
def pull(line,s0,s1,half,step,get):
    s=np.arange(s0,s1,step); 
    p=np.array([line.interpolate(v).coords[0] for v in s]); a=np.array([line.interpolate(max(v-4,0)).coords[0] for v in s]); b=np.array([line.interpolate(min(v+4,line.length)).coords[0] for v in s])
    t=b-a; t/=np.linalg.norm(t,axis=1)[:,None]; left=np.stack([t[:,1],-t[:,0]],-1)
    o=np.arange(half,-half,-step); q=p[None]+o[:,None,None]*left[None]
    return get(q[...,0],q[...,1]),p,left
if __name__=="__main__":
    out,src,f,t=sys.argv[1],sys.argv[2],float(sys.argv[3]),float(sys.argv[4]); kind=sys.argv[5] if len(sys.argv)>5 else "best"; half=float(sys.argv[6]) if len(sys.argv)>6 else 16
    line=WAYS[0] if src=="route" else (WAYS[1] if src=="back" else LineString(json.load(open(src))))
    roads=[r for r in json.load(open("roads.json"))]; g=shot(kind); step=.125; rows=[]
    for a in np.arange(f,t,160):
        im,p,l=pull(line,a,min(a+160,t),half,step,g); im=Image.fromarray(np.clip(im*1.25,0,255).astype("u1")); d=ImageDraw.Draw(im)
        for m in range(-int(half)//5*5,int(half)+1,5): d.line([(0,(half-m)/step),(im.width,(half-m)/step)],fill=(255,255,0) if m==0 else (120,120,30))
        for v in range(int(a//10+1)*10,int(min(a+160,t)),10): d.line([((v-a)/step,0),((v-a)/step,6)],fill=(255,0,0)); d.text(((v-a)/step+2,0),str(v),fill=(255,60,60))
        rows.append(im)
    w=max(r.width for r in rows); h=rows[0].height; s=Image.new("RGB",(w,(h+4)*len(rows)))
    for k,r in enumerate(rows): s.paste(r,(0,k*(h+4)))
    s.save(out,quality=90); print(s.size)
