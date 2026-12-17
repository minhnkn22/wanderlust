"""Build the measured figure from the CC0 MakeHuman hm08 base mesh.

    python3 art/figure.py /path/to/makehuman/makehuman/data

Inputs and hashes are in art/figure-inputs.json. The script writes
src/assets/figure.bin and src/data/figure.json. NumPy and Pillow are required.

The walker, garments and shaders were authored on an earlier rig with a short
trunk and long legs. Its joints are kept in art/pattern-rig.json as the
pattern space. This script poses hm08 on those joint names, measures the real
joint positions, and stores for every joint the pattern position, the measured
position and the stretch between them. Skinning applies that stretch, so the
body, the coat and every other bound mesh take the measured proportions while
their authored coordinates stay valid.

The shirt and trousers come from the hm08 tights helper. The shoes are lofted
around the foot. Nothing here is surveyed clothing.
"""
import sys, json, struct, zlib, io, hashlib
from collections import defaultdict
from pathlib import Path
import numpy as np

HERE=Path(__file__).resolve().parent
INPUTS=json.loads((HERE/'figure-inputs.json').read_text())
D=Path(sys.argv[1]) if len(sys.argv)>1 else Path('makehuman/makehuman/data')
def checked(name):
    p=D/name
    if hashlib.sha256(p.read_bytes()).hexdigest()!=INPUTS['files'][name]:
        raise ValueError(f'{name} differs from art/figure-inputs.json')
    return p
def load_base():
    text=checked('3dobjs/base.obj').read_text()
    v=[];vt=[];groups={};g=None
    for l in text.splitlines():
        if l.startswith('v '): v.append(l.split()[1:4])
        elif l.startswith('vt '): vt.append(l.split()[1:3])
        elif l.startswith('g '): g=l[2:].strip(); groups.setdefault(g,[])
        elif l.startswith('f '): groups[g].append([tuple(int(x)-1 for x in a.split('/')[:2]) for a in l.split()[1:]])
    return np.array(v,float),np.array(vt,float),groups
def target(name):
    rows=[l.split() for l in checked('targets/'+name).read_text().splitlines() if l.strip() and not l.startswith('#')]
    if not rows: return np.zeros(0,int),np.zeros((0,3))
    t=np.array(rows,float)
    return t[:,0].astype(int),t[:,1:]
def apply(v,items):
    v=v.copy()
    for name,w in items:
        i,d=target(name); v[i]+=w*d
    return v
def recipe(sex):
    s={'f':'female','m':'male'}[sex]
    return [(f'macrodetails/universal-{s}-young-averagemuscle-averageweight.target',1)]+[(f'macrodetails/{e}-{s}-young.target',1/3) for e in ('caucasian','african','asian')]
def skeleton(v):
    s=json.loads(checked('rigs/default.mhskel').read_text())
    J={k:v[np.array(ids)].mean(0) for k,ids in s['joints'].items()}
    bones={k:dict(parent=b['parent'],head=J[b['head']],tail=J[b['tail']]) for k,b in s['bones'].items()}
    return bones
def weights(n):
    w=json.loads(checked('rigs/default_weights.mhw').read_text())['weights']
    return w
def pattern_rig():
    return json.loads((HERE/'pattern-rig.json').read_text())

