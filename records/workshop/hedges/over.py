# python3 over.py PREFIX [bounds.json]: whole sea side, 100 m a row, 4 rows a sheet; photo then heights, hedges green, walls white, trees that grow magenta circles
import numpy as np,json,sys,zlib
from PIL import Image,ImageDraw
from scipy import ndimage
from matplotlib import cm
from look import su
pre=sys.argv[1]; B=json.load(open(sys.argv[2] if len(sys.argv)>2 else 'bounds.json')); side=-1
d=np.load('flat2.npz'); a,u,h=d['a'],-d['u'],d['h']
T=json.load(open('$HOME/wanderlust/godot/regions/malibu_trees/trees.json')); raw=zlib.decompress(open('$HOME/wanderlust/godot/regions/malibu_trees/trees.bin','rb').read())
t=np.frombuffer(raw,'<f4',T['trees']*6,len(raw)-T['trees']*24).reshape(-1,6); ts,tu=su(t[:,:2]); tu=-tu; k=(tu>8)&(tu<22); t,ts,tu=t[k],ts[k],tu[k]
photo=np.load('../kerbs/moved.npy',mmap_mode='r'); P=.1; F=1.4; L=100
def row(f0):
    W=int(L/P); q=(a>=f0)&(a<f0+L)&(u>10)&(u<20)&(h<9); i,j,hh=((a[q]-f0)/P).astype(int),((u[q]-10)/P).astype(int),h[q]
    top=np.zeros((100,W)); o=np.argsort(hh); top[j[o].clip(0,99),i[o].clip(0,W-1)]=hh[o]; top=ndimage.grey_dilation(top,2)
    im=(cm.turbo(np.clip(top/6,0,1))[...,:3]*255).astype('u1'); im[top<.3]=0; im[top>6]=(90,0,60)
    p=np.asarray(photo[0:int(8/.075)][::-1][:, int(f0/.075):int((f0+L)/.075)]); 
    if p.shape[1]<100: p=np.zeros((106,1333,3),'u1')
    f3=(p/255.)**2.2; g=ndimage.gaussian_filter(f3.mean(2),(14,20),mode='nearest'); p=(np.clip(f3*(.30/(g+.02))[...,None]**.6,0,1)**(1/2.2)*255).astype('u1')
    out=Image.new('RGB',(1400,280+14))
    for n,(pic,hgt) in enumerate(((p,8),(im,10))):
        pic=Image.fromarray(pic).resize((1400,int(hgt*14)),0 if n else 1); r=ImageDraw.Draw(pic); X=lambda s,v:((s-f0)*14,(v-10)*14)
        for e in B['edges']:
            s,v=su([e['from'],e['to']]); 
            if s.max()<f0 or s.min()>f0+L: continue
            r.line([X(s[0],-v[0]),X(s[1],-v[1])],fill='white' if n else 'cyan',width=2); r.text(X(s[0]+.2,-v[0]-1.1),f"{e['high']:.1f}",fill='white')
        for e in B['hedges']:
            s,v=su(e['line']); v=-v
            if s.max()<f0 or s.min()>f0+L: continue
            w=np.array(e['wide'])/2; pts=[X(*c) for c in zip(s,v-w)]+[X(*c) for c in list(zip(s,v+w))[::-1]]; r.polygon(pts,outline='lime' if n==0 else 'white'); r.text(X(s[0]+.2,v[0]),f"{np.median(e['high']):.1f}",fill='yellow')
        if n:
            for c,s,v in zip(t,ts,tu):
                if f0<s<f0+L: b=c[3]/2; r.ellipse([*X(s-b,v-b),*X(s+b,v+b)],outline='magenta'); r.text(X(s,v),f'{c[2]:.0f}',fill='magenta')
        else:
            for m in range(0,L,10): r.text((m*14+2,2),str(int(f0+15100+m)),fill='yellow')
        out.paste(pic,(0,0 if n==0 else 126))
    return out.crop((0,0,1400,126+140))
for k in range(7):
    sh=Image.new('RGB',(1400,4*272))
    for r in range(4): sh.paste(row((k*4+r)*L),(0,r*272))
    sh.save(f'{pre}{k}.jpg',quality=88)
