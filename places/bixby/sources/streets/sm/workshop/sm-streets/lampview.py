import sys; from common import *
A=sys.argv; sys.argv=["x"]; exec(open("postview.py").read().split("if __name__")[0]); from PIL import ImageDraw
L=np.load("pw/lamps.npy"); S=300; h=13; k=S/2/h; C=6; O=Image.new("RGB",(S*C,S*((len(L)*2+C-1)//C)))
for i,r in enumerate(L):
    cx,cz=r[2],r[3]; im,b=view(cx,cz,h,k)
    for j,a in enumerate((im,b)):
        a=a.resize((S,S)); d=ImageDraw.Draw(a); d.line([(r[0]-cx+h)*k,(r[1]-cz+h)*k,(r[2]-cx+h)*k,(r[3]-cz+h)*k],fill=(255,0,255),width=2); d.text((4,4),"s%d h%.1f"%(r[12],r[4]),fill=(255,255,0))
        n=i*2+j; O.paste(a,(S*(n%C),S*(n//C)))
O.save("lamps.jpg",quality=85)