TAU=.103*.925   # pattern units per MakeHuman decimetre, shared with the portrait
def joints_mh(b,v):
    """MakeHuman joint positions keyed by walker bone names."""
    J={}
    hip=(b['upperleg01.L']['head']+b['upperleg01.R']['head'])/2
    J['HipMid']=hip
    J['Hips']=b['spine05']['tail']; J['Spine']=b['spine04']['tail']; J['Spine1']=b['spine03']['tail']
    J['Spine2']=b['spine02']['tail']; J['Neck']=b['spine01']['tail']; J['Head']=b['neck03']['tail']
    J['HeadTop_End']=b['head']['tail']
    for s,c in (('Left','L'),('Right','R')):
        g=lambda n:b[n+'.'+c]
        J[s+'Shoulder']=g('clavicle')['head']; J[s+'Arm']=g('upperarm01')['head']
        J[s+'ForeArm']=g('upperarm02')['tail']; J[s+'Hand']=g('wrist')['head']
        for i,name in enumerate(['Thumb','Index','Middle','Ring','Pinky'],1):
            for k in (1,2,3): J[f'{s}Hand{name}{k}']=g(f'finger{i}-{k}')['head']
            J[f'{s}Hand{name}4']=g(f'finger{i}-3')['tail']
        J[s+'UpLeg']=g('upperleg01')['head']; J[s+'Leg']=g('upperleg02')['tail']; J[s+'Foot']=g('foot')['head']
        J[s+'ToeBase']=np.mean([g(f'toe{k}-1')['head'] for k in range(1,6)],0)
        J[s+'Toe_End']=np.mean([g(f'toe{k}-{3 if k>1 else 2}')['tail'] for k in range(1,6)],0)
    return J

def bone_of(name):
    """Walker bone that carries a MakeHuman bone's weights."""
    c='Left' if name.endswith('.L') else 'Right' if name.endswith('.R') else ''
    n=name[:-2] if c else name
    if n in('root','pelvis','spine05','spine04'):return 'Hips'
    if n=='spine03':return 'Spine'
    if n=='spine02':return 'Spine1'
    if n in('spine01','breast'):return 'Spine2'
    if n in('neck01','neck02'):return 'Neck'
    if n in('clavicle','shoulder01'):return c+'Shoulder'
    if n.startswith('upperarm'):return c+'Arm'
    if n.startswith('lowerarm'):return c+'ForeArm'
    if n=='wrist' or n.startswith('metacarpal'):return c+'Hand'
    if n.startswith('finger'):
        i,k=int(n[6]),int(n[8]);return f"{c}Hand{['Thumb','Index','Middle','Ring','Pinky'][i-1]}{k}"
    if n.startswith('upperleg'):return c+'UpLeg'
    if n.startswith('lowerleg'):return c+'Leg'
    if n=='foot':return c+'Foot'
    if n.startswith('toe'):return c+'ToeBase'
    return 'Head'

def unit(a):return a/np.linalg.norm(a)
def frame(axis,ref):
    x=unit(axis); z=unit(np.cross(x,ref)); y=np.cross(z,x)
    return np.stack([x,y,z],1)   # columns

O=np.array([0,6.24,.5]); C=np.array([0,.022,.012])   # portrait origin and its seat on the Head joint
ARMS=('Shoulder','Arm','ForeArm','Hand');LEGS=('UpLeg','Leg','Foot','Toe')
TORSO={'Hips','Spine','Spine1','Spine2','Neck','Head'}
def smooth(x,a,b):
    t=np.clip((x-a)/(b-a),0,1);return t*t*(3-2*t)

