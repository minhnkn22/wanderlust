"""The edge of Marine Drive towards the bay: PYTHONPATH=ENGINE python3 shore.py WORK map OUT

Where land ends is the laser's (WORK/fine.npz of ground.py), from the fort's east corner to the wharf. Along it:
boulders as they were tipped there to guard the road, between the lowest tide and the road's level, and a few that
stand alone in the water; and at the road's edge short posts with a chain between them, as the two free photographs
of views/photos show them. Where each stone lies is made up (a seed, so the same every time); their band, their size
of half a metre to two and their dark wet colour are judged in the photographs. Posts 2.4 m apart and 0.8 m high: I.

Writes OUT/shore.glb.bin, the posts and chain as one surface `plain` whose points carry their colour, and OUT/shore.json
with a row for every stone: the game draws them as copies of a few shapes. In the town's frame: metres east, up and south of the map's middle.
"""
import json, math, sys
from pathlib import Path

import numpy as np
from scipy import ndimage

from tools.kerbside.mesh import Mesh, plain, write

WORK, MAP, OUT = Path(sys.argv[1]), Path(sys.argv[2]), Path(sys.argv[3])
got = np.load(WORK / "fine.npz")
height, sea = got["height"].astype(float), got["sea"]
LON, LAT, EAST, NORTH, X0, N0, CELL = got["frame"].tolist()
ox, oz = json.loads((MAP / "frame.json").read_text())["place_in_town"]
SEA = 0.97
rng = np.random.default_rng(1937)
COLOURS = {"rock": "#6a6860", "post": "#3a342c", "chain": "#2b2927"}


def town(x, n): return x + ox, oz - n
def high(x, n): return float(ndimage.map_coordinates(height, [[(n - N0) / CELL - 0.5], [(x - X0) / CELL - 0.5]], order=1, mode="nearest")[0])


# The line where land ends, in order from the fort to the wharf.
edge = sea & ndimage.binary_dilation(~sea)
j, i = np.nonzero(edge)
x, n = X0 + (i + 0.5) * CELL, N0 + (j + 0.5) * CELL
keep = (x > 36) & (x < 545) & (n > -262) & (n < 62) & ~((x > 500) & (n > -215))        # the bay's side; the wharf itself is left out
cells = np.unique(np.round(np.c_[x[keep], n[keep]] / 2.0).astype(int), axis=0) * 2.0
line = [cells[np.argmin(cells[:, 0] - cells[:, 1] * 0.5)]]
left = np.ones(len(cells), bool)
left[np.argmin(cells[:, 0] - cells[:, 1] * 0.5)] = False
while left.any():
    d = np.hypot(*(cells[left] - line[-1]).T)
    if d.min() > 12: break
    k = np.flatnonzero(left)[d.argmin()]
    line.append(cells[k]); left[k] = False
line = np.array(line)
for _ in range(3): line[1:-1] = (line[:-2] + 2 * line[1:-1] + line[2:]) / 4
along = np.r_[0, np.cumsum(np.hypot(*np.diff(line, axis=0).T))]
inland = ndimage.distance_transform_edt(~sea) * CELL
gj, gi = np.gradient(inland)


def landward(p):
    """Which way the land lies from a point of the edge."""
    jj, ii = int((p[1] - N0) / CELL), int((p[0] - X0) / CELL)
    jj, ii = np.clip(jj, 4, height.shape[0] - 5), np.clip(ii, 4, height.shape[1] - 5)
    g = np.array([gi[jj - 3:jj + 4, ii - 3:ii + 4].mean(), gj[jj - 3:jj + 4, ii - 3:ii + 4].mean()])
    return g / max(np.linalg.norm(g), 1e-6)


chain = Mesh()
rows = []


def stone(px, pn, size, y):
    """A row for the game, which draws every stone as a copy of one of a few shapes: where, how large each way, how turned, how dark."""
    tx, tz = town(px, pn)
    wet = y < SEA + 0.55
    rows.append([round(float(v), 2) for v in (tx, y, tz, size * rng.uniform(0.8, 1.3), size * rng.uniform(0.45, 0.8), size * rng.uniform(0.7, 1.1), rng.uniform(0, math.tau),
                                              rng.uniform(0.3, 0.42) if wet else rng.uniform(0.62, 1.0))])


