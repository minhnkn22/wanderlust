# sites.py METRE...: eye and target of two looks at the way, for story_browser_check.mjs, and eye= for streets_views.gd
import sys,json,zlib,numpy as np
B="/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/"
r=json.load(open(B+"tests/streets_route.json")); w=np.array(r["at"]).reshape(-1,2)
sys.path.insert(0,B+"sources/streets/sm"); sys.argv,arg=["x","/Users/nmmacmini/Wanderlust-native/work/dewey-engine","/Users/nmmacmini/Wanderlust-native/work/sm-homes"],sys.argv[1:]
import homes as H
g=H.Ground(H.TOWN); y=lambda p:float(g(np.array([p[0]]),np.array([p[1]]))[0])
for s in map(int,arg):
    p=w[s//5]; d=w[min(s//5+4,len(w)-1)]-w[max(s//5-2,0)]; d/=np.hypot(*d); right=np.array([-d[1],d[0]])
    for n,o in (("on",d),("left",d*.25-right),("right",d*.25+right)):
        o=o/np.hypot(*o); q=p+o*50; e=p-d*0
        print("'%04d-%s': %s,   eye=%.0f,2.5,%.0f,%.0f,2.8,%.0f"%(s,n,json.dumps([round(float(v),2) for v in (e[0],y(p)+2.5,e[1],q[0],y(p)+3.0,q[1])]),e[0],e[1],q[0],q[1]))
