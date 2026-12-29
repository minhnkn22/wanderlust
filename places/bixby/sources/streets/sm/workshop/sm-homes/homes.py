"""homes.py OUT.json PIC.jpg : roofs of all houses within the points, filtered of trees by the infrared"""
import sys,os,json,time,numpy as np
sys.path.insert(0,os.path.expanduser("~/Wanderlust-native/work/sm-streets")); from common import *
sys.path.insert(0,os.path.expanduser("~/Wanderlust-native/work/dewey-engine"))
from tools.houses import planes as P
from scipy import ndimage; from scipy.interpolate import RegularGridInterpolator
import xml.etree.ElementTree as ET, shapely
from PIL import Image,ImageDraw
def soil(d):
    g=d["kind"]==2; x0,z0=np.floor(d["x"].min()),np.floor(d["z"].min()); w,h=int(d["x"].max()-x0)+1,int(d["z"].max()-z0)+1; key=(d["z"][g]-z0).astype(int)*w+(d["x"][g]-x0).astype(int)
    c=np.bincount(key,minlength=w*h); s=np.where(c>0,np.bincount(key,d["y"][g],w*h)/np.maximum(c,1),np.nan).reshape(h,w)
    n=ndimage.distance_transform_edt(np.isnan(s),return_distances=False,return_indices=True); s=ndimage.gaussian_filter(s[tuple(n)],1.5)
    f=RegularGridInterpolator((z0+np.arange(h)+.5,x0+np.arange(w)+.5),s,bounds_error=False,fill_value=None); return lambda x,z:f(np.stack([z,x],-1))
def osm():
    t=ET.parse(R+"sources/streets/sm/map.osm").getroot(); nd={e.get("id"):pl.metres(float(e.get("lon")),float(e.get("lat"))) for e in t.iter("node")}
    return [(e.get("id"),[nd[r.get("ref")] for r in e.iter("nd") if r.get("ref") in nd]) for e in t.iter("way") if any(g.get("k")=="building" for g in e.iter("tag"))]
n=np.load("naip1.npz"); A=n["at"]; S=float(n["step"])
def photo(x,z,year="y2022"):
    q=n[year].astype(float); return np.stack([ndimage.map_coordinates(q[c],[(np.asarray(z)-A[1])/S-.5,(np.asarray(x)-A[0])/S-.5],order=1) for c in range(4)],-1)
if __name__=="__main__":
    d=np.load("pts1.npz"); k=d["kind"]!=7; d={a:d[a][k].astype(float) for a in d.files}; g=soil(d)
    hints=[(i,r) for i,r in osm() if len(r)>3 and d["x"].min()<np.mean(r,0)[0]<d["x"].max() and d["z"].min()<np.mean(r,0)[1]<d["z"].max()]
    t=time.time(); H=P.houses(d["x"],d["y"],d["z"],g,hints); print("%.1f s"%(time.time()-t),len(H),"houses",sum(len(h["roofs"]) for h in H),"roofs, true %.2f"%np.median([h["true"] for h in H]),len(hints),"hints",len({h["id"] for h in H if h["id"]}),"met")
    out=[]
    for h in H:
        c_,s_=np.cos(h["yaw"]),np.sin(h["yaw"]); T=np.array([[c_,-s_],[s_,c_]]); whole=shapely.unary_union([r["shape"] for r in h["roofs"]]); area=whole.area
        x0,z0,x1,z1=whole.bounds; gx,gz=np.meshgrid(np.arange(x0,x1,.5),np.arange(z0,z1,.5)); m=shapely.contains_xy(whole,gx,gz); p=np.c_[gx[m],gz[m]]@T.T+h["at"]; c=photo(p[:,0],p[:,1]); nd=np.median((c[:,3]-c[:,0])/(c[:,3]+c[:,0]+1))
        many=len(h["roofs"])/area; tree=h["id"] is None and (nd>.12 or many>.16 or h["true"]<.6)
        h.update(area=area,green=float(nd),many=many,tree=bool(tree)); out.append(h)
    print(sum(h["tree"] for h in out),"trees")
    x0,z0,x1,z1=d["x"].min(),d["z"].min(),d["x"].max(),d["z"].max(); px=6
    gx,gz=np.meshgrid(np.arange(x0,x1,1/px),np.arange(z0,z1,1/px)); im=Image.fromarray(photo(gx,gz)[...,:3].clip(0,255).astype("u1")); dr=ImageDraw.Draw(im)
    for i,r in hints: dr.line([((x-x0)*px,(z-z0)*px) for x,z in r],fill=(60,220,255))
    for h in out:
        c_,s_=np.cos(h["yaw"]),np.sin(h["yaw"]); T=np.array([[c_,-s_],[s_,c_]])
        for r in h["roofs"]: dr.line([tuple(v) for v in (np.array(r["shape"].exterior.coords)@T.T+h["at"]-[x0,z0])*px],fill=(120,255,60) if h["tree"] else (255,60,40),width=2)
        dr.text(tuple((np.array(h["at"])-[x0,z0])*px),"%.2f %.2f"%(h["true"],h["green"]),fill=(255,255,0))
    im.save(sys.argv[2],quality=85); print(im.size,x0,z0)
    json.dump([{**h,"roofs":[{**r,"shape":[np.round(q.coords,3).tolist() for q in (r["shape"].exterior,*r["shape"].interiors)]} for r in h["roofs"]]} for h in out],open(sys.argv[1],"w"))
