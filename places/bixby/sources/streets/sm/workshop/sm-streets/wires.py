from common import *
import numpy as np,shapely
from scipy.spatial import cKDTree
P=np.load("pw/up.npy").astype("f8"); T_=np.load("pw/thin.npy")
Q=P[P[:,2]>6.2]; t=cKDTree(Q); n3=np.array([len(x) for x in t.query_ball_point(Q,1.0)])
F=Q[n3<14]; tf=cKDTree(F[:,:2]); print("lonely points",len(F))
# places a wire may hang from: tops of columns and of short level things
o=np.load("pw/posts.npy"); A=[(a,b,c) for a,b,c in o[(o[:,2]>7)&(o[:,4]>=4)][:,:3]]
for r in T_:
    m=(r[:3]+r[3:6])/2; l=r[6]
    if l<4.5 and m[2]>7.5: A.append(tuple(m))
A=np.array(A); keep=[]
for i in np.argsort(-A[:,2]):
    if all(np.hypot(*(A[i,:2]-A[j,:2]))>1.8 for j in keep): keep.append(i)
A=A[keep]; print("anchors",len(A)); ta=cKDTree(A[:,:2]); E=[]
for i,j in ta.query_pairs(75):
    a,b=A[i],A[j]; L=np.hypot(*(b-a)[:2])
    if L<14: continue
    u=(b-a)[:2]/L; I=np.array(tf.query_ball_point((a+b)[:2]/2,L/2+1)); v=F[I]; s=(v[:,:2]-a[:2])@u; w=(v[:,:2]-a[:2])@[-u[1],u[0]]
    k=(abs(w)<1.4)&(s>2)&(s<L-2)&(v[:,2]>min(a[2],b[2])-3.5)&(v[:,2]<max(a[2],b[2])+1.5)
    if k.sum()<8: continue
    # lateral position must be the same all along: histogram of w at .25
    ww=w[k]; sk=s[k]; best=0
    for c in np.arange(-1.3,1.31,.15):
        kk=abs(ww-c)<.22; cov=len(set((sk[kk]//3).astype(int)))/((L-4)/3)
        best=max(best,cov)
    if best>.6: E.append((i,j,L,best,k.sum()))
E.sort(key=lambda e:-e[3]); print(len(E)); [print(A[e[0]].round(1),A[e[1]].round(1),"%.0f m cov %.2f n%d"%e[2:]) for e in E[:70]]
np.save("pw/anchors.npy",A); np.save("pw/wires.npy",np.array(E))
