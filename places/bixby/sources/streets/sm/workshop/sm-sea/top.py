# top.py OUT KEY FROM TO HALF PX LONG [TOWN]: the built town from above, pulled straight like the photograph, under it
import sys,zlib
from view import *
from PIL import Image,ImageDraw
from tools.streets import coloured
C={"road":(74,76,78),"concrete_road":(150,148,142),"pavement":(196,190,180),"path":(190,178,160),"kerb":(225,222,215),"ground":(150,132,105),"grass":(110,140,80),"wood":(80,110,60),"sand":(226,210,170),"dirt":(160,130,100),"line_yellow":(240,180,40),"zebra_yellow":(240,180,40),"bike_green":(60,190,110),"rail":(120,60,60),"line_centre":(240,180,40)}
if __name__=="__main__":
    out,key=sys.argv[1:3]; f,t,half,px,long=map(float,sys.argv[3:8]); T=W+(sys.argv[8] if len(sys.argv)>8 else "town"); st=Street(key); names=json.load(open(T+"/town.json"))["sheet"]
    from shapely.geometry import LineString as LS
    from tools.streets.traced import Along
    al=Along(st.p); near=LS(st.p[(st.s>=f-10)&(st.s<=t+10)]).buffer(half+20); tri=[]
    for file in sorted(os.listdir(T)):
        if not file.startswith("s_"): continue
        i,j=map(int,file[2:].split(".")[0].split("_"))
        if not box(i*64,j*64,i*64+64,j*64+64).intersects(near): continue
        for ring,what in zip(*coloured.sheet(__import__("pathlib").Path(T)/file)): tri.append((np.asarray(ring),names[int(what)]))
    P=np.array([t_[0].reshape(3,2) for t_ in tri]).reshape(-1,2); s=np.array([al.line.project(__import__("shapely").Point(p)) for p in P]) if len(P)<1 else __import__("shapely").line_locate_point(al.line,__import__("shapely").points(P)); a=al.at(s,0.); w=al.at(s,1.)-a; o=((P-a)*w).sum(1); s=s.reshape(-1,3); o=o.reshape(-1,3)
    print(len(tri),s.min(),s.max(),o.min(),o.max())
    # beyond the line's ends its nearest point says nothing
    R1=rows(st,f,t,half,int(px),long,relief=False); R2=[]
    order=sorted(range(len(tri)),key=lambda k:tri[k][1] not in("road","concrete_road","ground","pavement","path","grass","sand") )
    for a0 in np.arange(f,t,long):
        b0=min(a0+long,t); I=Image.new("RGB",(int((b0-a0)*px),int(2*half*px)),(40,40,60)); d=ImageDraw.Draw(I)
        for k in order:
            if s[k].max()<a0 or s[k].min()>b0 or np.ptp(s[k])>80: continue
            d.polygon([((x-a0)*px,(half-y)*px) for x,y in zip(s[k],o[k])],fill=C.get(tri[k][1],(250,250,250)))
        R2.append(I)
    sheet(out,[r for p in zip(R1,R2) for r in p])
