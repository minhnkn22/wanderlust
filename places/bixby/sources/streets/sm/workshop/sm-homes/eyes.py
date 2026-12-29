# eyes.py METRE[:SIDEWAYS]...: eye= words for cafe.gd: from the driver's seat, 40 m ahead and so many metres aside
import sys,json,numpy as np; from pathlib import Path
w=np.array(json.load(open(Path("/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/tests/streets_route.json")))["at"]).reshape(-1,2)
for one in sys.argv[1:]:
    m,_,o=one.partition(":"); m=int(m)//5; o=float(o or 0); a=w[m]; d=w[min(m+2,len(w)-1)]-w[max(m-2,0)]; d/=np.hypot(*d); t=a+(d*30+np.array([-d[1],d[0]])*o); print("eye=%.2f,1.35,%.2f,%.2f,1.9,%.2f"%(*a,*t))
