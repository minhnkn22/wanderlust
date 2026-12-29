import json,glob,struct,numpy as np,sys,os
from PIL import Image,ImageDraw
G="/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/game/data/story/sm_plants/"
T={5120:"i1",5121:"u1",5122:"<i2",5123:"<u2",5125:"<u4",5126:"<f4"}; N={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}
import gzip,zlib
for f in sorted(glob.glob(G+"*.glb.bin")):
    d=open(f,"rb").read()
    if d[:4]!=b"glTF": d=(gzip.decompress if d[:2]==b"\x1f\x8b" else zlib.decompress)(d)
    n=struct.unpack("<I",d[12:16])[0]; j=json.loads(d[20:20+n]); B=d[28+n:]
    def acc(i):
        a=j["accessors"][i]; v=j["bufferViews"][a["bufferView"]]; o=v.get("byteOffset",0)+a.get("byteOffset",0); t=np.dtype(T[a["componentType"]]); k=N[a["type"]]; st=v.get("byteStride",t.itemsize*k)
        raw=np.frombuffer(B,"u1",count=st*(a["count"]-1)+t.itemsize*k,offset=o); idx=np.arange(a["count"])[:,None]*st+np.arange(t.itemsize*k)
        x=raw[idx].copy().view(t).reshape(-1,k).astype(float); return x/(32767 if a.get("normalized") and t.itemsize==2 else 1)
    for node in j["nodes"]:
        if "mesh" not in node: continue
        m=j["meshes"][node["mesh"]]; pts=[]
        for p in m["primitives"]:
            P=acc(p["attributes"]["POSITION"]); s=np.array(node.get("scale",[1,1,1])); o=np.array(node.get("translation",[0,0,0])); P=P*s+o
            I=acc(p["indices"]).astype(int).reshape(-1,3) if "indices" in p else np.arange(len(P)).reshape(-1,3); pts.append(P[I])
        X=np.concatenate(pts); im=Image.new("1",(800,800)); dr=ImageDraw.Draw(im); q=np.abs(X[...,[0,2]]).max(); k=390/q
        for t in X[...,[0,2]]*k+400: dr.polygon([tuple(v) for v in t],fill=1)
        A=np.asarray(im).sum()/k/k; print(os.path.basename(f)[:-8],m.get("name"),"tall %.1f widest %.2f equal-area radius %.2f"%(X[...,1].max(),q,np.sqrt(A/np.pi)))
