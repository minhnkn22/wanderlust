# canopy.py: how high plants (and houses) stand within 64 m of the way, every 0.5 m, from the points in laser/: canopy.npz. Also where pulses came back twice, which leaves do and roofs do not
from common import *
from tools.measuring import canopy
S=.5; A=(-660.,-1424.); N=(int(2850/S),int(1330/S))
H=np.zeros(N,"f4"); M=np.zeros(N,"u2"); G=np.zeros(N,"u2")
for n in sorted(os.listdir(W+"laser")):
    if not n.endswith(".npz"): continue
    a,b=map(int,n[:-4].split("_")); x0,z0=a*128,b*128; pad=30
    X=[]
    for i in(-1,0,1):
        for j in(-1,0,1):
            f=W+"laser/%d_%d.npz"%(a+i,b+j)
            if os.path.exists(f):
                d=np.load(f); k=(d["x"]>x0-pad)&(d["x"]<x0+128+pad)&(d["z"]>z0-pad)&(d["z"]<z0+128+pad); X.append([d[q][k] for q in("x","z","y","kind","nth")])
    x,z,y,kind,nth=(np.concatenate(v) for v in zip(*X))
    first=(round((x0-A[0])/S),round((z0-A[1])/S)); size=(256,256)
    if first[0]<0 or first[1]<0 or first[1]+256>N[0] or first[0]+256>N[1]: print("beside",n); continue
    P=60; f2=(first[0]-P,first[1]-P); s2=(256+2*P,256+2*P)
    h,g,e=canopy.above(x.astype("f8"),z.astype("f8"),y.astype("f8"),kind,A,S,s2,f2)
    here=np.s_[first[1]:first[1]+256,first[0]:first[0]+256]; cut=np.s_[P:-P,P:-P]
    H[here]=h[cut]; k=~np.isin(kind,(2,7,18)); i=canopy.cell((x-A[0])/S)-first[0]; j=canopy.cell((z-A[1])/S)-first[1]; k&=(i>=0)&(j>=0)&(i<256)&(j<256)
    m=np.zeros((256,256),int); np.add.at(m,(j[k&(nth>1)],i[k&(nth>1)]),1); M[here]=m
    m=np.zeros((256,256),int); np.add.at(m,(j[k],i[k]),1); G[here]=m
np.savez_compressed(W+"canopy.npz",height=H,later=M,echoes=G,at=np.array(A),step=S); print(H.shape,(H>3).mean(),H.max())
