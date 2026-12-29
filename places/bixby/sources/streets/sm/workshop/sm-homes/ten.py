import numpy as np
from env import room,key
from scipy.spatial import cKDTree
R={n:room(n) for n in ("main","bff","now","new")}
K={n:cKDTree([key(r) for r in R[n][1]]) for n in R}
def at(n,k): e,j=K[n].query(key(k)); return R[n][2][j] if e<4 else np.nan
w,rows,far,who=R["now"]
t=[(far[i],i) for i in range(len(rows)) if far[i]<.975 and far[i]<at("main",rows[i])-.02]
print("ec3407bc: lanes that touch and had more on origin/main:",len(t))
for f,i in sorted(t)[:16]: print(i,rows[i]["name"] or("turn" if "from" in rows[i] else "-"),"swept",rows[i]["swept"],"at",np.round((w[who[i]][:2]+w[who[i]][2:4])/2,1).tolist(),"main %.2f bff %.2f ec34 %.2f now %.2f"%tuple(at(n,rows[i]) for n in R))
for q in (1849,459,2988,2989,433,435,441,2915): print("asked",q,"main %.2f bff %.2f ec34 %.2f now %.2f"%tuple(at(n,rows[q]) for n in R))
n=R["new"]; m=np.array([at("main",r) for r in n[1]]); f=n[2]
s=np.array([r["swept"] for r in n[1]])
print("new: worst ten with room between houses:"); o=[i for i in np.argsort(f,kind="stable") if s[i]>=2.2][:10]
for i in o: print(i,n[1][i]["name"] or("turn" if "from" in n[1][i] else "-"),round(f[i],2),"main",round(m[i],2))
print("worse than main at all under 0.975:",[(int(i),round(f[i],3),round(m[i],3)) for i in np.flatnonzero((f<.975)&(f<m-.02))],"touching now",int((f<.975).sum()),"main",int((R["main"][2]<.975).sum()),"better by >.1 & were touching:",int(((m<.975)&(f>m+.1)).sum()))