def solve():
    v0,vt,groups=load_base()
    v=(apply(v0,recipe('f'))+apply(v0,recipe('m')))/2
    ring=smooth(v0[:,1],5.2,5.77)[:,None]
    v=v*(1-ring)+v0*ring
    b=skeleton(v); J=joints_mh(b,v)
    floor=v[:13380,1].min()
    rig=pattern_rig(); names=[r[0] for r in rig]; idx={n:i for i,n in enumerate(names)}
    P={r[0]:np.array(r[2:]) for r in rig}; par={r[0]:(rig[r[1]][0] if r[1]>=0 else None) for r in rig}
    kids={}
    for n in names:
        if par[n]:kids.setdefault(par[n],[]).append(n)
    P['HipMid']=(P['LeftUpLeg']+P['RightUpLeg'])/2
    # Walker joints run through the middle of the trunk and legs, front to back.
    W0=np.zeros((len(v),2))
    for bone,rows in weights(0).items():
        r=np.array(rows);k=bone_of(bone)
        if any(t in k for t in ARMS):np.add.at(W0[:,0],r[:,0].astype(int),r[:,1])
        if any(t in k for t in LEGS):np.add.at(W0[:,1],r[:,0].astype(int),r[:,1])
    bodyv=v[:13380];armw=W0[:13380,0];legw=W0[:13380,1]
    def mid(y,mask):
        z=bodyv[mask&(np.abs(bodyv[:,1]-y)<.25),2]
        return (z.min()+z.max())/2
    for n,k in (('HipMid',1),('Hips',1),('Spine',1),('Spine1',1),('Spine2',1),('Neck',.5)):
        J[n]=J[n]+[0,0,k*(mid(J[n][1],armw<.05)-J[n][2])]
    for s_,sg in (('Left',1),('Right',-1)):
        for n in ('UpLeg','Leg'):
            j=J[s_+n];J[s_+n]=j+[0,0,mid(j[1]-(.6 if n=='UpLeg' else 0),(legw>.5)&(np.sign(bodyv[:,0])==sg))-j[2]]
    J['Head']=O-C/TAU
    J['Neck']=J['Neck']-[0,.55,0]
    Rot={};Dm={};Lm={}
    for n in names:
        s='Left' if n.startswith('Left') else 'Right'
        if n.endswith('_End') or n[-1]=='4':
            Rot[n]=Rot[par[n]];Dm[n]=Dm[par[n]];Lm[n]=Lm[par[n]];continue
        if n in TORSO or n.endswith('Foot') or n.endswith('ToeBase'):
            R=np.eye(3)
            if n=='Head':k=np.array([TAU]*3)
            elif n in TORSO:
                a,c=('HipMid','Spine') if n=='Hips' else (n,kids[n][0])
                k=np.array([TAU,(P[c]-P[a])[1]/(J[c]-J[a])[1],TAU])
            else:
                ky=P[s+'Foot'][1]/(J[s+'Foot'][1]-floor)
                kz=(P[s+'ToeBase']-P[s+'Foot'])[2]/(J[s+'ToeBase']-J[s+'Foot'])[2]
                k=np.array([TAU,ky,kz])
            Lm[n]=np.diag(k);Rot[n]=R;Dm[n]=np.diag(TAU/k);continue
        a,c=(n,n+'Middle1') if n.endswith('Hand') else (n,kids[n][0])
        if 'Hand' in n:
            rm=J[s+'HandIndex1']-J[s+'HandPinky1'];rp=P[s+'HandIndex1']-P[s+'HandPinky1']
        elif 'Arm' in n:
            h=np.cross(J[s+'ForeArm']-J[s+'Arm'],J[s+'Hand']-J[s+'ForeArm'])
            rm=np.cross(h,J[c]-J[a]);rp=np.array([0,0,1.])
        elif 'Shoulder' in n:rm=rp=np.array([0,1.,0])
        else:rm=rp=np.array([0,0,1.])
        Fm,Fp=frame(J[c]-J[a],rm),frame(P[c]-P[a],rp)
        k=np.linalg.norm(P[c]-P[a])/np.linalg.norm(J[c]-J[a])
        Lm[n]=Fp@np.diag([k,TAU,TAU])@Fm.T;Rot[n]=Fp@Fm.T;Dm[n]=Fp@np.diag([TAU/k,1,1])@Fp.T
    # true T pose joints in pattern units
    T={'Hips':np.zeros(3)}
    for n in names[1:]:
        T[n]=T[par[n]]+Rot[par[n]]@(J[n]-J[par[n]])*TAU
    sole=min(T[s+'Foot'][1]-(J[s+'Foot'][1]-floor+.2)*TAU for s in('Left','Right'))
    for n in names:T[n]=T[n]-[0,sole,0]
    T['Hips'][0]=0
    return dict(v=v,vt=vt,groups=groups,J=J,P=P,T=T,Rot=Rot,D=Dm,L=Lm,names=names,idx=idx,par=par,rig=rig,floor=floor)

def groupw(f,W,keys,sub=None):
    ids=[i for i,n in enumerate(f['names']) if any(k in n for k in keys) and (sub is None or sub(n))]
    return W[:,ids].sum(1)
def vnormals(v,faces):
    n=np.zeros_like(v)
    for face in faces:
        ids=[i for i,_ in face]
        fn=np.cross(v[ids[1]]-v[ids[0]],v[ids[-1]]-v[ids[0]])
        for i in ids:n[i]+=fn
    return n/(np.linalg.norm(n,axis=1,keepdims=True)+1e-12)

