# masts.py LEG: signal masts out of the laser: foot, way of the arm, its length, reach of the lamp; found_LEG.json and pictures
import sys; LEGN=sys.argv[1]
from mlook import *
from scipy.spatial import cKDTree
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
sys.path.insert(0,W+"src"); from kerb import edges
J=[397,846,1099,1282,1512,1878,2244,2610,2966,3215,3424,3630,3753,3875,3997,4118,4240,4363,4491,4698,4910,5121,5577]
edge=edges(W+f"pw/{LEGN}_lanes.npz"); out={}
def lines(q,lo,hi,r=1.3,least=9,long=2.6):
    v=q[(q[:,2]>lo)&(q[:,2]<hi)]; T=cKDTree(v[:,:2]); nb=T.query_ball_point(v[:,:2],r); U=np.zeros((len(v),2)); ok=np.zeros(len(v),bool)
    for i,n in enumerate(nb):
        if len(n)<4: continue
        w=v[n,:2]-v[n,:2].mean(0); e,V=np.linalg.eigh(w.T@w/len(n)); 
        if e[0]<.05 and e[0]<.16*e[1]: ok[i]=1; U[i]=V[:,1]
    v,U=v[ok],U[ok]
    if len(v)<least: return []
    T=cKDTree(v[:,:2]); P=np.array(sorted(T.query_pairs(2.2)))
    if not len(P): return []
    d=v[P[:,1],:2]-v[P[:,0],:2]; cr=lambda a,b:abs(a[:,0]*b[:,1]-a[:,1]*b[:,0]); k=(cr(U[P[:,0]],U[P[:,1]])<.35)&((cr(U[P[:,0]],d)<.45)|(np.hypot(*d.T)<.6)); P=P[k]
    _,L=connected_components(coo_matrix((np.ones(len(P)),(P[:,0],P[:,1])),shape=(len(v),)*2),directed=False); R=[]
    for l in range(L.max()+1):
        w=v[L==l]
        if len(w)<least: continue
        m=np.median(w[:,:2],0); u=np.linalg.svd(w[:,:2]-m,full_matrices=False)[2][0]; a=(w[:,:2]-m)@u; b=abs((w[:,:2]-m)@[-u[1],u[0]])
        if np.ptp(a)>long and np.percentile(b,80)<.42: R.append((m+u*a.min(),m+u*a.max(),float(np.median(w[:,2])),len(w)))
    return R
for s in [s for s in J if (s<2990)==(LEGN=="olympic")]:
    c,q=pts(s,40); hold=lines(q,4.9,7.7); lamp=lines(q,7.8,12.4,least=5,long=1.2); rows=[]
    for a,b,z,n in hold:
        if edge(a)>edge(b): a,b=b,a
        if edge(b)<.6 or not -6<edge(a)<3.5: continue
        u=(b-a)/np.hypot(*(b-a)); l=float(np.hypot(*(b-a)))
        # the arm begins a little beyond the last echo: at the nearest place behind the kerb
        k=next((d for d in np.arange(0,5,.2) if edge(a-u*d)<-.35),.3); a=a-u*k; l+=k; reach=0.
        for f,t,y,_ in lamp:
            for e,o in((f,t),(t,f)):
                x=(o-a)@u; 
                if abs((o-a)@[-u[1],u[0]])<.7 and x>1 and np.hypot(*(e-a))<3.5: reach=max(reach,float(x))
        if l>3: rows.append([round(float(v),2) for v in (*a,*u,l,reach)])
    rows.sort(key=lambda r:-r[4]); keep=[]
    for r in rows:
        if all(np.hypot(r[0]-o[0],r[1]-o[1])>2.5 for o in keep): keep.append(r)
    out[str(s)]=keep; print(s,len(keep),flush=True)
json.dump(out,open(W+f"found_{LEGN}.json","w"))
K=list(out); L=[draw(int(s),R=34,px=9,rows=out[s]) for s in K]
for n in range(0,len(L),6):
    S=Image.new("RGB",(L[0].width*3,L[0].height*2)); [S.paste(I,(i%3*I.width,i//3*I.height)) for i,I in enumerate(L[n:n+6])]; S.save(W+f"masts_{LEGN}_{n//6}.jpg",quality=88)
