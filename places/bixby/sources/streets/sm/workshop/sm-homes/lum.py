import sys,numpy as np
from PIL import Image,ImageDraw
lin=lambda a:np.where(a<=.04045,a/12.92,((a+.055)/1.055)**2.4)
SETS={
"photo/nom5.jpg":{"sky 40 deg":(.6,.0,.7,.05),"sky 12 deg":(.02,.31,.1,.36),"wall sun":(.19,.545,.213,.6),"wall 2":(.62,.65,.7,.675),"walk":(.335,.905,.36,.922),"lawn":(.5,.915,.8,.94),"asphalt":(.1,.975,.4,.995)},
"photo/nom1.jpg":{"sky 40 deg":(.4,.02,.6,.08),"sky 12 deg":(.35,.38,.42,.42),"wall sun":(.64,.67,.7,.7),"walk":(.72,.9,.76,.935),"lawn":(.86,.905,.98,.925)},
"photo/nom4.jpg":{"sky 40 deg":(.1,.02,.2,.08),"sky 12 deg":(.46,.36,.5,.42),"wall sun":(.755,.55,.8,.62),"walk":(.13,.93,.2,.945),"asphalt":(.7,.93,.9,.95)},
}
SETS.update({k:v for k,v in (eval(a) for a in sys.argv[2:])})
def run(p,boxes,out=None):
    im=Image.open(p).convert("RGB"); i=np.asarray(im)/255.; h,w=i.shape[:2]; d=ImageDraw.Draw(im); r={}
    for n,b in boxes.items():
        x0,y0,x1,y1=[int(v*s) for v,s in zip(b,(w,h)*2)]; q=i[y0:max(y1,y0+2),x0:max(x1,x0+2)].reshape(-1,3); l=lin(q)@[.2126,.7152,.0722]; r[n]=np.median(l); m=np.median(q,0)*255
        print("  %-10s %s lum %.3f rel.sd %.2f"%(n,m.round().astype(int),r[n],l.std()/l.mean())); d.rectangle((x0,y0,x1,y1),outline=(255,0,0),width=2)
    if "walk" in r: print("   to pavement:",{k:round(v/r["walk"],2) for k,v in r.items()})
    return im
if __name__=="__main__":
    ims=[]
    for p,b in SETS.items(): print(p); ims.append(run(p,b).resize((960,600)))
    s=Image.new("RGB",(1920,600*((len(ims)+1)//2)))
    for k,i in enumerate(ims): s.paste(i,(k%2*960,k//2*600))
    s.save(sys.argv[1],quality=85)
