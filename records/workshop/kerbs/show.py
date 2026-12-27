# show.py OUT from [rows] [metres a row]: both kerbs, 10.5 to 17.5 m out, sea above; ruler every 5 m
import sys,json,numpy as np
from PIL import Image,ImageDraw
from scipy import ndimage
m=np.load('moved.npy',mmap_mode='r'); P=.075; W=18.0; Z=1.5
out,a=sys.argv[1],float(sys.argv[2]); rows=int(sys.argv[3]) if len(sys.argv)>3 else 4; L=float(sys.argv[4]) if len(sys.argv)>4 else 100
S=2000/L  # px a metre
from red import red
R={k:red(k) for k in (1,-1)}
yards=json.load(open('$HOME/wanderlust/godot/regions/malibu_yards/yards.json'))['yards']
def band(s0,u0,u1):
    r0,r1=round((W-u1)/P),round((W-u0)/P); c=np.asarray(m[r0:r1,round(s0/P):round((s0+L)/P)])
    if c.shape[1]<round(L/P)-1: c=np.pad(c,((0,0),(0,round(L/P)-c.shape[1]),(0,0)))
    f=(c/255.)**2.2; g=f.mean(2); k=ndimage.gaussian_filter(g,(14,20),mode='nearest'); f=f*(.30/(k+.02))[...,None]**.75
    f=f*np.array([1,1,1]); sh=np.clip(1-k/.18,0,1)[...,None]; f=f*(1+sh*np.array([.35,.02,-.3]))
    c=(np.clip(f,0,1)**(1/2.2)*255).astype('u1')
    return Image.fromarray(c).resize((2000,round((u1-u0)*S)),Image.LANCZOS)
H=round(5*S); im=Image.new('RGB',(2000,rows*(2*H+34)))
d=ImageDraw.Draw(im)
for i in range(rows):
    s0=a+i*L; y=i*(2*H+34); im.paste(band(s0,11,16),(0,y)); im.paste(band(s0,-16,-11),(0,y+H+22))
    for k in range(int(L/5)+1):
        x=k*5*S; d.line([(x,y+H),(x,y+H+6)],fill='white'); 
        if k%2==0: d.text((x+2,y+H+6),f'{s0+k*5:.0f}',fill='yellow')
    for k,yy in ((1,y+H+1),(-1,y+H+17)):
        v=R[k][0][round(s0/P):round((s0+L)/P)]
        for j in range(0,len(v),4):
            if v[j]>.05: d.line([(j*P*S,yy),(j*P*S+6,yy)],fill=(255,int(max(0,255-2500*(v[j]-.05))),0),width=3)
    for q in yards:
        for e in q['entrances']: d.line([((e[0]-s0)*S,y+H+20),((e[1]-s0)*S,y+H+20)],fill='cyan',width=3)
im.save(out,quality=88)
