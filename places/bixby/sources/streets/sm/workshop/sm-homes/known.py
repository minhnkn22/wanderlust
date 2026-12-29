# known.py: solid.npz as it must not get worse: the lanes of origin/main on which a car touched something, out of the colliders that the game itself had there (solids.gd), without the houses of the town
import sys,json,numpy as np
sys.path.insert(0,"/Users/nmmacmini/Wanderlust-native/work/dewey-engine"); sys.path.insert(0,"/Users/nmmacmini/.t3/worktrees/wanderlust/t3-6bf3f795-8f990a1364807b1d/places/bixby/sources/streets/sm")
from tools.streets import envelope as e; import solid
g=np.fromfile("rev/main.bin","<f4").reshape(-1,7).astype(float); g=g[np.fromfile("rev/d00dd777/data/story/sm/walls.bin","<f4").size//5:]; g=g[g[:,5]<=g[:,6]+2]
k=e.tight(json.load(open("rev/main.json"))["lanes"],g); print(len(g),"walls;",len(k),"lanes tight on origin/main")
e.save(solid.HERE/"solid.npz",solid.parts(e),k)