def clothe(f,W):
    """Shirt and trousers from the hm08 tights helper, lofted shoes, trimmed body."""
    v=f['v'];J=f['J'];floor=f['floor'];tights=f['groups']['helper-tights']
    arm=groupw(f,W,ARMS);leg=groupw(f,W,LEGS);hand=groupw(f,W,('Hand',))
    hipy=J['LeftUpLeg'][1];waist=hipy+1.25;hem=floor+.72
    nrm=vnormals(v,tights)
    tid=np.unique([i for face in tights for i,_ in face])
    out=v.copy();faces={1:[],2:[]}
    shirt_hem=hipy+.35
    # shirt
    for face in tights:
        ids=[i for i,_ in face]
        if max(hand[ids])>.35 or min(v[ids,1])<shirt_hem or max(leg[ids])>.6 or max(v[ids,1])>5.72:continue
        faces[1].append(ids)
    sv=np.unique(np.concatenate(faces[1]))
    loose=.09+.1*(1-smooth(v[sv,1],shirt_hem,waist+.5))*(arm[sv]<.2)
    shirt=v[sv]+nrm[sv]*loose[:,None]
    # trousers
    for face in tights:
        ids=[i for i,_ in face]
        if max(arm[ids])>.05 or max(v[ids,1])>waist or max(v[ids,1])<=hem:continue
        faces[2].append(ids)
    tv=np.unique(np.concatenate(faces[2]))
    tr=v[tv]+nrm[tv]*.1
    tr[:,1]=np.maximum(tr[:,1],hem)   # a level hem
    for s,sign in(('Left',1),('Right',-1)):
        a,b=J[s+'UpLeg'],J[s+'Foot'];ax=unit(b-a);ln=np.linalg.norm(b-a)
        m=(np.sign(v[tv,0])==sign)&(v[tv,1]<hipy-.9)
        q=tr[m]-a;t=q@ax/ln;rad=q-np.outer(q@ax,ax);r=np.linalg.norm(rad,axis=1)
        straight=np.interp(t,[.3,.52,1],[1.02,.74,.68])
        k=smooth(t,.22,.5)
        target=np.maximum(r,r*(1-k)+straight*k)
        tr[m]=a+np.outer(q@ax,ax)+rad*(target/np.maximum(r,1e-6))[:,None]
    nv=len(v);extra=[];extraW=[];part=np.zeros(nv,int);remap={}
    def add(points,weights,pid):
        base=nv+sum(len(e) for e in extra)
        extra.append(points);extraW.append(weights);return base
    b1=add(shirt,W[sv],1);m1={int(i):b1+k for k,i in enumerate(sv)}
    b2=add(tr,W[tv],2);m2={int(i):b2+k for k,i in enumerate(tv)}
    tris={0:[],1:[],2:[],3:[],4:[]}
    for ids in faces[1]:
        q=[m1[i] for i in ids];tris[1]+=[[q[0],q[j],q[j+1]] for j in range(1,len(q)-1)]
    for ids in faces[2]:
        q=[m2[i] for i in ids];tris[2]+=[[q[0],q[j],q[j+1]] for j in range(1,len(q)-1)]
    # close openings other than the waist and the two hems
    edge=defaultdict(int)
    for t in tris[2]:
        for k in range(3):edge[(t[k],t[(k+1)%3])]+=1
    nxt={a_:b_ for (a_,b_) in edge if (b_,a_) not in edge}
    loops=[]
    while nxt:
        a_=next(iter(nxt));loop=[a_]
        while True:
            b_=nxt.pop(loop[-1],None)
            if b_ is None or b_==loop[0]:break
            loop.append(b_)
        loops.append(loop)
    for loop in loops:
        pts=np.array([tr[i-b2] for i in loop])
        if np.ptp(pts[:,1])>.6 or pts[:,1].mean()>waist-.4 or pts[:,1].mean()<hem+.5 or len(loop)<3:continue
        c=add(pts.mean(0)[None],np.array([W[tv[i-b2]] for i in loop]).mean(0)[None],2)
        tris[2]+=[[loop[(k+1)%len(loop)],loop[k],c] for k in range(len(loop))]
        print('closed opening of',len(loop),'edges at y',pts[:,1].mean().round(2))
    # shoes
    names=f['names'];idx=f['idx']
    for s,sign in(('Left',1),('Right',-1)):
        fw=W[:13380,idx[s+'Foot']]+W[:13380,idx[s+'ToeBase']]
        fv=v[:13380][fw>.5];z0,z1=fv[:,2].min()-.12,fv[:,2].max()+.14
        zt=J[s+'ToeBase'][2];za=J[s+'Foot'][2]
        yb=floor-.2;ys=floor+.06;N=18;rings=[]
        for i in range(N):
            u=i/(N-1);z=z0+(z1-z0)*u
            win=fv[np.abs(fv[:,2]-np.clip(z,fv[:,2].min()+.15,fv[:,2].max()-.15))<.22]
            xa,xb=win[:,0].min()-.09,win[:,0].max()+.09
            top=min(win[:,1].max()+.1,floor+.84)
            if z<za+.5:top=floor+.84-(.12*smooth(z,za-.2,z0))
            e=np.clip((abs(u-.5)-.39)/.11,0,1);cap=np.sqrt(max(1-e*e,0))*.96+.04
            cx=(xa+xb)/2;a=(xb-xa)/2*cap;hu=(top-ys)*cap
            ring=[(cx-a*1.03,yb,4),(cx-a*1.03,ys,4)]
            for k in range(11):
                ph=np.pi*(1-k/10);ring.append((cx+a*np.cos(ph),ys+hu*abs(np.sin(ph))**.62,3))
            ring+=[(cx+a*1.03,ys,4),(cx+a*1.03,yb,4)]
            rings.append([(x,y,z,p) for x,y,p in ring])
        pts=np.array([[x,y,z] for r in rings for x,y,z,p in r]);pid=[p for r in rings for *_,p in r]
        wt=np.zeros((len(pts),len(names)));k=smooth(pts[:,2],zt-.25,zt+.2)
        wt[:,idx[s+'Foot']]=1-k;wt[:,idx[s+'ToeBase']]=k
        base=add(pts,wt,3);M=len(rings[0])
        for i in range(N-1):
            for j in range(M):
                a0=base+i*M+j;a1=base+i*M+(j+1)%M;b0=a0+M;b1_=a1+M
                p=4 if (pid[i*M+j]==4 and pid[i*M+(j+1)%M]==4) else 3
                quad=[[a0,a1,b1_],[a0,b1_,b0]] if sign>0 else [[a0,b1_,a1],[a0,b0,b1_]]
                tris[p]+=quad
        f.setdefault('shoeparts',{}).update({base+k:pid[k] for k in range(len(pts))})
    allv=np.concatenate([out]+extra);allW=np.concatenate([W]+extraW)
    part=np.zeros(len(allv),int)
    part[b1:b1+len(sv)]=1;part[b2:]=2
    for k,p in f['shoeparts'].items():part[k]=p
    # body: drop what the trousers and shoes always cover
    keep=[]
    for face in f['groups']['body']:
        ids=[i for i,_ in face]
        if min(v[ids,1])>=5.77:continue
        if max(arm[ids])<.05 and max(v[ids,1])<waist-.35 and not (min(v[ids,1])>floor+.5 and max(v[ids,1])<hem+.45):continue
        keep.append(face)
    return allv,allW,part,tris,keep

