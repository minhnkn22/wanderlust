"""The edge of Marine Drive towards the bay: PYTHONPATH=ENGINE python3 shore.py WORK map OUT

Where land ends is the laser's (WORK/fine.npz of ground.py), from the fort's east corner to the wharf. Along it:
boulders as they were tipped there to guard the road, between the lowest tide and the road's level, and a few that
stand alone in the water; and at the road's edge a wall of masonry with its coping, asphalt up to it, and stout posts
with a heavy chain between them, as the two free photographs of views/photos show them. Where each stone lies is made up (a seed, so the same every time); their band, their size
of half a metre to two and their dark wet colour are judged in the photographs. Posts 3 m apart, 0.3 m thick and 0.78 m high, the chain hanging 0.25 m: I, from the first photograph, where four posts' heights lie between two.

Writes OUT/shore.glb.bin, the posts and chain as one surface `plain` whose points carry their colour, and OUT/shore.json
with a row for every stone: the game lays the engine's scanned boulders there (addons/anka_world/stones), dark where the tide wets them. In the town's frame: metres east, up and south of the map's middle.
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
COLOURS = {"rock": "#6a6860", "post": "#3a342c", "chain": "#2b2927", "masonry": "#77736a", "masonry_b": "#69665e", "coping": "#8f8b82", "asphalt": "#3d3d3f"}


def town(x, n): return x + ox, oz - n
def high(x, n): return float(ndimage.map_coordinates(height, [[(n - N0) / CELL - 0.5], [(x - X0) / CELL - 0.5]], order=1, mode="nearest")[0])


with np.load(MAP / "heights.npz") as coarse: laid_, (cx, cz), cstep = coarse["height"].astype(float), coarse["at"], float(coarse["step"])
def lies(x, n):
    """The ground as the game draws it, every 2 m, and the highest of it 2 m around: what is laid on the road's level has to clear it,
    and the game cuts its squares into triangles as it likes."""
    tx, tz = town(x, n)
    j, i = (tz - cz) / cstep, (tx - cx) / cstep
    return float(ndimage.map_coordinates(laid_, [[j, j - 1, j + 1, j, j], [i, i, i, i - 1, i + 1]], order=1, mode="nearest").max())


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
# How far inland a point lies, less than nothing in the water, evened over some metres: its slope says which way the land is.
inland = ndimage.gaussian_filter((ndimage.distance_transform_edt(~sea) - ndimage.distance_transform_edt(sea)) * CELL, 4.0 / CELL)
gj, gi = np.gradient(inland)


def landward(p):
    """Which way the land lies from a point of the edge."""
    jj, ii = int((p[1] - N0) / CELL), int((p[0] - X0) / CELL)
    jj, ii = np.clip(jj, 4, height.shape[0] - 5), np.clip(ii, 4, height.shape[1] - 5)
    g = np.array([gi[jj - 3:jj + 4, ii - 3:ii + 4].mean(), gj[jj - 3:jj + 4, ii - 3:ii + 4].mean()])
    return g / max(np.linalg.norm(g), 1e-6)


chain = Mesh()
chain.step = 6.0
rows = []


def stone(px, pn, size):
    """A row as the engine's stones take them: where, how long, broad and high it stands out of the ground, and how it is turned."""
    tx, tz = town(px, pn)
    rows.append([round(float(v), 2) for v in (tx, tz, size * rng.uniform(0.95, 1.35), size * rng.uniform(0.6, 0.9), size * rng.uniform(0.42, 0.7), rng.uniform(0, math.tau))])


# The road's edge: from each metre of the shore inland to where the slope of tipped stone ends and the ground lies level, which the
# laser has 4.7 to 5.5 m high. Where that is within 26 m there is a wall, and what lies between it and the water is the heap.
found = []
for s in np.arange(4.0, along[-1] - 4.0, 1.0):
    p = np.array([np.interp(s, along, line[:, 0]), np.interp(s, along, line[:, 1])])
    g = landward(p)
    for step in np.arange(0.5, 26.0, 0.25):
        q = p + g * step
        if high(*q) > 3.8 and high(*(q + g * 2.0)) - high(*q) < 0.3: break
    else: continue
    found.append([q[0], q[1], max(high(*q), high(*(q + g * 1.0))), g[0], g[1], p[0], p[1]])
found = np.array(found)
runs, start = [], 0
for k in range(1, len(found) + 1):
    if k == len(found) or math.hypot(*(found[k, :2] - found[k - 1, :2])) > 3.0:
        if k - start > 6: runs.append(found[start:k].copy())
        start = k
