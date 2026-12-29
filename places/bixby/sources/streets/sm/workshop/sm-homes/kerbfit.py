# kerbfit.py KEY S0 S1 sN...: for each traced station of a street, how far out the laser has the kerb's step (median over 24 m), beside what was traced
import json,sys,numpy as np,shapely
from pathlib import Path
E=Path.home()/"Wanderlust-native/work/dewey-engine"; B=Path("/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby"); S=B/"sources/streets/sm"; sys.path[:0]=[str(E),str(S)]
from tools.streets.town import Plane; from tools.streets.traced import Along
t=json.load(open(B/"game/data/story/sm/town.json")); pl=Plane(t["latitude"],t["longitude"]); one=[o for o in json.load(open(S/"traced.json"))["streets"] if o["key"]==sys.argv[1]][0]
al=Along([pl.metres(*q) if abs(q[0])>90 else q for q in one["line"]]); way=np.array(json.load(open(B/"tests/streets_route.json"))["at"]).reshape(-1,2)
X=[];Y=[]
for d in sys.argv[4:]:
    q=np.load(d+"/homes_points.npz"); m=np.isin(q["kind"],(2,11)); X.append(np.stack([q["x"][m],q["z"][m]],1)); Y.append(q["y"][m])
X=np.concatenate(X);Y=np.concatenate(Y)
g=np.arange(-12,12.01,.05)
for s in range(int(sys.argv[2]),int(sys.argv[3])+1,10):
    a,b=np.array(al.at(s-2,0)),np.array(al.at(s+2,0)); u=(b-a)/np.hypot(*(b-a)); c=(a+b)/2; e=np.array(al.at(s,1.0))-np.array(al.at(s,0.)); r=e/np.hypot(*e)
    d=X-c; p,o=d@u,d@r; res=[]
    for side in("left","right"):
        k=[q for q in one["kerbs"][side] if q[1] is not None]; tr=np.interp(s,[q[0] for q in k],[q[1] for q in k]); sg=np.sign(tr); f=[]
        for ds in range(-10,11,4):
            w=(abs(p-ds)<2)&(abs(o-tr)<2.5); oo,yy=(o[w]-tr)*sg,Y[w]
            best=None
            for v in np.arange(-.8,1.65,.05):
                i,j=(oo<v)&(oo>v-1.2),(oo>v)&(oo<v+1.0)
                if i.sum()<8 or j.sum()<8: continue
                hi=yy[i].mean(),yy[j].mean(); e2=((yy[i]-np.polyval(np.polyfit(oo[i],yy[i],1),oo[i]))**2).sum()+((yy[j]-np.polyval(np.polyfit(oo[j],yy[j],1),oo[j]))**2).sum(); n=i.sum()+j.sum()
                jump=np.polyval(np.polyfit(oo[j],yy[j],1),v)-np.polyval(np.polyfit(oo[i],yy[i],1),v)
                if .07<jump<.24 and (best is None or e2/n<best[0]): best=(e2/n,v,jump)
            if best and best[0]<.0012: f.append(best[1])
        res.append(f"{side} {tr:.2f} +{np.median(f):.2f} ({len(f)}, {np.ptp(f):.2f})" if len(f)>1 else f"{side} {tr:.2f} ?")
    print(s,"way",int(np.hypot(*(way-c).T).argmin()*5),"|",*res,sep="  ")
