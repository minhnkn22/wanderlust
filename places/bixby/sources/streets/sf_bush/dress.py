"""What stands in the streets of the town: dress.py ATUM THIS_FOLDER OUT

  trees   every tree of trees.json (DataSF, M: place, kind, trunk) as a row for planting/grove.gd, and a pit of soil under it
  lamps   steel masts with an arm over Bush Street, 36 m apart and in turn on both sides. I: that there are such; V: where
  cars    parked along both kerbs of Bush Street, all looking east as the street runs. V: every one. None before the hotel's door,
          none before a garage, none at a red kerb
  road    iron covers down the middle and by the kerbs, strips of newer and older asphalt where trenches were closed. V: every one;
          I: that this street is mended like that
  kerbs   red at the corners and at hydrants, white before the hotel's door, yellow before a shop. V. A driveway over the kerb
          before every garage of row.json
  things  hydrants at the corners, a meter for each stall, plates on posts, lids in the pavement. V
  rails   the cable car's two tracks down Powell Street, each two rails and a slot between. M: that they are there and where
          Powell Street lies (the map); V: 3.3 m between the tracks. The gauge is 1.067 m

Everything lies on the road and the pavement as the town was built, read from its sections, not on the survey they were made from.

Writes OUT/dress.glb.gz.bin (pits and lamps, a gzipped GLB) and OUT/dress.json (trees, cars, the lamps' lights), in the town's metres.
"""
import gzip
import json
import math
import random
import sys
from pathlib import Path

import numpy as np

import struct
import zlib

atum, folder, out = (Path(p) for p in sys.argv[1:4])
sys.path.insert(0, str(atum))
from tools.kerbside import things
from tools.kerbside.mesh import Mesh, write

LAT, LON = 37.79025, -122.4098
KX, KZ = 111320 * math.cos(math.radians(LAT)), 110950
got = np.load(folder / "heights.npz")
grid, (gx, gz), step = got["height"], got["at"], float(got["step"])
street = json.loads((folder / "street.json").read_text())
k, d = street["line"]
along = np.array([1.0, k]) / math.hypot(1.0, k)
south = np.array([-along[1], along[0]])
CROSSINGS = [-203.0, -58.0, 87.0, 162.0]        # where Taylor, Mason and Powell Street and Dashiell Hammett Street meet Bush Street, in x
KERB = {"south": 7.6, "north": -7.4}            # from the middle line, M
HOTEL = [-21.0, -8.0]                           # x of the kerb before 775: the story's car stops there
# Two of the game's cars are left out here: the old bus and the saloon carry their makers' badges on the nose.
CARS = [("model_y", 4.75), ("wrangler_jk", 4.33), ("defender_110", 4.76), ("porsche_930", 4.29)]
PAINTS = ["#d8d8d4", "#1c1d20", "#8d9196", "#3a3f46", "#f2f1ec", "#7a1f1c", "#27405e", "#b9b2a0", "#4d5a48"]


def ground(x, z):
    u, v = (x - gx) / step, (z - gz) / step
    i, j = int(np.clip(np.floor(u), 0, grid.shape[1] - 2)), int(np.clip(np.floor(v), 0, grid.shape[0] - 2))
    s, t = u - i, v - j
    return float(grid[j, i] * (1 - s) * (1 - t) + grid[j, i + 1] * s * (1 - t) + grid[j + 1, i] * (1 - s) * t + grid[j + 1, i + 1] * s * t)


