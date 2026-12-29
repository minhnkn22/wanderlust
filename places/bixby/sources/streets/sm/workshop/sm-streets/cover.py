import json,zlib,numpy as np
from common import *
import shapely
from PIL import Image
G=R+"game/data/story/sm_plants/"
d=np.load(R+"sources/streets/sm/high.npz"); h=d["height"]*.02; A=d["at"]
b=json.load(open(G+"trees.json")); t=np.frombuffer(zlib.decompress(open(G+"trees.bin","rb").read()),"f4").reshape(-1,6)
s=json.load(open(R+"sources/streets/sm/plants.json"))["plants"]
drawn=np.zeros(h.shape,bool); jj,ii=np.mgrid[:h.shape[0],:h.shape[1]]
for x,z,tall,w,k,_ in t:
    n=b["kinds"][int(k)]; w=w or tall*2*s[n]["reach"]/s[n]["height"]
    i,j=(x-A[0]),(z-A[1]); r=w/2; a=np.s_[max(int(j-r),0):int(j+r)+2,max(int(i-r),0):int(i+r)+2]
    if tall>3: drawn[a]|=np.hypot(ii[a]-i,jj[a]-j)<r
gx,gz=np.meshgrid(A[0]+np.arange(h.shape[1]),A[1]+np.arange(h.shape[0]))
sq=(abs(gx-436.6)<76)&(abs(gz-1229.86)<76)
for near in (20,40,60):
    m=shapely.contains_xy(WAY.buffer(near),gx.ravel(),gz.ravel()).reshape(h.shape)&~sq
    print(near,"m: laser crown %.1f%%, drawn %.1f%%, laser crown that is drawn %.0f%%"%(100*(h[m]>3).mean(),100*drawn[m].mean(),100*drawn[m&(h>3)].mean()))
a=np.asarray(Image.open("shots/0095_above_fp.jpg").convert("RGB").resize((960,540)),float)
Image.open("shots/0095_above_fp.jpg").crop((0,250,900,900) if Image.open("shots/0095_above_fp.jpg").size[0]>1300 else (0,150,600,500)).save("z.jpg")
