"""soft.py OUT ex,ey,ez,tx,ty,tz ... : the houses by points, no graphics card"""
import sys,json,struct,math,numpy as np; from PIL import Image
G="/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/game/data/story/"
raw=open(G+"sm_homes/homes.glb.bin","rb").read(); L=struct.unpack("<I",raw[12:16])[0]; D=json.loads(raw[20:20+L]); B=raw[28+L:]
def rd(k):
    a=D["accessors"][k]; v=D["bufferViews"][a["bufferView"]]; w={"SCALAR":1,"VEC2":2,"VEC3":3,"VEC4":4}[a["type"]]; return np.frombuffer(B,{5126:"<f4",5125:"<u4",5121:"u1"}[a["componentType"]],a["count"]*w,v["byteOffset"]).reshape(-1,w)
pal=np.array(json.load(open(G+"sm_homes/homes.json"))["palette"],float).reshape(-1,3); side=int(math.sqrt(len(pal))); pal=(pal/255)**2.2
T=[]
for m in D["meshes"]:
    for p in m["primitives"]:
        f=D["materials"][p["material"]]["name"]; at=p["attributes"]; x=rd(at["POSITION"]); n=rd(at["NORMAL"]); c=rd(at["COLOR_0"]).astype(float)/255; i=rd(p["indices"]).reshape(-1,3)
        if f=="paint": q=(c[:,1]*side).astype(int)*side+(c[:,0]*side).astype(int); col=pal[q]
        elif f=="roofing": col=c[:,:3]**2
        else: col=np.tile([.03,.045,.06],(len(x),1))
        T.append((x[i],n[i[:,0]],col[i[:,0]]))
X,N,C=(np.concatenate([t[k] for t in T]) for k in range(3))
g=np.fromfile("see1/ground.bin","f4"); w=int(g[0]); h=int(g[1]); Y=g[5:].reshape(h,w); rng=np.random.default_rng(1); sun=np.array([.55,.62,-.45]) ; sun/=np.linalg.norm(sun)
W,H=1280,720; out=[]
for k,v in enumerate(sys.argv[2:]):
    v=np.array(list(map(float,v.split(",")))); e,t=v[:3],v[3:]; fw=(t-e)/np.linalg.norm(t-e); r=np.cross(fw,[0,1,0]); r/=np.linalg.norm(r); u=np.cross(r,fw); F=H/2/math.tan(math.radians(29))
    mid=X.mean(1)-e; d=np.linalg.norm(mid,axis=1); area=np.linalg.norm(np.cross(X[:,1]-X[:,0],X[:,2]-X[:,0]),axis=1)/2; vis=(mid@fw>-8)&(d<220)&(np.einsum("ij,ij->i",N,-mid)>0)
    X_,N_,C_,ar,d_=X[vis],N[vis],C[vis],area[vis],np.maximum(d[vis],2.5); cnt=np.clip(ar*(F/d_)**2*1.6,1,60000); cnt=(cnt+rng.random(len(cnt))).astype(int); idx=np.repeat(np.arange(len(cnt)),cnt); 
    if len(idx)>16e6: idx=rng.choice(idx,16000000)
    a,b=rng.random((2,len(idx))); s=a+b>1; a[s],b[s]=1-a[s],1-b[s]; P=X_[idx,0]+a[:,None]*(X_[idx,1]-X_[idx,0])+b[:,None]*(X_[idx,2]-X_[idx,0]); L_=np.clip(N_@sun,0,1)*2.2+.55+.25*N_[:,1]; col=(C_*L_[:,None])[idx]
    gx,gz=np.meshgrid(np.arange(g[2],g[2]+2*(w-1),.12),np.arange(g[3],g[3]+2*(h-1),.12)); near=np.hypot(gx-e[0],gz-e[2])<90; gx,gz=gx[near],gz[near]; i=((gx-g[2])/2); j=((gz-g[3])/2); a_,b_=i%1,j%1; i,j=i.astype(int),j.astype(int); gy=(Y[j,i]*(1-a_)+Y[j,i+1]*a_)*(1-b_)+(Y[j+1,i]*(1-a_)+Y[j+1,i+1]*a_)*b_
    P=np.r_[P,np.c_[gx,gy,gz]]; col=np.r_[col,np.tile([.3,.29,.2],(len(gx),1))]; q=P-e; z=q@fw; m=z>.4; q,z,col=q[m],z[m],col[m]; px=(W/2+q@r/z*F).astype(int); py=(H/2-q@u/z*F).astype(int); m=(px>=0)&(px<W)&(py>=0)&(py<H); key=py[m]*W+px[m]; o=np.argsort(-z[m],kind="stable"); im=np.full((H*W,3),np.nan); im[key[o]]=col[m][o]
    im=im.reshape(H,W,3); bad=np.isnan(im[...,0]); 
    for _ in range(3):
        for s in ((0,1),(1,0),(0,-1),(-1,0)): qq=np.roll(im,s,(0,1)); mm=np.isnan(im[...,0])&~np.isnan(qq[...,0]); im[mm]=qq[mm]
    im=np.where(np.isnan(im),[.45,.6,.8],im); im=im/(1+im*.35); out.append(Image.fromarray((np.clip(im,0,1)**(1/2.2)*255).astype("u1")))
o=Image.new("RGB",(W*2,H*((len(out)+1)//2)))
for k,m in enumerate(out): o.paste(m,((k%2)*W,(k//2)*H))
o.save(sys.argv[1],quality=88)