def surfaces(cell=0.25):
    """The town as it was built: the height of road and pavement on a grid, from the sections' own triangles."""
    lo, n = np.array([-215.0, -40.0]), (int(430 / cell), int(200 / cell))
    high = {k: np.full((n[1], n[0]), np.nan, "f4") for k in ("road", "pavement")}
    for file in sorted(out.glob("s_*.glb.bin")):
        b = zlib.decompress(file.read_bytes())
        size = struct.unpack("<I", b[12:16])[0]
        doc, base = json.loads(b[20:20 + size]), 28 + size

        def read(i, kind, width):
            a = doc["accessors"][i]
            v = doc["bufferViews"][a["bufferView"]]
            return np.frombuffer(b, kind, a["count"] * width, base + v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, width)

        for m in doc["meshes"]:
            for prim in m["primitives"]:
                name = doc["materials"][prim["material"]]["name"]
                if name not in high: continue
                p = read(prim["attributes"]["POSITION"], "<f4", 3)
                kind = {5125: "<u4", 5123: "<u2"}[doc["accessors"][prim["indices"]]["componentType"]]
                f = read(prim["indices"], kind, 1).reshape(-1, 3)
                for tri in p[f]:
                    g = (tri[:, [0, 2]] - lo) / cell
                    i0, j0 = np.floor(g.min(0)).astype(int)
                    i1, j1 = np.ceil(g.max(0)).astype(int)
                    if i1 < 0 or j1 < 0 or i0 >= n[0] or j0 >= n[1]: continue
                    ii, jj = np.meshgrid(np.arange(max(i0, 0), min(i1, n[0] - 1) + 1), np.arange(max(j0, 0), min(j1, n[1] - 1) + 1))
                    (x0, z0), (x1, z1), (x2, z2) = g
                    den = (z1 - z2) * (x0 - x2) + (x2 - x1) * (z0 - z2)
                    if abs(den) < 1e-9: continue
                    w0 = ((z1 - z2) * (ii - x2) + (x2 - x1) * (jj - z2)) / den
                    w1 = ((z2 - z0) * (ii - x2) + (x0 - x2) * (jj - z2)) / den
                    w2 = 1 - w0 - w1
                    ok = (w0 >= -0.02) & (w1 >= -0.02) & (w2 >= -0.02)
                    high[name][jj[ok], ii[ok]] = (w0 * tri[0, 1] + w1 * tri[1, 1] + w2 * tri[2, 1])[ok]

    def at(name):
        grid_ = high[name]

        def height(x, z):
            i, j = int(round((x - lo[0]) / cell)), int(round((z - lo[1]) / cell))
            if 0 <= i < n[0] and 0 <= j < n[1]:
                # The nearest point of this surface: a thing at a kerb may lie a hand's breadth beside it.
                for r in range(0, 5):
                    part = grid_[max(j - r, 0):j + r + 1, max(i - r, 0):i + r + 1]
                    if np.isfinite(part).any(): return float(np.nanmax(part) if name == "pavement" else np.nanmin(part))
            return ground(x, z) + (0.13 if name == "pavement" else 0.0)
        return height
    return at("road"), at("pavement")


road, pavement = surfaces()


def on_street(x, off):
    """A point `off` metres south of Bush Street's middle line where that line is at x."""
    p = np.array([x, k * x + d]) + south * off
    return float(p[0]), float(p[1])


mesh, rng = Mesh(), random.Random(775)
kinds = {"Ficus": "ficus", "Platanus": "plane"}
heights = {"ficus": 7.0, "plane": 10.0, "small": 5.0}
trees = []
for t in json.loads((folder / "trees.json").read_text())["trees"]:
    x, z = (t["at"][0] - LON) * KX, -(t["at"][1] - LAT) * KZ
    if not (gx + 4 < x < gx + step * (grid.shape[1] - 3) and gz + 4 < z < gz + step * (grid.shape[0] - 3)): continue
    kind = kinds.get(t["kind"].split(" ")[0], "small")
    try: inches = float(t["trunk_in"])
    except (TypeError, ValueError): inches = 6.0
    # A trunk of 3 inches is a young tree at 0.6 of the kind's size, one of 20 a grown one at 1.25.
    scale = float(np.clip(0.55 + inches / 28.0, 0.6, 1.25))
    y = pavement(x, z)
    trees.append([kind, round(x, 2), round(y, 2), round(z, 2), round(rng.uniform(0, math.tau), 2), round(scale, 2)])
    half = 0.6
    mesh.quad("pit.soil", (x - half, y + 0.012, z + half), (x + half, y + 0.012, z + half), (x + half, y + 0.012, z - half), (x - half, y + 0.012, z - half), (0, 1, 0), step=9)

lamps = []
for i, x in enumerate(np.arange(-190.0, 195.0, 36.0)):
    if min(abs(x - c) for c in CROSSINGS) < 7: x += 9.0
    side = "south" if i % 2 == 0 else "north"
    off = KERB[side] + (0.55 if side == "south" else -0.55)
    px, pz = on_street(x, off)
    tx, tz = on_street(x, off * 0.62)
    y = pavement(px, pz)
    at = things.street_lamp(mesh, px, y, pz, 9.0, (tx, tz))
    lamps.append([round(float(v), 2) for v in at])

# Driveways: before every garage of the row, over the kerb of its side.
row = json.loads((out / "row.json").read_text()) if (out / "row.json").exists() else {}
taken = {"south": [], "north": []}          # stretches of kerb, in x along the street's line, where nobody parks
for gx_, gy_, gz_, wide in row.get("garages", []):
    side = "south" if gz_ > k * gx_ + d else "north"
    # The garage's place along the middle line, then out to the kerb.
    t = (np.array([gx_, gz_]) - np.array([0.0, d])) @ along
    x = float(t * along[0])
    half = wide / 2 + 0.25
    a, b = (np.array(on_street(x + s_ * half * along[0], KERB[side])) for s_ in ((1, -1) if side == "south" else (-1, 1)))
    things.apron(mesh, a, b, road, kerb=pavement(*on_street(x, KERB[side] * 1.12)) - road(*on_street(x, KERB[side] * 0.9)), deep=0.75)
    taken[side].append((x - half - 0.8, x + half + 0.8))

