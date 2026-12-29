from common import *
from PIL import Image,ImageDraw
D=json.load(open(R+"sources/streets/sm/street.json")); k=1.35
x0,z0=-560,-1340; im=Image.new("RGB",(int(1180*k),int(2640*k)),"#101418"); d=ImageDraw.Draw(im); q=lambda p:((p[0]-x0)*k,(p[1]-z0)*k)
for w in WAYS: d.line([q(c) for c in w.coords],fill="#555",width=8)
for a,b in D["wires"]: d.line([q(D["poles"][a]["at"]),q(D["poles"][b]["at"])],fill="#4fc3f7",width=2)
for n,p in enumerate(D["poles"]):
    x,y=q(p["at"]); u=p["along"]; L=9; d.line([x-u[0]*L,y-u[1]*L,x+u[0]*L,y+u[1]*L],fill="#ffd54f",width=3); d.text((x+6,y),"%d:%.0f/%d"%(n,p["high"],len(p["arms"])),fill="#aaa")
for l in D["lamps"]: d.line([q(l["at"]),q(l["to"])],fill="#fff",width=4); d.ellipse([q(l["to"])[0]-4,q(l["to"])[1]-4,q(l["to"])[0]+4,q(l["to"])[1]+4],outline="#fff")
for s in D["stops"]: x,y=q(s["at"]); d.ellipse([x-4,y-4,x+4,y+4],fill="#f44"); d.line([x,y,x+s["to"][0]*10,y+s["to"][1]*10],fill="#f44")
for s in D["buses"]: x,y=q(s["at"]); d.rectangle([x-4,y-4,x+4,y+4],fill="#4af"); d.line([x,y,x+s["to"][0]*10,y+s["to"][1]*10],fill="#4af")
for s in D["signals"]: x,y=q(s["at"]); d.line([x,y,x+s["to"][0]*s["arm"]*k,y+s["to"][1]*s["arm"]*k],fill=["#3f3","#f8f"][s["group"]],width=3)
im.save("plan.png")
