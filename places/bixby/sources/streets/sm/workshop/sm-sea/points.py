from common import *
def square(i,j):
    f=W+"laser/%d_%d.npz"%(i,j)
    if not os.path.exists(f): return None
    d=np.load(f); return np.column_stack([d["x"]/100+i*128,d["z"]/100+j*128,d["y"]/100]),d["kind"],d["nth"]
def around(x0,z0,x1,z1):
    P,K=[],[]
    for i in range(int(x0//128),int(x1//128)+1):
        for j in range(int(z0//128),int(z1//128)+1):
            g=square(i,j)
            if g is None: continue
            p,k,_=g; m=(p[:,0]>=x0)&(p[:,0]<x1)&(p[:,1]>=z0)&(p[:,1]<z1); P.append(p[m]); K.append(k[m])
    return (np.concatenate(P),np.concatenate(K)) if P else (np.zeros((0,3)),np.zeros(0,"u1"))
