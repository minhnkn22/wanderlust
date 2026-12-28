from common import *; from points import around; from shapely.geometry import Point
from scipy.ndimage import gaussian_filter1d as gf
d={w['id']:[pl.metres(g['lon'],g['lat']) for g in w['geometry']] for w in json.load(open('rail.json'))['elements']}
A=LineString(d[30607561]+d[650427035][1:]+d[1223040143][1:]+d[346995368][1:]+d[650427033][1:])
s=np.arange(0,A.length,2.); P=np.array([A.interpolate(v).coords[0] for v in s]); u=np.gradient(P,axis=0); u/=np.hypot(*u.T)[:,None]; r=np.c_[-u[:,1],u[:,0]]
x0,z0=P.min(0)-15; x1,z1=P.max(0)+15; C,K=around(x0,z0,x1,z1)
L=[];R=[];Y=[];G=[];up=[];low=[]
for k in range(len(s)):
    e=C[:,:2]-P[k]; near=np.abs(e).max(1)<16; e=e[near]; y=C[near,2]; kk=K[near]; a=e@u[k]; o=e@r[k]; m=abs(a)<1.5
    g=np.median(y[m&(kk==2)&(abs(o)<14)]) if (m&(kk==2)).any() else np.nan
    c=m&(abs(o)<1); top=np.median(y[c]) if c.any() else np.nan
    q=m&(abs(y-top)<.9); b=np.arange(-14,14,.5); h=np.histogram(o[q],b)[0]>1
    i=int((0+14)/.5); 
    l=i
    while l>0 and h[l-1:l+1].any(): l-=1
    t=i
    while t<len(h)-1 and h[t:t+2].any(): t+=1
    L.append(b[l]);R.append(b[t]);Y.append(top);G.append(g)
    m2=(abs(a)<1)&(o>b[l]-1)&(o<b[t]+1); up.append((m2&(y>top+3)&(y<top+9)).sum()); low.append((m2&(y<top-2.6)&(y>g+1.2)).sum())
for k in range(0,len(s),4): print('%4d way %4d  L %5.1f R %5.1f  top %.1f ground %.1f  over %d under %s'%(s[k],WAY.project(Point(P[k])),L[k],R[k],Y[k],G[k],max(up[k:k+4]),low[k:k+4]))
np.savez('viaduct.npz',s=s,P=P,L=L,R=R,Y=Y,G=G,up=up,low=low)
