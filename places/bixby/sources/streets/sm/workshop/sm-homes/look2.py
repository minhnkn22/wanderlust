# look2.py x,z...: photograph with lanes as they lie now (blue), mapped houses as they lie now (yellow), drawn ones (red)
import sys; spots=[tuple(map(float,a.split(","))) for a in sys.argv[1:]]; sys.argv=sys.argv[:1]
exec(open("lanecheck.py").read().split("was=network(")[0])
import shapely; from shapely.geometry import LineString; from PIL import Image,ImageDraw
photos=[np.load(f"s{n}/homes_photo.npz") for n in "123456"]; tiles=[]; r=15
for x,y in spots:
    z=next(z for z in photos if z["at"][0]<x<z["at"][0]+z["y2022"].shape[2]*float(z["step"]) and z["at"][1]<y<z["at"][1]+z["y2022"].shape[1]*float(z["step"]))
    a,st=z["at"],float(z["step"]); dx,dz=-.6,-.7; j=int((x-r+dx-a[0])/st),int((y-r+dz-a[1])/st); n=int(2*r/st); im=Image.fromarray(np.moveaxis(z["y2022"][:3,j[1]:j[1]+n,j[0]:j[0]+n],0,2).astype("u1")).resize((600,600),Image.BICUBIC); d=ImageDraw.Draw(im); f=lambda c:[((p[0]-x+r)*300/r,(p[1]-y+r)*300/r) for p in c]; b_=box(x-r,y-r,x+r,y+r)
    for h in mapped:
        for g in getattr(h["shape"],"geoms",[h["shape"]]):
            if g.intersects(b_): d.line(f(g.exterior.coords),fill=(255,230,0),width=2)
    for h in houses:
        if h["id"].startswith("home") :
            for g in getattr(h["shape"],"geoms",[h["shape"]]):
                if g.intersects(b_): d.line(f(g.exterior.coords),fill=(255,40,40),width=3); d.text(f([g.centroid.coords[0]])[0],h["id"],fill=(255,255,255))
    for l in rows:
        if "junction" not in l and len(l["points"])>1 and LineString(l["points"]).intersects(b_): d.line(f(l["points"]),fill=(60,160,255),width=2)
    d.text((8,8),f"{x},{y}",fill=(255,255,255)); tiles.append(im)
s=Image.new("RGB",(600*min(3,len(tiles)),600*((len(tiles)+2)//3)))
for k,i in enumerate(tiles): s.paste(i,(k%3*600,k//3*600))
s.save("look2.jpg",quality=88)
