from common import *
from PIL import Image,ImageDraw
import glob
P=np.load("pw/up.npy"); o=np.load("pw/posts.npy")
f=glob.glob("photo/noaa/*")[0]; print(f,Image.open(f).size)
def view(cx,cz,half,k):
    im=Image.new("RGB",(int(2*half*k),)*2); x0,z0=cx-half,cz-half
    for i in range(int(x0//64),int((x0+2*half)//64)+1):
        for j in range(int(z0//64),int((z0+2*half)//64)+1):
            for f in ("photo/noaa/%d_%d.webp"%(i,j),"photo/naip2022/%d_%d.webp"%(i,j)):
                if os.path.exists(f):
                    im.paste(Image.open(f).convert("RGB").resize((int(64*k),)*2),(int((i*64-x0)*k),int((j*64-z0)*k))); break
    b=Image.new("RGB",im.size); q=np.asarray(b).copy()
    m=(abs(P[:,0]-cx)<half)&(abs(P[:,1]-cz)<half)&(P[:,2]>2); v=P[m][np.argsort(P[m][:,2])]
    u=((v[:,:2]-(x0,z0))*k).astype(int); h=v[:,2]
    c=np.c_[np.interp(h,[2,5,8,12],[40,60,255,255]),np.interp(h,[2,5,8,12,20],[60,140,200,40,255]),np.interp(h,[2,5,8,12,20],[70,60,0,40,255])].astype("u1")
    for dx in(0,1):
        for dy in (0,1): q[(u[:,1]+dy).clip(0,q.shape[0]-1),(u[:,0]+dx).clip(0,q.shape[1]-1)]=c
    b=Image.fromarray(q); return im,b
if __name__=="__main__":
    n=[(int(a),int(c)) for a,c in (s.split(",") for s in sys.argv[2:])]; S=960; O=Image.new("RGB",(S*2,S*len(n)))
    for i,(a,c) in enumerate(n):
        im,b=view(a,c,48,10); O.paste(im,(0,S*i)); O.paste(b,(S,S*i))
    O.save(sys.argv[1],quality=85)
