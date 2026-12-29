"""Sample the two public USGS point surveys in the map's own ground frame."""
from pathlib import Path
import datetime,hashlib,io,json,sys,urllib.request,xml.etree.ElementTree as ET
from collections import defaultdict
import laspy
import numpy as np
from scipy import ndimage
from tools.measuring import lidar
from tools.measuring.network import patiently

source=Path("sources/stretches/gorda")
folder=Path("build/gorda")
archive=Path("input/laser")
archive.mkdir(exist_ok=True)
layers=json.loads(Path("input/nodes.json").read_text())
frame=json.loads((source/"ground.json").read_text())["frame"]
lon0,lat0=frame["at"]
east,north=frame["metres"]
place=lambda lon,lat: ((lon-lon0)*east,(lat0-lat)*north)
def houses_and_road():
    tree=ET.parse(source/"map/map.osm")
    nodes={n.attrib["id"]:place(float(n.attrib["lon"]),float(n.attrib["lat"])) for n in tree.iter('node')}
    houses=[]; road=[]
    for way in tree.iter("way"):
        keys={item.attrib["k"]:item.attrib["v"] for item in way.findall("tag")}
        xy=[nodes[n.attrib["ref"]] for n in way.findall("nd") if n.attrib["ref"] in nodes]
        if keys.get("building") and len(xy)>2:
            xy=np.array(xy)
            bounds=(*xy.min(0)-18,*xy.max(0)+18)
            if bounds[2] >= -2240 and bounds[0]<=2240 and bounds[3]>=-1856 and bounds[1]<=1856:
                houses.append(bounds)
        if keys.get("highway")=="primary":
            road.extend(xy)
    return np.array(houses),np.array(road)
houses,path=houses_and_road()
def areas(layer,k):
    hi=layer["meta"]["bounds"]
    sx,sy=hi[:2]
    width=hi[3]-sx
    for label,count in sorted(layer["nodes"].items()):
        level,x,y,z=map(int,label.split('-'))
        step=width/2**level
        w,s=place(*lidar.degrees(sx+x*step,sy+y*step))
        e,n=place(*lidar.degrees(sx+(x+1)*step,sy+(y+1)*step))
        near=np.flatnonzero((houses[:,0]<=e)&(houses[:,2]>=w)&(houses[:,1]<=s)&(houses[:,3]>=n)) if len(houses) else np.array([],int)
        centre=np.maximum(np.maximum([w,n]-path,path-[e,s]),0.)
        close=np.any(np.sum(centre*centre,axis=1)<(170 if k==0 else 95)**2) if len(path) else False
        if level<=(9,11)[k] or (level<=(10,12)[k] and close) or (len(near) and level<=(11,14)[k]):
            yield label,count,houses[near]
catalogues=[list(areas(layer,k)) for k,layer in enumerate(layers)]
print("OSM footprints",len(houses),"route observations",len(path),"selected EPT nodes, returns",[(len(rows),sum(r[1] for r in rows)) for rows in catalogues],flush=True)
if "--plan" in sys.argv:sys.exit(0)
with np.load(source/"map/heights.npz") as inp:
    ground=inp["height"].astype("f4")
    at=inp["at"];step=float(inp["step"])
tops=np.full_like(ground, -np.inf)
high=np.zeros_like(ground)
of=np.full(ground.shape,-1,dtype="i2")
houses_out=dict(names=np.array([l["survey"] for l in layers]))
records=[]
for k,(layer, catalogue) in enumerate(zip(layers,catalogues)):
    sheet=np.full_like(ground,-np.inf)
    fills=defaultdict(list)
    correction=[]
    for i,(key,count,places) in enumerate(catalogue):
        if i%25==0: print(k,i,len(catalogue),flush=True)
        url=layer["survey"]+"/ept-data/"+key+".laz"
        file=archive/(str(k)+"-"+key+".laz")
        def decode(raw):
            if not raw.startswith(b"LASF"):raise IOError("missing survey")
            try:
                las=laspy.read(io.BytesIO(raw),laz_backend=laspy.LazBackend.Lazrs)
                if len(las.points)!=count:raise IOError("wrong point count")
            except Exception as exc:
                raise IOError("incomplete laser file") from exc
            return raw,las
        def read():
            with urllib.request.urlopen(urllib.request.Request(url,headers={'User-Agent':'Atum World map tool'}),timeout=45) as reply:
                data=reply.read(10*1024*1024)
                if reply.getheader("Content-Length") and len(data)!=int(reply.getheader("Content-Length")):raise IOError("short download")
            return decode(data)
        try:raw,las=decode(file.read_bytes())
        except OSError:
            try:
                raw,las=patiently(read,url,3)
                file.write_bytes(raw)
            except OSError as e:
                print("unavailable",key,getattr(e,"code","network"),flush=True)
                continue
        records.append(dict(survey=k,node=key,length=len(raw),sha256=hashlib.sha256(raw).hexdigest()))
        x,z=place(*lidar.degrees(las.x,las.y))
        y=np.asarray(las.z).astype("f4")
        kind=np.asarray(las.classification).astype("u1")
        nth=np.asarray(las.return_number).astype("u1")
        xx=np.rint((x-at[0])/step).astype('i4');zz=np.rint((z-at[1])/step).astype('i4')
        valid=(xx>=0)&(xx<ground.shape[1])&(zz>=0)&(zz<ground.shape[0])&~np.isin(kind,(7,18))
        surface=valid&(kind==2)
        if np.count_nonzero(surface):correction.append(y[surface]-ground[zz[surface],xx[surface]])
        canopy=valid&~np.isin(kind,(2,9,17))
        np.maximum.at(sheet,(zz[canopy],xx[canopy]),y[canopy])
        if len(places):
            selected=np.zeros(len(x),bool)
            for a,b,c,d in places:selected|=(x>=a)&(x<=c)&(z>=b)&(z<=d)
            for name,vec in zip(("x","z","y","kind","nth"),(x,z,y,kind,nth)):
                if np.any(selected):fills[name+str(k)].append(vec[selected])
    bias=float(np.median(np.concatenate(correction))) if correction else 0.
    assert abs(bias)<4, "check vertical datum"
    print("observed ground minus DTM",bias,flush=True)
    sheet-=bias
    got=np.isfinite(sheet)&(of==-1)&(ground>0.9)&(sheet<ground+95)
    tops[got]=sheet[got]
    high[got]=np.maximum(0,sheet[got]-ground[got])
    of[got]=k
    for identifier,col in fills.items():houses_out[identifier]=np.concatenate(col)
    print("measured cells",np.sum(got),"house returns",len(houses_out.get("x"+str(k),[])),flush=True)

assert len(records)>.90*sum(map(len,catalogues))
tops[~np.isfinite(tops)]=1e4
for name,grid in (("growth",high),("tops",tops)):
    np.savez_compressed(folder/(name+".npz"),height=grid,source=of,at=at,step=np.float64(step))
if len(houses_out)>1:np.savez_compressed(folder/"houses.npz",**houses_out)
credit="USGS 3DEP EPT point surveys, public domain. Gridded at 2 m with a denser sample near mapped buildings and the highway. Unmeasured cells have no vegetation."
Path("input/lidar-sources.json").write_text(json.dumps(dict(credit=credit,accessed=str(datetime.date.today()),surveys=houses_out["names"].tolist(),files=records),separators=(",",":"))+'\n')
