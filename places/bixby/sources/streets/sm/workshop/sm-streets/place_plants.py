# place_plants.py: trees.json/.bin, low.json/.bin and hedges.json for the game, without what stands in the square round the guest room, which has plants of its own
import json,zlib,numpy as np,sys
R="/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/"; O=R+"game/data/story/sm_plants/"
C,H=(436.6,1229.86),75.0
inn=lambda x,z,m=0:(abs(x-C[0])<H+m)&(abs(z-C[1])<H+m)
d=json.load(open("trees.json")); t=np.frombuffer(zlib.decompress(open("trees.bin","rb").read()),"f4").reshape(-1,6); t=t[~inn(t[:,0],t[:,1])]
known=len(json.load(open("trees_known.json"))["trees"])
d.update(trees=len(t),bytes=t.nbytes); json.dump(d,open(O+"trees.json","w")); open(O+"trees.bin","wb").write(zlib.compress(t.tobytes(),9))
d=json.load(open("low.json")); raw=bytearray(zlib.decompress(open("low.bin","rb").read())); c,r,s=d["columns"],d["rows"],d["step"]
high=np.frombuffer(raw,"u1",c*r).reshape(r,c).copy(); x=d["at"][0]+np.arange(c)*s; z=d["at"][1]+np.arange(r)*s; gx,gz=np.meshgrid(x,z); high[inn(gx,gz,1)]=0
raw[:c*r]=high.tobytes(); 
two=np.frombuffer(raw,"u1",(r//2)*(c//2)*4,c*r).reshape(r//2,c//2,4).copy(); full=high[:r//2*2,:c//2*2].reshape(r//2,2,c//2,2).max((1,3)); two[full==0]=0; raw[c*r:c*r+two.size]=two.tobytes()
json.dump(d,open(O+"low.json","w")); open(O+"low.bin","wb").write(zlib.compress(bytes(raw),9))
h=[g for g in json.load(open("hedges.json"))["hedges"] if not inn(*np.mean(g["line"],0))]
# What is not two and a half times as long as broad is no hedge but one shrub or a small tree, as broad as both together
ln=lambda g:float(np.hypot(*np.diff(np.array(g["line"]),axis=0).T).sum()); bush=[g for g in h if ln(g)<2.5*np.median(g["wide"])]; h=[g for g in h if ln(g)>=2.5*np.median(g["wide"])]
b=json.load(open(O+"trees.json")); K=b["kinds"]
if "garden" not in K: K.append("garden")
def alone(g):
    q=np.mean(g["line"],0); tall=float(np.median(g["high"])); r=np.rint(np.clip(g["tone"],0,1)*np.array(255)).astype(int); w=max(np.sqrt((ln(g)+.6)*np.median(g["wide"])),.55*tall)
    return [q[0],q[1],tall*1.05,w,K.index("garden") if tall<2.5 else K.index(["pepper","box","yew"][int(abs(q[0]*7+q[1]*3))%3]),r[0]*65536+r[1]*256+r[2]]
t=np.concatenate([t,np.array([alone(g) for g in bush],"f4")]); b.update(trees=len(t),bytes=t.nbytes); json.dump(b,open(O+"trees.json","w")); open(O+"trees.bin","wb").write(zlib.compress(t.astype("f4").tobytes(),9)); print(len(bush),"shrubs that stand alone")
def thin(g):  # every metre is enough
    k=sorted(set(range(0,len(g["line"]),2))|{len(g["line"])-1}); return {"line":[[round(v,1) for v in g["line"][i]] for i in k],"wide":[round(g["wide"][i],1) for i in k],"high":[round(g["high"][i],1) for i in k],"tone":[round(v,2) for v in g["tone"]]}
json.dump([thin(g) for g in h],open(O+"hedges.json","w"),separators=(",",":")); print(len(t),"trees",int((high>0).sum()),"bushes",len(h),"hedges")