for run in runs:
    for _ in range(6): run[1:-1, :5] = (run[:-2, :5] + 2 * run[1:-1, :5] + run[2:, :5]) / 4
    run[:, 3:5] /= np.linalg.norm(run[:, 3:5], axis=1, keepdims=True)

# The heap as the laser saw it: tools/measuring/stones.py, stretch by stretch of 40 m, between the water's edge and the wall.
# Kept in map/riprap.json, so that the points themselves need not be.
RIPRAP = MAP / "riprap.json"
if not RIPRAP.exists():
    from tools.measuring import stones as measuring
    frame = json.loads((MAP / "frame.json").read_text())
    (lon0, lat0), (east, north) = frame["town"], frame["metres"]
    zones = []
    for run in runs:
        for k in range(0, len(run) - 1, 40):
            part = run[k:k + 41]
            if len(part) < 4: continue
            wall = [town(r[0] - r[3] * 0.4, r[1] - r[4] * 0.4) for r in part]
            water = [town(r[5] - r[3] * 1.5, r[6] - r[4] * 1.5) for r in part]
            zones.append(np.array(wall + water[::-1]))
    low, top = np.min([z.min(0) for z in zones], 0) - 10, np.max([z.max(0) for z in zones], 0) + 10
    at, up = [], []
    for name in sorted((WORK / "pts").glob("*.npz")):
        with np.load(name) as points:
            x, z = (points["lon"] - lon0) * east, (lat0 - points["lat"]) * north
            keep = (x > low[0]) & (x < top[0]) & (z > low[1]) & (z < top[1]) & ~np.isin(points["kind"], measuring.NOT_GROUND)
            at.append(np.c_[x[keep], z[keep]]); up.append(points["z"][keep])
    at, up = np.concatenate(at), np.concatenate(up)
    seen = []
    for outline in zones:
        seen += measuring.measure(at, up, outline, least=0.5, rise=0.2, soft=0.15, heap=True) or []
    RIPRAP.write_text(json.dumps({"about": "The tipped stones between the water and the wall of Marine Drive, each as the laser saw it (USGS 3DEP, public domain): atum/tools/measuring/stones.py, asked by shore.py. Metres east and south of the map's middle",
                                  "points": len(at), "row": ["x", "z", "length", "breadth", "height", "turn", "foot"], "stones": seen}, separators=(",", ":")).replace("],[", "],\n[") + "\n")
    print(len(seen), "stones measured in", len(zones), "stretches out of", len(at), "points")
measured = json.loads(RIPRAP.read_text())["stones"]
rows += [row[:6] for row in measured]

# The laser shows stones from 0.7 m. Between those the slope is of smaller ones, which are made up: one to each square of 1.1 m
# that no measured stone covers, from the water to the foot of the wall.
big = np.array([[r[0], r[1], r[2]] for r in measured])
small = 0
for run in runs:
    for r in run:
        reach = math.hypot(r[0] - r[5], r[1] - r[6])
        for off in np.arange(0.6, reach + 0.5, 1.1):
            q = np.array([r[0] - r[3] * off, r[1] - r[4] * off]) + rng.uniform(-0.5, 0.5, 2)
            tx, tz = town(*q)
            if len(big) and (np.hypot(big[:, 0] - tx, big[:, 1] - tz) < big[:, 2] * 0.55).any(): continue
            stone(q[0], q[1], rng.uniform(0.6, 1.15))
            small += 1

# Below the water the laser saw nothing: there the heap goes on as made up, three metres out, and a few stand alone before it.
count = 0
for s in np.arange(2.0, along[-1] - 2.0, 0.75):
    p = np.array([np.interp(s, along, line[:, 0]), np.interp(s, along, line[:, 1])])
    g = landward(p)
    for _ in range(rng.integers(2, 4)):
        q = p + g * rng.uniform(-3.0, 0.6) + rng.normal(0, 0.4, 2)
        stone(q[0], q[1], rng.uniform(0.8, 1.7) * 1.2)
        count += 1
alone = 0
for s in rng.uniform(20.0, along[-1] - 20.0, 26):
    p = np.array([np.interp(s, along, line[:, 0]), np.interp(s, along, line[:, 1])])
    q = p - landward(p) * rng.uniform(5.0, 22.0)
    if not sea[int((q[1] - N0) / CELL), int((q[0] - X0) / CELL)]: continue
    stone(q[0], q[1], rng.uniform(1.6, 3.2))
    alone += 1

