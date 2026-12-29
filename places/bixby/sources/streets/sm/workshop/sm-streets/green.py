# green.py: how high plants stand, a metre a cell, without wires, poles and roofs (high.npz), and the photograph a metre a pixel with how green it is in alpha (seen.png)
from common import *
from PIL import Image
from scipy import ndimage
import glob
R_=R
d=np.load(W+"canopy.npz"); H,M,G,A=d["height"],d["later"].astype("f4"),d["echoes"].astype("f4"),d["at"]
R=1330; C=2850
opened=ndimage.grey_opening(H,footprint=np.ones((3,3)))
H=np.where(H>2.2,opened,H)
twice=ndimage.uniform_filter(M,7)/np.maximum(ndimage.uniform_filter(G,7),1e-3)
pool=lambda a,f: getattr(a.reshape(C,2,R,2),f)((1,3))
h=pool(H,"max"); t=pool(twice,"mean")
# Houses as they were measured, 0.75 m larger: only what stands well over a roof is a tree
from PIL import ImageDraw
def roofs(sign):
    im=Image.new("F",(R,C),0); q=ImageDraw.Draw(im)
    for one in sorted(json.load(open(R_+"sources/streets/sm/houses_measured.json"))["houses"],key=lambda o:max(p["eave"]+p["rise"] for p in o["parts"])):
        c,s=np.cos(one["yaw"]),np.sin(one["yaw"])*sign
        for p in one["parts"]:
            a,b,e,g=p["box"]; a-=.75;b-=.75;e+=.75;g+=.75
            q.polygon([(one["at"][0]+u*c+v*s-A[0],one["at"][1]-u*s+v*c-A[1]) for u,v in((a,b),(e,b),(e,g),(a,g))],fill=float(p["eave"]+p["rise"]))
    return np.asarray(im)
two=[roofs(k) for k in(1,-1)]; fit=[np.minimum(h,8)[r>0].mean() for r in two]; print("mean height in outlines",fit); roof=two[int(np.argmax(fit))]
h=np.where((roof>0)&(h<roof+2),0,h)
h=ndimage.grey_opening(h,size=(2,2))   # what is left beside a wall is a metre wide
import shapely
gx,gz=np.meshgrid(A[0]+.25+np.arange(R),A[1]+.25+np.arange(C)); near=np.zeros((C,R),bool); line=WAY.buffer(60); shapely.prepare(line); near=shapely.contains_xy(line,gx.ravel(),gz.ravel()).reshape(C,R); h=np.where(near,h,0)
pic=np.zeros((C,R,3),"f4")
for f in glob.glob(W+"photo/naip2022/*.webp"):
    i,j=map(int,os.path.basename(f)[:-5].split("_")); x0=i*64-int(A[0]); z0=j*64-int(A[1])
    if x0<0 or z0<0 or x0+64>R or z0+64>C: continue
    im=np.asarray(Image.open(f).convert("RGB").resize((64,64),Image.BOX),"f4"); pic[z0:z0+64,x0:x0+64]=im
r,g,b=(pic[...,k] for k in range(3)); s=np.maximum(r+g+b,1); ex=(2*g-r-b)/s
green=np.clip((ex-.02)/.16,0,1); leafy=np.clip((t-.12)/.2,0,1)*(h>1.2)
a=np.maximum(np.clip(green*1.0,0,1),leafy)
np.savez_compressed(W+"high.npz",height=h.astype("f4"),at=np.array([A[0]+.25,A[1]+.25]),step=1.0)
Image.fromarray(np.dstack([pic,a*255]).clip(0,255).astype("u1")).save(W+"seen.png")
print("green",(green>.3).mean(),"leafy",(leafy>.3).mean(),"h>3",(h>3).mean(), "both",((h>3)&(a>.12)).mean())
# a look at 250 m: photo, green, height
k=np.s_[1400:1650,560:860]; o=np.hstack([pic[k],np.repeat(a[k][...,None]*255,3,2),np.repeat(np.clip(h[k]/12,0,1)[...,None]*255,3,2)])
Image.fromarray(o.astype("u1")).resize((1800,500)).save(W+"green.jpg")
k=np.s_[1424+400:1424+520,660+120:660+240]; m=np.dstack([np.clip(h[k]/12,0,1)*255,np.clip(roof[k]/12,0,1)*255,pic[k][...,1]])
Image.fromarray(np.hstack([m,pic[k]]).clip(0,255).astype("u1")).resize((1440,720),0).save(W+"green.jpg")
