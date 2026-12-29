from common import *; from points import around
d={w['id']:[pl.metres(g['lon'],g['lat']) for g in w['geometry']] for w in json.load(open('rail.json'))['elements']}
A=LineString(d[650427035]+d[1223040143][1:]+d[346995368][1:]+d[650427033][1:])   # one track, eastern embankment to the west
B=LineString((d[650427034]+d[267159395][1:]))
s=np.arange(0,A.length,5.); P=np.array([A.interpolate(v).coords[0] for v in s]); Q=np.array([B.interpolate(B.project(__import__('shapely').Point(p))).coords[0] for p in P]); M=(P+Q)/2
x0,z0=M.min(0)-15; x1,z1=M.max(0)+15; C,K=around(x0,z0,x1,z1); print(len(C),np.unique(K,return_counts=True))
u=np.gradient(M,axis=0); u/=np.hypot(*u.T)[:,None]; r=np.c_[-u[:,1],u[:,0]]
for k in range(0,len(s),2):
    e=C[:,:2]-M[k]; a=e@u[k]; o=e@r[k]; m=abs(a)<2.0; row=[]
    for c in (-8,-6,-5,-4,-2,0,2,4,5,6,8):
        q=m&(abs(o-c)<.5); y=C[q,2]; row.append('%5.1f'%np.median(y) if q.sum()>3 else '  -  ')
    g=C[m&(K==2)&(abs(o)<14),2]; print('%4d way %4d off %5.1f gap %4.1f'%(s[k],WAY.project(__import__('shapely').Point(M[k])),WAY.distance(__import__('shapely').Point(M[k])),np.hypot(*(P[k]-Q[k]))),' '.join(row),'ground %.1f'%np.median(g) if len(g) else '')
np.save('viaduct.npy',M)
