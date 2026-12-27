"""Mends laser.tif below the deck of the I-10, which the laser could not see through. laser.py closes a hole from its whole rim, and there half the rim is the freeway: Stewart Street got a hump of
1.7 m. Here every place under the deck gets its height from the two open edges to its north and south, on a line askew like the bridge itself, so that the banks go on below it as well.

    python3 under.py          # after laser.py, in this folder. Doing it twice changes nothing
"""
import json
from pathlib import Path

import numpy as np
import rasterio
from scipy import ndimage

HERE = Path(__file__).resolve().parent
OUT = 5.0        # metres past the deck's edge, where the survey sees the ground again

one = json.loads((HERE / "street.json").read_text())["decks"][0]
way = np.array(one["way"]) / np.hypot(*one["way"])
side = np.array([-way[1], way[0]])
(a0, b0), (a1, b1) = one["ends"]
e0, e1 = one["edge"]
with rasterio.open(HERE / "laser.tif") as f: y, profile = f.read(1), f.profile
# laser.py lays its cells in the town's own metres from here.
step, x0, z0 = 2.0, -660.0, -1420.0
gx, gz = np.meshgrid(x0 + step * (np.arange(y.shape[1]) + .5), z0 + step * (np.arange(y.shape[0]) + .5))
s, o = (gx - one["zero"][0]) * way[0] + (gz - one["zero"][1]) * way[1], (gx - one["zero"][0]) * side[0] + (gz - one["zero"][1]) * side[1]
first, last = (np.interp(o, [e0, e1], v) + (o - np.clip(o, e0, e1)) * (v[1] - v[0]) / (e1 - e0) for v in ((a0, a1), (b0, b1)))
share = (s - first) / (last - first)
lean = lambda v, at: v[0] + (v[1] - v[0]) * (at - e0) / (e1 - e0)


def beside(at):
    """The ground at that distance from the middle, at the same share of the way from end to end."""
    p = lean((a0, a1), at) + share * (lean((b0, b1), at) - lean((a0, a1), at))
    x, z = one["zero"][0] + way[0] * p + side[0] * at, one["zero"][1] + way[1] * p + side[1] * at
    return ndimage.map_coordinates(y, [(z - z0) / step - .5, (x - x0) / step - .5], order=1, mode="nearest")


reach = (e0 - OUT + 1, e1 + OUT - 1)
inside = (share > .0) & (share < 1.0) & (o > reach[0]) & (o < reach[1])
t = (o - (e0 - OUT)) / (e1 - e0 + 2 * OUT)
new = beside(e0 - OUT) * (1 - t) + beside(e1 + OUT) * t
print(f"{inside.sum()} cells, middle {np.median(y[inside]):.2f} m before, {np.median(new[inside]):.2f} m now")
y = np.where(inside, new, y).astype(y.dtype)
with rasterio.open(HERE / "laser.tif", "w", **profile) as f: f.write(y, 1)
