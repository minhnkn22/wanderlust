# sheet6.py N OUT VIEWDIR name:metre...: three places, each: from the driver's seat, from behind the car, the photograph from above it was measured from (NAIP 2022, way upwards, roofs as drawn), the laser's heights
import sys,json,numpy as np
from PIL import Image,ImageDraw,ImageFont
from scipy import ndimage
import shapely; from shapely.geometry import Polygon,box
n,out,views=sys.argv[1:4]; R="/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby"
way=np.array(json.load(open(R+"/tests/streets_route.json"))["at"]).reshape(-1,2); z=np.load(f"s{n}/homes_photo.npz"); a,st,im=z["at"],float(z["step"]),z["y2022"]
p=np.load(f"s{n}/homes_points.npz"); told=json.load(open(f"told_{n}.json"))["houses"]; W,H,A=800,450,450; F=ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc",20)
told=told+[{"outline":[h["ring"],*h["holes"]]} for h in json.load(open("houses_left.json"))["houses"] if "ring" in h]
rows=[int(v) for v in sys.argv[4:]]; sheet=Image.new("RGB",(2*W+2*A,len(rows)*H),(255,255,255))
for k,s in enumerate(rows):
    for c,x in (("",0),("c",W)): sheet.paste(Image.open(f"{views}/{s:04d}{c}.jpg").convert("RGB").resize((W,H),Image.LANCZOS),(x,k*H))
    o=way[s//5]; d=way[s//5+4]-o; d=d/np.hypot(*d); right=np.array([-d[1],d[0]]); reach=36.
    u,v=np.meshgrid((np.arange(A)+.5)/A*2*reach-reach,(np.arange(A)+.5)/A*2*reach-reach); f=reach*.72-v   # ahead
    x=o[0]+u*right[0]+f*d[0]; y=o[1]+u*right[1]+f*d[1]
    pic=np.stack([ndimage.map_coordinates(im[c].astype("f4"),[(y-.7-a[1])/st-.5,(x-.6-a[0])/st-.5],order=1) for c in range(3)],-1); pic=Image.fromarray(np.clip(pic,0,255).astype("u1")); g=ImageDraw.Draw(pic)
    m=(np.hypot(p["x"]-o[0],p["z"]-o[1])<80)&(p["kind"]!=7); q=np.stack([p["x"][m],p["z"][m]],-1)-o; pu,pf=q@right,q@d; i=((pu+reach)/reach/2*A).astype(int); j=((reach*.72-pf+reach)/reach/2*A).astype(int); ok=(i>=0)&(i<A)&(j>=0)&(j<A); h=np.full((A,A),np.nan); hh=p["y"][m][ok]; order=np.argsort(hh); h[j[ok][order],i[ok][order]]=hh[order]
    near=ndimage.distance_transform_edt(np.isnan(h),return_distances=False,return_indices=True); h=h[tuple(near)]; lo=np.percentile(h,5); t=np.clip((h-lo)/11,0,1); las=Image.fromarray(np.stack([60+195*t,60+150*t**.7,90+60*(1-t)],-1).astype("u1")); gl=ImageDraw.Draw(las)
    for one in told:
        for r in one["outline"]:
            e=np.array(r)-o
            if np.hypot(*e.T).min()>70: continue
            pts=[((c@right+reach)/reach/2*A,(reach*.72-c@d+reach)/reach/2*A) for c in e]; pts.append(pts[0]); g.line(pts,fill=(255,60,60),width=2); gl.line(pts,fill=(255,255,255),width=1)
    for w in (g,gl): w.polygon([(A/2,A*.86-9),(A/2-6,A*.86+7),(A/2+6,A*.86+7)],fill=(0,220,255))
    sheet.paste(pic,(2*W,k*H)); sheet.paste(las,(2*W+A,k*H)); t_=ImageDraw.Draw(sheet)
    for x,w in ((0,f"{s} m, driver"),(W,f"{s} m, behind the car"),(2*W,"NAIP 2022, what is drawn: red"),(2*W+A,"laser 2023, heights")): t_.rectangle((x,k*H,x+10+t_.textlength(w,font=F),k*H+28),fill=(0,0,0)); t_.text((x+5,k*H+3),w,fill=(255,255,255),font=F)
sheet.save(out,quality=86)
