"""Bare-earth control samples for the Monterey shelf, east/south metres."""
import numpy as np
from shapely.geometry import LineString
from shapely import points, distance
from baySurvey import elevation_source, OUT, json

def write():
    road = json.loads((OUT / "bayRoad.json").read_text())
    xy = np.array(json.loads((OUT / "bayCap.json").read_text())["points"])
    inside = (xy[:, 0] < 685) & (xy[:, 1] < -4850)
    coast = LineString(road["coast"])
    candidates = xy[inside]
    samples = candidates[distance(points(candidates), coast) <= 31]
    measure = elevation_source()
    result = []
    for x, z in samples:
        h = measure((x, z))
        if np.isfinite(h) and 0 <= h <= 25:
            result.append([round(float(x),3),round(float(z),3),round(float(h),2)])
    (OUT / "bayRim.json").write_text(json.dumps(result, separators=(",", ":"))+"\n")
    print(len(result), "valid elevations")
if __name__ == "__main__":
    write()