def weights_of(f):
    names=f['names'];idx=f['idx'];v=f['v']
    W=np.zeros((len(v),len(names)))
    for bone,rows in weights(0).items():
        r=np.array(rows);np.add.at(W,(r[:,0].astype(int),idx[bone_of(bone)]),r[:,1])
    W/=np.maximum(W.sum(1,keepdims=True),1e-9)
    # the neck ring is rigid with the head so it stays closed against the portrait
    t=smooth(v[:,1],5.35,5.74)[:,None]
    H=np.zeros_like(W);H[:,idx['Head']]=1
    return W*(1-t)+H*t

def meshes(f,W,v=None):
    v=f['v'] if v is None else v;names=f['names'];J=f['J'];T=f['T'];P=f['P']
    true=np.zeros_like(v);M=np.zeros((len(v),3,3));c=np.zeros_like(v)
    for i,n in enumerate(names):
        w=W[:,[i]]
        if not w.any():continue
        true+=w*((v-J[n])@(f['Rot'][n].T)*TAU+T[n])
        M+=w[:,:,None]*f['D'][n]
        c+=w*(T[n]-f['D'][n]@P[n])
    pat=np.linalg.solve(M,(true-c)[:,:,None])[:,:,0]
    return true,pat

def pack(f,W,pat,part,tris,keep,path):
    vt=f['vt']
    pts={};ind=[]
    for face in keep:
        ids=[pts.setdefault(k,len(pts)) for k in face]
        for j in range(1,len(ids)-1):ind+=[ids[0],ids[j],ids[j+1]]
    for p in (1,2,3,4):
        for t in tris[p]:
            ind+=[pts.setdefault((i,-1-p if p>2 else -1),len(pts)) for i in t]
    vi=np.array([i for i,_ in pts]);ti=np.array([j for _,j in pts])
    pos=pat[vi];uv=np.where(ti[:,None]>=0,vt[np.maximum(ti,0)]*[1,-1]+[0,1],0)
    pid=np.where(ti<-1,-1-ti,part[vi])
    tri=np.array(ind).reshape(-1,3)
    fn=np.cross(pos[tri[:,1]]-pos[tri[:,0]],pos[tri[:,2]]-pos[tri[:,0]])
    acc=np.zeros_like(pat);
    for k in range(3):np.add.at(acc,vi[tri[:,k]],fn)
    nrm=acc[vi];nrm/=np.linalg.norm(nrm,axis=1,keepdims=True)+1e-12
    w=W[vi];order=np.argsort(-w,1)[:,:4];top=np.take_along_axis(w,order,1);top/=top.sum(1,keepdims=True)
    r5=lambda a:[round(float(x),5) for x in a]
    bones=[[r[0],r[1],*r5(f['P'][r[0]]),*r5(f['T'][r[0]]),*r5(f['D'][r[0]].ravel())] for r in f['rig']]
    desc=json.dumps(bones,separators=(',',':')).encode();desc+=b' '*(-len(desc)%4)
    from PIL import Image
    im=Image.new('RGB',(8,8),(200,200,200));buf=io.BytesIO();im.save(buf,'WEBP')
    pad=lambda b:b+b'\0'*(-len(b)%4)
    assert np.abs(pos).max()<2.3 and len(pos)<65536
    data=struct.pack('<III',len(desc),len(pos),len(ind))+desc+(pos*14000).round().astype('<i2').tobytes()+(nrm*32767).round().astype('<i2').tobytes()+pad((uv*15000).round().astype('<i2').tobytes())+order.astype('u1').tobytes()+(top*255).round().astype('u1').tobytes()+pad(np.array(ind,'<u2').tobytes())+pad(pid.astype('u1').tobytes())+buf.getvalue()
    open(path,'wb').write(zlib.compress(data,9))
    print(path,len(pos),'verts',len(ind)//3,'tris',len(zlib.compress(data,9)),'bytes',np.bincount(pid))
    return vi,tri,pid

if __name__=='__main__':
    f=solve();W=weights_of(f)
    allv,allW,part,tris,keep=clothe(f,W)
    true,pat=meshes(f,allW,allv)
    rows=[]
    cl=(part==2)|(part==0)
    for y in np.arange(.80,1.061,.02):
        m=cl&(np.abs(pat[:,1]-y)<.012)&(np.abs(pat[:,0])<.3)
        rows.append([round(float(y),3),round(float(np.abs(pat[m,0]).max()),4),round(float(pat[m,2].max()),4),round(float(-pat[m,2].min()),4)])
    root=HERE.parent
    (root/'src/data/figure.json').write_text(json.dumps({'hips':rows})+'\n')
    pack(f,allW,pat,part,tris,keep,root/'src/assets/figure.bin')