# Paint on the kerbs. Red at each corner and at hydrants, white before the hotel, yellow before the shop east of it.
paint = []
for c in CROSSINGS:
    for side in KERB:
        for a, b in ((c - 15.0, c - 9.0), (c + 9.0, c + 15.0)): paint.append((side, a, b, "red"))
paint.append(("south", HOTEL[0], HOTEL[1], "white"))
paint.append(("south", 1.0, 9.5, "yellow"))
paint.append(("north", -34.0, -26.0, "yellow"))
for side, a, b, colour in paint:
    sign_ = 1 if side == "south" else -1
    top = KERB[side] + sign_ * 0.2
    pa, pb = on_street(a, top), on_street(b, top)
    things.strip(mesh, "kerb." + colour, pa, pb, 0.2, pavement, lift=0.004, every=3.0)
    # Its face, from the gutter up.
    n = max(1, round((b - a) / 3.0))
    for i in range(n):
        x0, x1 = a + (b - a) * i / n, a + (b - a) * (i + 1) / n
        f0, f1 = on_street(x0, KERB[side] + sign_ * 0.085), on_street(x1, KERB[side] + sign_ * 0.085)
        q = [(f0[0], road(*on_street(x0, KERB[side] * 0.93)) + 0.015, f0[1]), (f1[0], road(*on_street(x1, KERB[side] * 0.93)) + 0.015, f1[1]),
             (f1[0], pavement(*on_street(x1, top)) + 0.002, f1[1]), (f0[0], pavement(*on_street(x0, top)) + 0.002, f0[1])]
        mesh.quad("kerb." + colour, *q, (-south[0] * sign_, 0.3, -south[1] * sign_), step=9)
    if colour != "yellow": taken[side].append((a, b))

# In the road: covers down the middle and near the kerbs, strips where trenches were closed.
for x in np.arange(-196.0, 196.0, 31.0):
    px, pz = on_street(x + rng.uniform(-3, 3), rng.uniform(-0.6, 0.6))
    things.cover(mesh, px, pz, road, r=0.33)
    if rng.random() < 0.6:
        px, pz = on_street(x + rng.uniform(6, 20), rng.choice([-1, 1]) * rng.uniform(3.4, 4.6))
        things.cover(mesh, px, pz, road, r=rng.choice([0.14, 0.2, 0.3]))
x = -200.0
while x < 190.0:
    long, off, wide = rng.uniform(9.0, 34.0), rng.choice([-1, 1]) * rng.uniform(1.2, 4.4), rng.choice([0.6, 0.8, 1.1])
    if min(abs(x - c) for c in CROSSINGS) > 8 and min(abs(x + long - c) for c in CROSSINGS) > 8:
        things.strip(mesh, rng.choice(["road.new", "road.new", "road.old"]), on_street(x, off), on_street(x + long, off), wide, road, lift=0.005, every=2.0)
    x += long + rng.uniform(4.0, 26.0)
for x in np.arange(-188.0, 190.0, 23.0):
    # A cut from a house to the main under the middle of the street.
    x += rng.uniform(-6, 6)
    if min(abs(x - c) for c in CROSSINGS) < 10: continue
    side = rng.choice([1, -1])
    things.strip(mesh, rng.choice(["road.new", "road.old"]), on_street(x, 0.4 * side), on_street(x, 7.1 * side), rng.choice([0.5, 0.7]), road, lift=0.006, every=1.5)

# On the pavement: hydrants at the corners, a meter for each stall, plates on posts, lids.
for c in CROSSINGS:
    side = rng.choice(["south", "north"])
    px, pz = on_street(c + rng.choice([-1, 1]) * 11.5, KERB[side] + (0.5 if side == "south" else -0.5))
    things.hydrant(mesh, px, pavement(px, pz), pz)
for side, kerb in KERB.items():
    sign_ = 1 if side == "south" else -1
    for a, b in zip(CROSSINGS, CROSSINGS[1:]):
        for x in np.arange(a + 18.0, b - 16.0, 6.1):
            if any(lo_ < x < hi_ for lo_, hi_ in taken[side]): continue
            px, pz = on_street(x, kerb + sign_ * 0.45)
            things.parking_meter(mesh, px, pavement(px, pz), pz, yaw=math.atan2(-south[0] * sign_, -south[1] * sign_))
        for x in (a + 16.5, (a + b) / 2 + 3.0, b - 16.5):
            px, pz = on_street(x, kerb + sign_ * 0.5)
            things.sign(mesh, px, pavement(px, pz), pz, yaw=math.atan2(along[0], along[1]))
        for x in np.arange(a + 14.0, b - 12.0, 17.0):
            px, pz = on_street(x + rng.uniform(-3, 3), kerb + sign_ * rng.uniform(0.7, 2.2))
            things.lid(mesh, px, pz, pavement, size=rng.choice([(0.6, 0.4), (0.45, 0.3), (0.9, 0.6)]), yaw=math.atan2(along[1], along[0]))

