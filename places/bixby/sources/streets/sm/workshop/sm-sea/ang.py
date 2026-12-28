from common import *; from PIL import Image,ImageDraw
from scipy.ndimage import map_coordinates as mc
r=np.array(json.load(open(R+'tests/streets_route.json'))['at']).reshape(-1,2); e=r[-45:]; print(len(r),e[0],e[-1])
x0,z0=e.min(0)-25; x1,z1=e.max(0)+25; F=8; X,Z=np.meshgrid(np.arange(x0,x1,1/F),np.arange(z0,z1,1/F)); 
def shot(folder,n=None):
    I=np.zeros((*X.shape,3),'u1'); ii=np.floor(X/64).astype(int); jj=np.floor(Z/64).astype(int)
    for a,b in set(zip(ii.ravel(),jj.ravel())):
        p=folder+f'{a}_{b}.webp'
        if not os.path.exists(p): continue
        g=np.asarray(Image.open(p).convert('RGB')).astype(float); n=g.shape[0]; m=(ii==a)&(jj==b); I[m]=np.stack([mc(g[...,k],[(Z[m]/64-b)*n-.5,(X[m]/64-a)*n-.5],order=1,mode='nearest') for k in range(3)],-1).clip(0,255)
    return Image.fromarray(I)
A=shot(W+'photo/naip2022/'); D=ImageDraw.Draw(A)
bl=json.load(open(R+'game/data/story/sm_street/block.json'))['cars']
for c in bl:
    x,z=(c['at'][0]-x0)*F,(c['at'][1]-z0)*F; D.ellipse([x-6,z-6,x+6,z+6],outline=(255,0,0))
for k in range(0,45,5): D.text(((e[k][0]-x0)*F,(e[k][1]-z0)*F),str((len(r)-45+k)*5),fill=(255,255,0))
A.save('ang.png'); print(A.size,x0,z0)
