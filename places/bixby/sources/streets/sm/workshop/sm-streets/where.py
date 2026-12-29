import sys; sys.path.insert(0,"/Users/nmmacmini/Wanderlust-native/work/dewey-engine")
from common import *; from tools.streets.traced import Along
o=np.array(pl.metres(-118.45631,34.00969)); A={n:Along(json.load(open(f"ref_{n}.json"))) for n in("23rd","ocean","28th","stewart","nebraska")}
f=lambda n,p:tuple(round(float(v),1) for v in A[n].where(np.array(p)))
for p in [(-75,-7.8),(-75,-11.2),(-77,8.7),(-80,6.5),(-86,2.5),(-92,-3),(-96,-7),(-75,10.6),(-75,2)]: print("23rd",p,f("23rd",np.array(p)+o))
r=json.load(open("roads.json"))
for n,a in A.items():
    print(n,round(a.length),[ [round(float(v)) for v in a.p[0]],[round(float(v)) for v in a.p[-1]]])
    out=[]
    for x in r:
        L=LineString(x["line"]); 
        if L.distance(a.line)<9:
            q=[f(n,x["line"][0]),f(n,x["line"][-1])]; out.append((min(q[0][0],q[1][0]),x["name"][:18],x["ways"],q,x["half"]))
    for v in sorted(out,key=str): print("   ",*v[1:]) 