# Powell Street's cable car: two tracks, each two rails and the slot the grip runs in.
px0, pz0 = on_street(CROSSINGS[2], 0.0)
for track in (-1.65, 1.65):
    for off, wide, finish in ((-0.5335, 0.06, "rail"), (0.5335, 0.06, "rail"), (0.0, 0.09, "rail.slot")):
        a = np.array([px0, pz0]) + along * (track + off) - south * 46.0
        b = np.array([px0, pz0]) + along * (track + off) + south * 46.0
        things.strip(mesh, finish, a, b, wide, road, lift=0.006, every=2.0)

cars = []
for side, kerb in KERB.items():
    off = kerb - 1.05 if side == "south" else kerb + 1.05
    for a, b in zip(CROSSINGS, CROSSINGS[1:]):
        x = a + 16.0
        while x < b - 16.0:
            name, length = rng.choice(CARS)
            free = not any(lo_ - length / 2 < x < hi_ + length / 2 for lo_, hi_ in taken[side])
            if rng.random() < 0.72 and free:
                px, pz = on_street(x, off + rng.uniform(-0.08, 0.08))
                cars.append(dict(car=name, at=[round(px, 2), round(road(px, pz) + 0.005, 2), round(pz, 2)], heading=[round(float(along[0]), 4), round(float(along[1]), 4)],
                                 slope=round((road(*on_street(x + 2, off)) - road(*on_street(x - 2, off))) / 4.0, 3), paint=rng.choice(PAINTS)))
            x += length + rng.uniform(0.9, 1.8)

out.mkdir(parents=True, exist_ok=True)
# Twenty finishes would be twenty draws. All that is one plain colour becomes one surface, `plain`, whose points carry it;
# mended asphalt and the driveways' concrete are two more, each a scanned surface under the points' tone.
COLOURS = {"kerb.red": "#a3322a", "kerb.white": "#d9d7cf", "kerb.yellow": "#c9a227", "cover.iron": "#3b3936", "cover.ring": "#57544f", "cover.lid": "#6b6a66",
           "hydrant.body": "#d8d6cf", "hydrant.cap": "#2f5f9e", "meter.post": "#6f7274", "meter.head": "#4a4d50", "meter.face": "#b9bcc0", "sign.face": "#e9e6dc",
           "rail": "#8a8c8e", "rail.slot": "#1c1c1c", "lamp.steel": "#6e7375", "post.foot": "#3c3c3c", "pit.soil": "#4a3b2f"}
TONES = {"road.new": ("asphalt", "#9a9a9a"), "road.old": ("asphalt", "#ffffff"), "apron": ("concrete", "#ffffff")}
groups = {}
for finish, (p, n, uv, f) in mesh.merged().items():
    name, colour = ("plain", COLOURS[finish]) if finish in COLOURS else TONES.get(finish, (finish, "#ffffff"))
    rgb = [int(colour[i:i + 2], 16) / 255 for i in (1, 3, 5)]
    groups.setdefault(name, []).append((p, n, np.c_[uv[:, :2], np.zeros((len(p), 2)), np.tile([*rgb, 1.0], (len(p), 1))], f))
rows = []
for name, parts in groups.items():
    base = np.cumsum([0] + [len(r[0]) for r in parts])
    rows.append((name, *(np.concatenate([r[i] for r in parts]) for i in range(3)), np.concatenate([r[3] + b for r, b in zip(parts, base)]), None))
plain = out / "dress.glb"
write(plain, {"dress": rows})
(out / "dress.glb.gz.bin").write_bytes(gzip.compress(plain.read_bytes(), 9, mtime=0))
plain.unlink()
(out / "dress.json").write_text(json.dumps(dict(
    about="Trees, lamps and parked cars of the town, written by sources/streets/sf_bush/dress.py, in the town's metres. trees: [kind, x, y, z, yaw, scale]; lamps: where each one's light is; cars: `heading` is where the nose looks (x, z), `slope` how much it rises in a metre.",
    trees=trees, lamps=lamps, cars=cars), separators=(",", ":")))
print(f"{len(trees)} trees, {len(lamps)} lamps, {len(cars)} cars, {mesh.triangles()} triangles, {(out / 'dress.glb.gz.bin').stat().st_size // 1024} KB; surfaces {sorted(groups)}")
