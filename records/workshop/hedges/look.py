# Heights of what stands beside the road, sea side, pulled straight. Rows of 150 m; red = hedges of the survey step, blue = walls.
import numpy as np, json, sys
from scipy.spatial import cKDTree
from scipy import ndimage
from PIL import Image, ImageDraw
R='$HOME/wanderlust/godot/regions/'
line=np.array(json.load(open(R+'malibu_highway/plan.json'))['line'])[:,:2]
seg=np.hypot(*np.diff(line,axis=0).T); S=np.r_[0,seg.cumsum()]
s=np.arange(0,S[-1],0.5); at=np.c_[np.interp(s,S,line[:,0]),np.interp(s,S,line[:,1])]; way=np.gradient(at,axis=0); way/=np.hypot(*way.T)[:,None]
tree=cKDTree(at)
def su(p):
    p=np.atleast_2d(p); _,k=tree.query(p); d=p-at[k]
    return s[k]+(d*way[k]).sum(1), way[k,0]*d[:,1]-way[k,1]*d[:,0]
if __name__=='__main__':
    d=np.load('../fronts/sea.npz'); p=np.c_[d['x'],d['z']]; a,u=su(p); print('side',np.percentile(u,[1,50,99]))
    sg=np.sign(np.median(u)); u=u*sg; ok=(u>6)&(u<34)&np.isin(d['kind'],(1,2)); a,u,y,k,n=a[ok],u[ok],d['y'][ok],d['kind'][ok],d['nth'][ok]
    P=0.2; W=int(S[-1]/P)+1; H=int(28/P)
    i,j=(a/P).astype(int).clip(0,W-1),((u-6)/P).astype(int).clip(0,H-1)
    g=k==2; 
    G=np.full((H//10+1,W//10+1),np.nan); 
    c=np.zeros(G.shape);v=np.zeros(G.shape); np.add.at(c,(j[g]//10,i[g]//10),1); np.add.at(v,(j[g]//10,i[g]//10),y[g]); m=v/np.maximum(c,1)
    near=ndimage.distance_transform_edt(c==0,return_distances=False,return_indices=True); G=m[tuple(near)]
    h=y-ndimage.map_coordinates(G,[(j-4.5)/10,(i-4.5)/10],order=1,mode='nearest')
    top=np.full((H,W),-1.); np.maximum.at(top,(j,i),h)
    np.savez('flat.npz',a=a,u=u,h=h,kind=k,nth=n)
    t=np.where(top<0,ndimage.grey_dilation(top,3),top)
    from matplotlib import cm
    im=(cm.viridis(np.clip(t/6,0,1))[...,:3]*255).astype('u1'); im[t<0.3]=30; im[t>6]=(im[t>6]*0+np.array([255,120,220]))
    big=Image.fromarray(im); dr=ImageDraw.Draw(big)
    for e in json.load(open(R+'malibu_fronts/houses.json'))['edges']:
        q,w=su([e['from'],e['to']]); w=abs(w)
        dr.line([(q[0]/P,(w[0]-6)/P),(q[1]/P,(w[1]-6)/P)],fill='red' if e['green'] else 'cyan',width=2)
    big.save('strip.png'); print(big.size)
    row=int(150/P); f=4
    for part in range(4):
        sh=Image.new('RGB',(row*2,5*(H*2+20)))
        for r in range(5):
            q=(part*5+r)*row
            if q>=W: break
            sh.paste(big.crop((q,0,q+row,H)).resize((row*2,H*2),0),(0,r*(H*2+20)+18)); ImageDraw.Draw(sh).text((4,r*(H*2+20)+3),str(15085+(part*5+r)*150)+' ff',fill='white')
        sh.save(f'laser{part}.png')
