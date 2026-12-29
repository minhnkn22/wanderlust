# red.py FILE...: moves the colour of the small roofs where it belongs, as the generator writes it since the fix
import sys,json,struct,numpy as np
for path in sys.argv[1:]:
    f=bytearray(open(path,"rb").read()); n=struct.unpack("<I",f[12:16])[0]; d=json.loads(f[20:20+n]); at=20+n+8; count=0
    def view(i,kind,wide): a=d["accessors"][i]; v=d["bufferViews"][a["bufferView"]]; return np.frombuffer(f,kind,a["count"]*wide,at+v.get("byteOffset",0)+a.get("byteOffset",0)).reshape(-1,wide)
    for m in d["meshes"]:
        for p in m["primitives"]:
            if d["materials"][p["material"]]["name"]!="roofing": continue
            uv2=view(p["attributes"]["TEXCOORD_1"],"<f4",2); c=view(p["attributes"]["COLOR_0"],"u1",4)
            k=np.flatnonzero(uv2.any(1)); new=np.c_[(uv2[k]*255+.5).astype("u1"),c[k][:,:2]]; c[k]=new; uv2[k]=0; count+=len(k)
    open(path,"wb").write(f); print(path[-40:],count//4,"small roofs")
