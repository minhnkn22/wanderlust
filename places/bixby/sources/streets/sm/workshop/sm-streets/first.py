import json,zlib,numpy as np
P="/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/"; G=P+"game/data/story/sm_plants/"
d=json.load(open(G+"trees.json")); t=np.frombuffer(zlib.decompress(open(G+"trees.bin","rb").read()),"f4").reshape(-1,6)
r=np.array(json.load(open(P+"tests/streets_route.json"))["at"]).reshape(-1,2); H=json.load(open(G+"hedges.json"))
for a,b,at in ((0,1150,1077),(2300,3480,2819)):
    print("from",a,"stop",at)
    for k,n in enumerate(d["kinds"]):
        q=t[t[:,4]==k][:,:2]
        out=[]
        for R in (62,34,17):
            s=[i*5 for i in range(a//5,b//5) if np.hypot(*(q-r[i]).T).min()<R]; out.append(s[0] if s else None)
        print("  %-10s mid %s shade %s near %s"%(n,*out))
    for R in (130,26,13):
        s=[]
        for i in range(a//5,b//5):
            c=sum(min(np.hypot(*(np.array(p)-r[i])) for p in h["line"])<R for h in H); s.append(c)
        s=np.array(s); print("  hedges within",R,"first",(np.flatnonzero(s)*5+a)[:1],"jumps near",[(j*5+a,int(s[j-1]),int(s[j])) for j in range(1,len(s)) if abs(j*5+a-at)<25 and s[j]>s[j-1]])
    L=[sum(np.hypot(*np.diff(np.array(h["line"]),axis=0).T)) for h in H]
    print("  long hedges about", [(round(L[i]),round(min(np.hypot(*(np.array(p)-r[at//5])) for p in h["line"]))) for i,h in enumerate(H) if min(np.hypot(*(np.array(p)-r[at//5])) for p in h["line"])<150])
