"""Every corner of the stands' towels against the drawn sand under it, from the packed scenery."""
import sys, json, struct, numpy as np
from pathlib import Path
D=Path(sys.argv[1])
def load(p):
    b=p.read_bytes(); n=struct.unpack('<I',b[12:16])[0]; j=json.loads(b[20:20+n]); bin_=b[28+n:]
    def acc(i):
        a=j['accessors'][i]; v=j['bufferViews'][a['bufferView']]; t={5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1'}[a['componentType']]
        k={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]; o=v.get('byteOffset',0)+a.get('byteOffset',0)
        assert 'byteStride' not in v or v['byteStride']==k*np.dtype(t).itemsize
        return np.frombuffer(bin_,t,a['count']*k,o).reshape(-1,k)
    for m in j['nodes']:
        if 'mesh' in m:
            for q in j['meshes'][m['mesh']]['primitives']:
                pos=acc(q['attributes']['POSITION']).astype('f8'); idx=acc(q['indices']).ravel() if 'indices' in q else np.arange(len(pos))
                yield m.get('name',''),pos,idx.reshape(-1,3),(acc(q['attributes']['COLOR_0']) if 'COLOR_0' in q['attributes'] else None)
tri=[]
for f in D.glob('-*_-*.glb'):
    for n,p,i,c in load(f):
        if n=='Terrain surface': tri.append(p[i])
T=np.concatenate(tri); lo=T[:,:,[0,2]].min(1); hi=T[:,:,[0,2]].max(1); print('terrain',T.shape, T.min((0,1)),T.max((0,1)))
def sand(x,z):
    k=np.where((lo[:,0]<=x)&(hi[:,0]>=x)&(lo[:,1]<=z)&(hi[:,1]>=z))[0]; best=None
    for a,b,c in T[k]:
        m=np.array([[a[0]-c[0],b[0]-c[0]],[a[2]-c[2],b[2]-c[2]]]); d=np.linalg.det(m)
        if abs(d)<1e-12: continue
        u,v=np.linalg.solve(m,[x-c[0],z-c[2]])
        if min(u,v,1-u-v)>=-1e-6:
            y=u*a[1]+v*b[1]+(1-u-v)*c[1]; best=y if best is None else max(best,y)
    return best
for f in sorted(D.glob('r*.glb')):
    for n,p,i,c in load(f):
        if len(i)==460:   # 2 towels x 5 umbrellas x 23 quads
            g=[(q[1]-s) for q in p for s in [sand(q[0],q[2])] if s is not None]
            g=np.array(g); print(f.name,n,len(p),'corners over sand',len(g),'low',np.round(np.percentile(g,[0,50]),3),'high',np.round(np.percentile(g,[50,100]),3))
