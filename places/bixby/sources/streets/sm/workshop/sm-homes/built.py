import json,subprocess,zlib,math,numpy as np
R="/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d"; G=R+"/places/bixby/game/data/story/"; rel="places/bixby/game/data/story/sm/network.json"
at=lambda c:json.loads(subprocess.run(["git","-C",R,"show",c+":"+rel],capture_output=True).stdout)["lanes"]
new,old,rev=json.load(open(G+"sm/network.json"))["lanes"],at("39816c4a"),at("2afcc702")
print("lanes",len(old),len(rev),len(new)); same=len(old)==len(new)
for name,b in(("2afcc702",rev),("now",new)):
    k=lambda l:(l.get('junction') is not None,*[round(v,0) for v in (l['points'][0],l['points'][2],l['points'][-3],l['points'][-1])])
    from scipy.spatial import cKDTree
    f=lambda l:[100*('junction' in l),l['points'][0],l['points'][2],l['points'][-3],l['points'][-1]]
    d,m=cKDTree([f(l) for l in b]).query([f(l) for l in old]); b=[b[q] for q in m]; print('  matched within',round(float(d.max()),2),'m')
    lost=[(a["id"],a["swept"],c["swept"]) for a,c in zip(old,b) if a["swept"]>=2.2>c["swept"]]; print(name,"lanes and turns, found by place, that lost their room since 39816c4a:",lost)
for i in(458,502): print(i,new[i]["name"],"clear",old[i]["clear"],"->",rev[i]["clear"],"->",new[i]["clear"],"| swept",old[i]["swept"],rev[i]["swept"],new[i]["swept"])
t=json.load(open(G+"sm/town.json")); raw=open(G+"sm/levels.bin","rb").read(); size,cell=t["section"],t["cell"]
def kind(x,z):
    i,j=math.floor(x/size)*size,math.floor(z/size)*size; a,n=next(s["levels"] for s in t["sections"] if s["at"]==[i,j]); return zlib.decompress(raw[a:a+n])[int((z-j)/cell)*round(size/cell)+int((x-i)/cell)]
print("behind the glass at (12.965, 838.713):",kind(12.965,838.713),"(3 is a house)")
bays=[np.mean(h["bay"],0) for n in "12" for h in json.load(open(f"told_{n}.json"))["houses"] if "bay" in h]; print("bays",len(bays),"of them solid",sum(kind(*b)==3 for b in bays))
for w in("","_2"): print("walls told by sm_homes"+w,len(json.load(open(G+f"sm_homes{w}/homes.json"))["walls"]),"before",len(json.loads(subprocess.run(["git","-C",R,"show",f"2afcc702:places/bixby/game/data/story/sm_homes{w}/homes.json"],capture_output=True).stdout)["walls"]))
print("rows in walls.bin",len(open(G+"sm/walls.bin","rb").read())//20)
