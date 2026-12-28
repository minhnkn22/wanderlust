import sys,json,numpy as np
from PIL import Image,ImageDraw
n=sys.argv[1]; R="/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby"
z=np.load(f"s{n}/homes_photo.npz"); a,st,im=z["at"],float(z["step"]),z["y2022"]; way=np.array(json.load(open(R+"/tests/streets_route.json"))["at"]).reshape(-1,2); A={"4":1280,"5":1710,"6":2140,"7":2560,"8":2980}[n]
w=way[A//5-6:A//5+92]; lo=w.min(0)-75; hi=w.max(0)+75; i=((lo-a)/st).astype(int).clip(0); j=((hi-a)/st).astype(int)
pic=Image.fromarray(np.moveaxis(im[:3,i[1]:j[1],i[0]:j[0]],0,2).astype("u1")); k=2; pic=pic.resize((pic.width*k,pic.height*k)); g=ImageDraw.Draw(pic); o=a+i*st; f=lambda p:((p[0]-.6-o[0])/st*k,(p[1]-.7-o[1])/st*k)
import math; from shapely.geometry import Polygon
sys.argv=["x","/Users/nmmacmini/Wanderlust-native/work/dewey-engine","."]; 
import xml.etree.ElementTree as ET
root=ET.parse(R+"/sources/streets/sm/map.osm").getroot(); tags={e.get("id"):{q.get("k"):q.get("v") for q in e.iter("tag")} for e in list(root.iter("way"))+list(root.iter("relation"))}
for h in json.load(open("houses_left.json"))["houses"]:
    d=np.hypot(*(way-np.array(h["at"])).T); 
    if d.min()>70 or not A-20<=d.argmin()*5<A+450: continue
    t=tags.get(h["id"].split("/")[-1].split("-")[0].rstrip("abcdefghijklmnop"),{}); g.text(f(h["at"]),t.get("building","?")[:5]+" "+str(t.get("height","")),fill=(255,255,0),stroke_width=1,stroke_fill=(0,0,0))
g.line([f(p) for p in w],fill=(0,230,230),width=2)
for s in range(A,A+440,50): g.text(f(way[s//5]),str(s),fill=(255,120,0),stroke_width=1,stroke_fill=(0,0,0))
pic.thumbnail((2000,2000)); print(pic.size); pic.save(f"overmap{n}.jpg",quality=82)
