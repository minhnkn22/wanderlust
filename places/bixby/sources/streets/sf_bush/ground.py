"""The town's ground from the laser sheets: ground.py WORK/laser.npz THIS_FOLDER

Writes heights.npz, bare ground every 2 m for tools/streets (as tools/measuring/ground.py would), and street.json: the
laser's own heights along the middle of Bush Street every 5 m from Mason Street to Powell Street, to hold the built
street against. Below roofs the survey has no ground: there it is laid smoothly through the ground around, which in
these blocks is the pavement before and the yards behind. Smoothed over 1 m so that no kerb is caught.
"""
import json, sys
import numpy as np
from scipy import ndimage

got = np.load(sys.argv[1]); out = sys.argv[2]
g, at, step = got["ground"].astype(float), got["at"], float(got["step"])
known = np.isfinite(g)
# Laid through: a weighted mean of what is known, widening until every cell has some.
filled, weight = np.where(known, g, 0.0), known.astype(float)
for reach in (2, 6, 18, 54):
    a, b = ndimage.gaussian_filter(filled * (weight > 0), reach / step, mode="nearest"), ndimage.gaussian_filter((weight > 0).astype(float), reach / step, mode="nearest")
    more = (weight == 0) & (b > 0.02)
    filled[more], weight[more] = a[more] / b[more], 0.5
if (weight == 0).any(): raise SystemExit("ground is still open somewhere")
smooth = ndimage.gaussian_filter(filled, 1.0 / step, mode="nearest")
n = int(round(2 / step))
np.savez_compressed(out + "/heights.npz", height=smooth[::n, ::n].astype("f4"), at=at, step=step * n)
# Bush Street's middle: the map's line, sampled on the sheet where the laser saw the road itself.
import xml.etree.ElementTree as ET
root = ET.parse(out + "/map.osm").getroot()
E, N = got["metres"]; lon0, lat0 = got["origin"]
node = {n.get("id"): ((float(n.get("lon")) - lon0) * E, (lat0 - float(n.get("lat"))) * N) for n in root.iter("node")}
runs = []
for w in root.iter("way"):
    tags = {t.get("k"): t.get("v") for t in w.findall("tag")}
    if tags.get("highway") and tags.get("name") == "Bush Street": runs.append([node[d.get("ref")] for d in w.findall("nd")])
pts = np.array(sorted({p for r in runs for p in r}))
# The street runs nearly east: a line through its points, every 5 m.
k, d = np.polyfit(pts[:, 0], pts[:, 1], 1)
rows = []
for x in np.arange(-130.0, 130.1, 5.0):
    z = k * x + d
    j, i = int((z - at[1]) / step), int((x - at[0]) / step)
    patch = g[j - 3:j + 4, i - 3:i + 4]
    rows.append([round(float(x), 2), round(float(z), 2), round(float(np.nanmedian(patch)), 3) if np.isfinite(patch).sum() > 5 else None])
json.dump({"about": "Heights of the laser survey (USGS 3DEP CA_SanFrancisco_1_B23, NAVD88) along the middle of Bush Street: metres east, metres south of 37.79025 N 122.4098 W, height. Median of the ground points within 1.75 m.", "line": [float(k), float(d)], "points": rows}, open(out + "/street.json", "w"), indent=1)
print("heights", smooth[::n, ::n].shape, "from", round(float(np.nanmin(g)), 1), "to", round(float(np.nanmax(g)), 1), "m")
print([r for r in rows[::4]])