# The wall: a face of masonry down into the stones, a coping, asphalt up to it, and on it the posts with their chain.
posts, walled = [], 0.0
FACE, COPING, PAVED = 1.4, 0.45, 3.6
POST, FOOT, HEAD, HANGS = 0.85, 0.18, 0.13, 0.32
for run in runs:
    def at3(row, inn, lift, clear=False):
        x, n = row[0] + row[3] * inn, row[1] + row[4] * inn
        y = max(row[2], lies(x, n)) + lift if clear else row[2] + lift
        tx, tz = town(x, n)
        return np.array([tx, y, tz])
    for a, b in zip(run[:-1], run[1:]):
        out = -np.array([(a[3] + b[3]) / 2, 0.0, -(a[4] + b[4]) / 2])          # towards the water, z to the south
        for course in range(4):
            low, top = -FACE + course * FACE / 4, -FACE + (course + 1) * FACE / 4 + (0.06 if course == 3 else 0)
            chain.quad("masonry" if course % 2 else "masonry_b", at3(a, 0, low), at3(b, 0, low), at3(b, 0, top), at3(a, 0, top), out)
        chain.quad("coping", at3(a, 0, 0.06), at3(b, 0, 0.06), at3(b, COPING, 0.06, True), at3(a, COPING, 0.06, True), (0, 1, 0))
        for near, far in ((COPING, 1.5), (1.5, 2.6), (2.6, PAVED), (PAVED, PAVED + 0.5)):
            drop = -0.25 if far > PAVED else 0.06
            chain.quad("asphalt", at3(a, near, 0.06, True), at3(b, near, 0.06, True), at3(b, far, drop, True), at3(a, far, drop, True), (0, 1, 0))
        walled += math.hypot(*(b[:2] - a[:2]))
    way = np.r_[0, np.cumsum(np.hypot(*np.diff(run[:, :2], axis=0).T))]
    last = None
    for d in np.arange(0.8, way[-1] - 0.5, 3.0):
        row = np.array([np.interp(d, way, run[:, c]) for c in range(5)])
        foot = at3(row, 0.3, 0.06, True)
        inn, beside = np.array([row[3], 0.0, -row[4]]), np.array([row[4], 0.0, row[3]])
        # A stout post, broader at its foot than at its head.
        ring = lambda half, lift: [foot + inn * a * half + beside * b * half + [0, lift, 0] for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        base, head = ring(FOOT, 0.0), ring(HEAD, POST)
        for k in range(4):
            a, b = k, (k + 1) % 4
            face = np.cross(base[b] - base[a], head[a] - base[a])
            centre = (base[a] + base[b]) / 2 - foot
            if np.dot(face, centre) < 0: face = -face
            chain.quad("post", base[a], base[b], head[b], head[a], face / np.linalg.norm(face))
        chain.quad("post", head[0], head[1], head[2], head[3], (0, 1, 0))
        posts.append(foot)
        if last is not None:
            # The chain, a heavy one, hanging a third of a metre between two posts.
            u = np.linspace(0, 1, 7)[:, None]
            path = last + (foot - last) * u + [0, POST - 0.12, 0]
            path[:, 1] -= HANGS * 4 * u[:, 0] * (1 - u[:, 0])
            chain.tube("chain", path, 0.055, k=4)
        last = foot
posts = np.array(posts)
print("for views, the wall in the place's frame:", [[round(float(r[0]), 1), round(float(r[1]), 1), round(float(r[2]), 1)] for run in runs for r in run[::40]])

OUT.mkdir(parents=True, exist_ok=True)
size = write(OUT / "shore.glb.bin", {"chain": [(finish, p, nn, uv, f, None) for finish, (p, nn, uv, f) in plain(chain.merged(), COLOURS).items()]})
(OUT / "shore.json").write_text(json.dumps({
    "about": "Boulders along Marine Drive and the posts with their chain: sources/stretches/sf_gate/shore.py. Metres east and south of the map's middle, heights NAVD88",
    "file": "shore.glb.bin", "stones": len(rows), "measured": len(measured), "made_up": count + small, "alone": alone, "posts": len(posts), "length": round(float(along[-1]), 1), "triangles": chain.triangles(), "bytes": size, "tones": ["#4e4d49", "#63615a", "#575852"], "tide": SEA + 0.75,
    "rows": "x, z, length, breadth, the height that stands out of the ground, turn: as addons/anka_world/stones takes them", "stones_at": rows,
    "wall": round(walled, 1), "edge": [[round(float(v), 2) for v in p[[0, 2]]] for p in posts[::4]]}, separators=(",", ":")).replace("],[", "],\n[").replace(',"', ',\n"') + "\n")
print(len(rows), "stones,", len(measured), "of them measured,", alone, "alone,", len(posts), "posts,", round(walled), "m of wall along", round(float(along[-1])), "m;", chain.triangles(), "triangles in the chain,", size, "bytes")
