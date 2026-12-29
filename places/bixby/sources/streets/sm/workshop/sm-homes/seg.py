import sys,os,time,numpy as np
sys.path.insert(0,os.path.expanduser("~/Wanderlust-native/work/dewey-engine"))
from tools.houses import planes as P
from scipy import ndimage
from scipy.interpolate import RegularGridInterpolator
from PIL import Image,ImageDraw
x0,z0,x1,z1=map(float,sys.argv[1:5]); d=np.load("pts1.npz"); k=(d["x"]>x0)&(d["x"]<x1)&(d["z"]>z0)&(d["z"]<z1); d={n:d[n][k].astype(float) for n in d.files}
def soil(d):
    g=d["kind"]==2; w,h=int(x1-x0)+1,int(z1-z0)+1; key=(d["z"][g]-z0).astype(int)*w+(d["x"][g]-x0).astype(int)
    c=np.bincount(key,minlength=w*h); s=np.where(c>0,np.bincount(key,d["y"][g],w*h)/np.maximum(c,1),np.nan).reshape(h,w)
    n=ndimage.distance_transform_edt(np.isnan(s),return_distances=False,return_indices=True); s=ndimage.gaussian_filter(s[tuple(n)],2)
    f=RegularGridInterpolator((z0+np.arange(h)+.5,x0+np.arange(w)+.5),s,bounds_error=False,fill_value=None); return lambda x,z:f(np.stack([z,x],-1))
if __name__=="__main__":
    t=time.time(); g=soil(d); H=P.houses(d["x"],d["y"],d["z"],g); print("%.1f s"%(time.time()-t),len(H),"houses",sum(len(h["roofs"]) for h in H),"roofs, true %.2f"%np.median([h["true"] for h in H]))
    top,gx,gz,s=P.raster(d["x"],d["y"],d["z"],g); a,b,c,off=P.slopes(top); sh=np.clip(.62-.5*a-.4*b,0,1)*np.isfinite(top); sh[off>1]*=.5
    q=5; im=Image.fromarray((sh*255).astype("u1")).resize((top.shape[1]*q*1,top.shape[0]*q),0).convert("RGB"); dr=ImageDraw.Draw(im); f=q/P.CELL
    for h in H:
        c_,s_=np.cos(h["yaw"]),np.sin(h["yaw"]); T=np.array([[c_,-s_],[s_,c_]])
        for r in h["roofs"]:
            p=np.array(r["shape"].exterior.coords)@T.T+h["at"]; dr.line([tuple(v) for v in (p-[gx[0]-.125,gz[0]-.125])*f],fill=(255,70,50),width=2)
        dr.text(tuple((np.array(h["at"])-[gx[0],gz[0]])*f),"%.2f %d"%(h["true"],len(h["roofs"])),fill=(255,255,0))
    im.save(sys.argv[5],quality=88); print(im.size)
