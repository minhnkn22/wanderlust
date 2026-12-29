# looks.py PLACE...: eye and aim for tools/story_browser_check.mjs, from the driver's seat 40 m ahead
import sys,json,numpy as np; from pathlib import Path
sys.path.insert(0,str(Path.home()/"Wanderlust-native/work/dewey-engine")); from tools.houses.scattered import Ground
B=Path("/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby"); g=Ground(B/"game/data/story/sm"); way=np.array(json.load(open(B/"tests/streets_route.json"))["at"]).reshape(-1,2)
for s in map(int,sys.argv[1:]):
    a,b=way[s//5],way[s//5+9]; h=g(np.array([a[0],b[0]]),np.array([a[1],b[1]])); print(s,[round(float(v),2) for v in (a[0],h[0]+1.25,a[1],b[0],h[1]+1.75,b[1])])
