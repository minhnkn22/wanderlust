import sys,numpy as np
sys.path.insert(0,"/Users/nmmacmini/Wanderlust-native/work/dewey-engine"); from tools.streets import envelope
S="/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/"
a,k=envelope.read(S+"sources/streets/sm/solid.npz"); g=np.fromfile("/Users/nmmacmini/Wanderlust-native/work/sm-homes/rev/now.bin","<f4").reshape(-1,7); t=np.fromfile(S+"game/data/story/sm/walls.bin","<f4").size//5
g=g[t:]; print(len(a),len(g))
from scipy.spatial import cKDTree
n=lambda w: np.where((w[:,:1]+w[:,1:2]*1e-3)<(w[:,2:3]+w[:,3:4]*1e-3),w,w[:,[2,3,0,1]])
d,_=cKDTree(n(g[:,:4])).query(n(a)); m=d>.05; print("ours not in the game",m.sum(),{str(x):int((m&(k==x)).sum()) for x in np.unique(k)},a[m][:5].round(2).tolist(),k[m][:5], d[m].max() if m.any() else 0)
d,_=cKDTree(n(a)).query(n(g[:,:4])); m=d>.05; print("the game's not in ours",m.sum(), "of them over the road",(g[m][:,5]>g[m][:,6]+2).sum()); q=g[m]; q=q[q[:,5]<=q[:,6]+2]; print(np.hypot(q[:,2]-q[:,0],q[:,3]-q[:,1]).round(1)[:20],q[::200].round(1).tolist())
