# side.py OUT PLANTSDIR VARIANT...: near form from the side, leaves by their panes
import sys,json,struct,numpy as np
from PIL import Image,ImageDraw
out,d=sys.argv[1:3]; book=json.load(open(d+"/planting.json"))["plants"]; ims=[]
def mesh(p,name):
    b=open(p,"rb").read(); n=struct.unpack("<I",b[12:16])[0]; j=json.loads(b[20:20+n]); bin=b[28+n:]
    def acc(i):
        a=j["accessors"][i]; v=j["bufferViews"][a["bufferView"]]; t={5126:"f4",5123:"u2",5125:"u4",5122:"i2",5121:"u1",5120:"i1"}[a["componentType"]]; k={"VEC3":3,"VEC2":2,"SCALAR":1,"VEC4":4}[a["type"]]; o=v.get("byteOffset",0)+a.get("byteOffset",0)
        st=v.get("byteStride",0) or np.dtype(t).itemsize*k
        raw=np.lib.stride_tricks.as_strided(np.frombuffer(bin,"u1",offset=o),(a["count"],np.dtype(t).itemsize*k),(st,1)).copy(); return raw.view(t).reshape(-1,k)
    for m in j["nodes"]:
        if m.get("name")==name:
            for pr in j["meshes"][m["mesh"]]["primitives"]: yield j["materials"][pr["material"]]["name"],acc(pr["attributes"]["POSITION"]),acc(pr["indices"]).ravel(),m.get("scale")
for q in sys.argv[3:]:
    k,v=q.split("."); var=book[k]["variants"][int(v)]; im=Image.new("RGB",(420,420),"white"); dr=ImageDraw.Draw(im); s=380/max(var["height"],2*var["reach"])
    for name,at,ix,sc in mesh(d+"/"+var["mesh"],"near"):
        at=at*(sc or 1); print(q,name,at.min(0).round(2),at.max(0).round(2),len(ix)//3,var["height"],var["reach"])
        for t in ix.reshape(-1,3): dr.polygon([(210+at[i][0]*s,400-at[i][1]*s) for i in t],fill=(90,130,60) if name=="leaf" else (90,60,40),outline=(50,80,30) if name=="leaf" else None)
    dr.text((5,5),q,fill="black"); ims.append(im)
o=Image.new("RGB",(420*len(ims),420)); [o.paste(i,(420*n,0)) for n,i in enumerate(ims)]; o.save(out)
