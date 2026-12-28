import urllib.request,zipfile,io,sys
U="https://github.com/godotengine/godot/releases/download/4.7.2-stable/Godot_v4.7.2-stable_export_templates.tpz"
class R(io.RawIOBase):
    def __init__(s):
        r=urllib.request.urlopen(urllib.request.Request(U,headers={"User-Agent":"generic-client/1.0","Range":"bytes=0-0"}),timeout=30); s.u=r.geturl(); s.n=int(r.headers["Content-Range"].split("/")[1]); s.p=0
    def seekable(s): return True
    def readable(s): return True
    def tell(s): return s.p
    def seek(s,o,w=0): s.p=o if w==0 else s.p+o if w==1 else s.n+o; return s.p
    def readinto(s,b):
        if s.p>=s.n or not len(b): return 0
        e=min(s.p+len(b),s.n)-1; d=urllib.request.urlopen(urllib.request.Request(s.u,headers={"User-Agent":"generic-client/1.0","Range":f"bytes={s.p}-{e}"}),timeout=60).read(); b[:len(d)]=d; s.p+=len(d); return len(d)
z=zipfile.ZipFile(io.BufferedReader(R(),4<<20)); n="templates/web_nothreads_release.zip"; print(z.getinfo(n).file_size); open(sys.argv[1],"wb").write(z.read(n))
