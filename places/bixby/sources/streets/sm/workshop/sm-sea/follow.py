# follow.py: a kerb's line along a street from the laser's steps: the best path near a rough guide
from view import *
from shapely.geometry import LineString as LS
def guide(g,s): g=np.array(g,float); return np.interp(s,g[:,0],g[:,1])
def follow(st,g,sign,band=1.3,tol=.1,least=.018):
    """g: [[s, o], ...] rough places; sign: +1 the ground steps up to the left, -1 up to the right. Gives [[s,o],...] and how much of it was seen."""
    s=np.arange(g[0][0],g[-1][0]+.01,.25); o0=guide(g,s); k=int(band/.1); off=np.arange(-k,k+1)*.1
    S=np.clip((s/.25).astype(int),0,st.step.shape[0]-1); V=((st.half-(o0[:,None]+off[None]))/.1).astype(int); ok=(V>=0)&(V<st.step.shape[1]); E=np.where(ok,st.step[S[:,None],np.clip(V,0,st.step.shape[1]-1)],0)*sign
    E=np.clip(E,0,.14); best=np.zeros_like(E); back=np.zeros(E.shape,int); pull=.0006*(off/band)**2; best[0]=E[0]-pull
    mv=np.arange(-2,3); slope=np.gradient(o0)/.1
    for i in range(1,len(s)):
        c=np.stack([np.roll(best[i-1],m)-.012*abs(m) for m in mv])
        for a,m in enumerate(mv):
            if m>0: c[a,:m]=-9e9
            if m<0: c[a,m:]=-9e9
        w=c.argmax(0); best[i]=c[w,np.arange(len(off))]+E[i]-pull; back[i]=np.arange(len(off))-mv[w]
    j=np.zeros(len(s),int); j[-1]=best[-1].argmax()
    for i in range(len(s)-1,0,-1): j[i-1]=back[i,j[i]]
    e=E[np.arange(len(s)),j]; seen=ndimage.uniform_filter1d((e>least).astype(float),13)>.5
    o=o0+off[j]
    if seen.sum()>3: o=np.interp(s,s[seen],o[seen]) 
    o=ndimage.gaussian_filter1d(o,6); line=np.array(LS(np.c_[s,o]).simplify(tol).coords)
    return [[round(float(a),1),round(float(b),2)] for a,b in line],seen,s
