"""Bake the MIT WebXR generic left hand into three steering poses.
Usage: python3 art/grip.py /path/to/generic-hand/left.glb from @webxr-input-profiles/assets 1.0.20.
"""
from pathlib import Path
import sys,zlib
import json,struct,numpy as np
b=open(sys.argv[1],'rb').read()
end=20+struct.unpack_from('<I',b,12)[0]
g=json.loads(b[20:end])
def attr(i):
 a=g['accessors'][i];v=g['bufferViews'][a['bufferView']]
 return np.frombuffer(b,dtype={5121:'u1',5123:'u2',5126:'f4'}[a['componentType']],count=a['count']*{'VEC2':2,'VEC3':3,'VEC4':4,'SCALAR':1,'MAT4':16}[a['type']],offset=end+8+v.get('byteOffset',0)).reshape(a['count'],-1)
J=np.array([g['nodes'][n]['translation'] for n in g['skins'][0]['joints']])
def local(v):
    p=v-J[24]
    return p[:,[0,2,1]]*[1,-1,1]
V=local(attr(0))
J=local(J)
def rot(a,u=0):
    c,s=np.cos(a),np.sin(a)
    x,y=np.cos(u),np.sin(u)
    return np.array([[c,0,-s],[0,1,0],[s,0,c]])@np.array([[1,0,0],[0,x,-y],[0,y,x]])
def pose(mode):
    # Horizontal hand origin at the carpal joint. Curl progressively about each joint.
    r=np.tile(np.eye(3),(25,1,1));t=np.zeros_like(J)
    def bend(i,a,u=0):
        r[i]=rot(a,u)
        t[i]=(r[i+1]-r[i])@J[i]+t[i+1]
    for i in range(4):
        base=5*i+3
        a,b,c=[[.42,1.91,3.04],[.18,.46,.69],[.16,.25,.32]][mode if mode!=2 or i>1 else 0]
        for k,v in enumerate([a,b,c,c]):
            bend(base-k,v+(-.19 if i==0 else -.08 if i==1 else 0),(.11 if i<2 else -.042) if mode==0 else (.10 if mode==2 and i==0 else 0))
    bend(23,.08,-.16)
    bend(22,.87 if mode==0 else .41,-.51 if mode==0 else -.28)
    bend(21,.57 if mode==0 else .2,-.53)
    bend(20,.42,-.53)
    p=np.zeros_like(V)
    for j,w in zip(attr(3).T,attr(4).T):
        p+=(np.einsum('ijk,ik->ij',r[j],V)+t[j])*w[:,None]
    return p
_,vi,inv=np.unique(V.round(6),axis=0,return_index=True,return_inverse=True)
points=np.hstack([pose(i)[vi] for i in range(3)])
faces=inv.ravel()[attr(5).reshape(-1,3)]
# Remove the VR wrist cap and grow a continuous forearm out to the cuff.
# Keep the winding of each boundary half-edge.
from collections import Counter
faces=faces[V[vi][faces][...,2].min(axis=1)<.002]
edges=[(a,b) for f in faces for a,b in zip(f,np.roll(f,-1))]
counts=Counter(tuple(sorted(e)) for e in edges)
rim=[e for e in edges if counts[tuple(sorted(e))]==1]
ids=sorted(set(a for a,b in rim))
rest=V[vi].copy()
for z,rx,ry in [(.018,.020,.026),(.031,.021,.027),(.056,.025,.031),(.087,.031,.038),(.126,.036,.044),(.152,.039,.046)]:
    next_ring={a:len(points)+i for i,a in enumerate(ids)}
    theta=np.arctan2(rest[ids,1]/.026,rest[ids,0]/.020)
    ring=np.column_stack((rx*np.cos(theta),ry*np.sin(theta),np.full(len(ids),z)))
    rest=np.vstack((rest,ring))
    points=np.vstack((points,np.tile(ring,(1,3))))
    faces=np.vstack((faces,[(b,a,next_ring[a]) for a,b in rim],[(b,next_ring[a],next_ring[b]) for a,b in rim]))
    ids=list(next_ring.values())
    rim=[(next_ring[a],next_ring[b]) for a,b in rim]
# Loop subdivision to soften knuckles
def smooth(v,faces):
    adj=[set() for _ in v];edges={};data=list(v);out=[]
    for face in faces:
        for a,b,c in [np.roll(face,k) for k in range(3)]:
            adj[a].add(b);adj[b].add(a)
            edges.setdefault(tuple(sorted((a,b))),[]).append(c)
    ids={}
    for (a,b),neighbors in edges.items():
        ids[a,b]=ids[b,a]=len(data)
        data.append((v[a]+v[b])*.375+(v[neighbors].mean(axis=0)*.25))
    for i,n in enumerate(adj):
        if n:data[i]=.625*v[i]+.375*v[list(n)].mean(axis=0)
    for a,b,c in faces:
        i,j,k=ids[a,b],ids[b,c],ids[c,a]
        out.extend([(a,i,k),(i,b,j),(k,j,c),(i,j,k)])
    return np.array(data),np.array(out)
# Keep a rest-space coordinate for skin, joint folds and nail beds as
# the three poses blend. Narrow the spread of the two extended fingers.
points[:,7]+=np.clip((-points[:,8]-.095)*24,0,1)*np.where(points[:,7]>.009,-.002,np.where(points[:,7]>-.018,.002,0))
points,faces=smooth(np.hstack([points,rest]),faces)
points,faces=smooth(points,faces)
rest,points=points[:,9:],points[:,:9]
# The little finger reaches the wheel at a different angle than the
# index finger. Bias the knuckles and constrain flesh to the rim.
x,y,z=points[:,:3].T
z-=np.clip((-y-.010)*.62,0,.023)*np.clip((-z-.03)*24,0,1)
x+=np.clip((-y-.016)*.32,0,.010)*np.clip((-z-.05)*42,0,1)
# Place the thumb pad in opposition to the curled fingers. Ease the tip
# towards the inside of the rim and retain the original gesture morphs.
def smoothstep(v,a,b):
    t=np.clip((v-a)/(b-a),0,1)
    return t*t*(3-2*t)
thumb=smoothstep(rest[:,1],.032,.066)
t=thumb*smoothstep(-rest[:,2],.048,.101)
x-=.008*t
y-=.019*t
z-=.011*t*t
# Tendon ridges fan from the wrist into four metacarpal heads. Preserve
# the silhouette of the nail side and the wrist joint in every hand pose.
rx,ry,rz=rest.T
dorsal=(1-smoothstep(rx,-.011,.003))*smoothstep(-rz,.015,.053)*(1-smoothstep(-rz,.093,.115))
for joint in [-.043,-.025,-.004,.018]:
    dist=ry-joint*(.33+smoothstep(-rz,.005,.095)*.67)
    ridge=np.exp(-(dist/.005)**2)*.00084
    head=np.exp(-(dist/.009)**2-((rz+.086)/.012)**2)*.0026
    points[:,::3]-=(dorsal*(ridge+head))[:,None]
u=.215-x
radius=np.hypot(u,y)
q=radius-.180
w=z+.096
push=np.maximum(0,.0200/np.maximum(.002,np.hypot(q,w))-1.)
x-=q*push*u/radius
y+=q*push*y/radius
z+=w*push
payload=struct.pack('<II',len(points),faces.size)+np.round(points.T.reshape(3,3,-1).transpose(0,2,1)*100000).astype('<i2').tobytes()+faces.astype('<u2').tobytes()+np.round(rest*100000).astype('<i2').tobytes()
Path('src/assets/grip.bin').write_bytes(zlib.compress(payload,9))
