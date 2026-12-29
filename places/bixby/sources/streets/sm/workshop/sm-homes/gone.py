from shapely.geometry import LineString
exec(open("lanecheck.py").read().split("was=network(")[0])
from tools.streets import envelope as e
old=json.load(open(R+"/places/bixby/game/data/story/sm/network.json"))["lanes"]
a,b=e.marks(old),e.marks(rows); t=e.twins(a,b); u=e.twins(b,a)
print("gone:"); [print(" ",old[k]["id"],old[k]["name"],"turn" if "junction" in old[k] else "", e.flat([old[k]])[0][[0,-1]].round(1).tolist(), LineString(e.flat([old[k]])[0]).length) for k in np.flatnonzero(t<0)]
print("new:"); [print(" ",rows[k]["id"],rows[k]["name"],"turn" if "junction" in rows[k] else "", e.flat([rows[k]])[0][[0,-1]].round(1).tolist(), LineString(e.flat([rows[k]])[0]).length) for k in np.flatnonzero(u<0)]
print(sorted(set(ch["roads"])-set(json.load(open("before4/changes.json"))["roads"])))