count = 0
for s in np.arange(2.0, along[-1] - 2.0, 0.9):
    p = np.array([np.interp(s, along, line[:, 0]), np.interp(s, along, line[:, 1])])
    g = landward(p)
    for _ in range(rng.integers(2, 5)):
        off = rng.uniform(-2.5, 4.5)
        q = p + g * off + rng.normal(0, 0.5, 2)
        size = rng.uniform(0.6, 1.6) * (1.25 if off < 0 else 1.0)
        ground = high(*q)
        if ground > 3.4: continue                       # the road's own level: no stone lies on it
        stone(q[0], q[1], size, max(ground, -0.6) + size * 0.12)
        count += 1
# A few that stand alone in the water before the wall, as in both photographs.
alone = 0
for s in rng.uniform(20.0, along[-1] - 20.0, 26):
    p = np.array([np.interp(s, along, line[:, 0]), np.interp(s, along, line[:, 1])])
    q = p - landward(p) * rng.uniform(5.0, 22.0)
    if not sea[int((q[1] - N0) / CELL), int((q[0] - X0) / CELL)]: continue
    size = rng.uniform(1.6, 3.2)
    stone(q[0], q[1], size, max(high(*q), SEA - size * 0.42) + size * 0.1)
    alone += 1

# Posts and chain at the road's edge: from each point of the shore inland to where the ground first reaches the road's level.
posts = []
for s in np.arange(4.0, along[-1] - 4.0, 2.4):
    p = np.array([np.interp(s, along, line[:, 0]), np.interp(s, along, line[:, 1])])
    g = landward(p)
    for step in np.arange(0.5, 14.0, 0.25):
        q = p + g * step
        if high(*q) > 3.3: break
    else: continue
    q = q + g * 0.5
    posts.append([q[0], q[1], high(*q)])
posts = np.array(posts)
for _ in range(4): posts[1:-1] = (posts[:-2] + 2 * posts[1:-1] + posts[2:]) / 4
gone = 0
for k, (px, pn, y) in enumerate(posts):
    tx, tz = town(px, pn)
    chain.box("post", (tx, y + 0.4, tz), (0.24, 0.8, 0.24), yaw=rng.uniform(0, 0.3), sides="xXYzZ")
    if k == 0: continue
    ax, an, ay = posts[k - 1]
    if math.hypot(px - ax, pn - an) > 4.0:
        gone += 1
        continue
    # The chain hangs a hand's breadth in three straight pieces.
    pts = [np.array([*town(ax + (px - ax) * u, an + (pn - an) * u), 0.0]) for u in (0.0, 1 / 3, 2 / 3, 1.0)]
    ys = [ay + 0.66, (ay * 2 + y) / 3 + 0.52, (ay + y * 2) / 3 + 0.52, y + 0.66]
    path = [[q[0], h, q[1]] for q, h in zip(pts, ys)]
    chain.tube("chain", np.array(path), 0.035, k=4)

OUT.mkdir(parents=True, exist_ok=True)
size = write(OUT / "shore.glb.bin", {"chain": [(finish, p, nn, uv, f, None) for finish, (p, nn, uv, f) in plain(chain.merged(), COLOURS).items()]})
(OUT / "shore.json").write_text(json.dumps({
    "about": "Boulders along Marine Drive and the posts with their chain: sources/stretches/sf_gate/shore.py. Metres east and south of the map's middle, heights NAVD88",
    "file": "shore.glb.bin", "stones": count, "alone": alone, "posts": len(posts), "length": round(float(along[-1]), 1), "triangles": chain.triangles(), "bytes": size, "tone": COLOURS["rock"],
    "rows": "x, y, z of its middle, its size east, up and south, its turn, and how light it is: dark where the tide wets it", "stones_at": rows,
    "edge": [[round(v, 2) for v in town(*p)] for p in posts[::4, :2]]}, indent=1) + "\n")
print(count, "stones,", alone, "alone,", len(posts), "posts along", round(float(along[-1])), "m;", chain.triangles(), "triangles in the chain,", size, "bytes")
