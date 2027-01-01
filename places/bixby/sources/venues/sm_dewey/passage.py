"""The shared passage from the front door to the pavement, the kerb bay, and the way to put both into the street that is shipped:

    passage.py ATUM IN OUT      IN and OUT are folders with block.glb.bin, block.json, ground.bin and shade.png

block.py draws the whole bend from a laser survey. The survey has been fetched anew since and its trees fall a little differently, so
making the bend again would change every place along the street for the sake of one house. This takes the shipped bend, lifts my
own house and what stood round it out, sets the house with its new doors and windows, the passage and the bay in, and bakes the
light of those and of the ground round them. The house gets an addition there that the survey does not have (plan.py says which). Run it on the bend as block.py left it (git show 84ced623:...), not on its own output.
block.py calls ``draw`` too, so that a full making comes to the same.
"""
import json
import struct
import sys
import time
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage as nd
from scipy.spatial import cKDTree

sys.path.insert(0, sys.argv[1])
import plan as P  # noqa: E402
from tools.houses import plain  # noqa: E402
from tools.kerbside import paint  # noqa: E402
from tools.kerbside.mesh import Mesh, unit, write  # noqa: E402

TURN = P.HOUSE["yaw"]


def at(x, y, z):
    q = P.to_plan(np.array([x, z], float))
    return np.array([q[0], y, q[1]])


def box(m, finish, x0, x1, y0, y1, z0, z1, step=0.6, sides="xXyYzZ"):
    """A box given in the room's frame."""
    m.box(finish, at((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0), TURN, sides, step)


def draw(m, h):
    """Fence, gate, lattice over the door, paving, pots and the bay's marks. ``h`` gives the ground at points of the plan.
    Returns the pots' plants as block.planting has them, and what one runs into."""
    q = P.PASSAGE
    soil = lambda x, z: float(h(P.to_plan(np.array([x, z], float)))[0])  # noqa: E731
    solid, plants = [], []

    def block(x0, x1, z0, z1, low, high):
        ring = [P.to_plan(np.array(c)).tolist() for c in ((x0, z0), (x1, z0), (x1, z1), (x0, z1))]
        solid.append(dict(ring=ring, low=round(low, 2), high=round(high, 2), mine=False))

    # Cedar boards lie between posts and go down in steps with the ground. A gate of the same leads to the next unit.
    f, (g0, g1) = q["fence"], q["gate"]
    posts = [q["back"], 4.05, g1, g0, 0.05, -1.45, -2.95, -4.45]
    for z1, z0 in zip(posts, posts[1:]):
        gate = (z0, z1) == (g0, g1)
        low = max(soil(f, z0), soil(f, z1)) + 0.05
        top = low + (1.62 if z0 > -4.4 else 1.30)
        rows = int((top - low) / 0.118)
        for i in range(rows):
            y = low + i * 0.118
            box(m, "cedar", f - 0.012, f + 0.012, y, y + 0.103, z0 + 0.045, z1 - 0.045, 0.5)
        if gate:
            for y in (low + 0.25, top - 0.28):
                box(m, "iron", f + 0.012, f + 0.020, y, y + 0.05, z0 + 0.05, z0 + 0.42, 9)
            box(m, "iron", f + 0.012, f + 0.05, low + 0.92, low + 1.05, z1 - 0.12, z1 - 0.085, 9)
        block(f - 0.06, f + 0.06, z0, z1, low - 0.5, top)
    for z in posts:
        s = soil(f, z)
        tall = 2.16 if q["roof"][0] - 0.4 < z < q["roof"][1] + 0.7 else max(s, soil(f, min(z + 1.4, 5.5))) + (1.78 if z > -4.4 else 1.45)
        box(m, "cedar", f - 0.045, f + 0.045, s - 0.2, tall, z - 0.045, z + 0.045, 0.6)
    # Open joists from the fence to the eaves over the last metres before the door: light falls through in bars.
    a, b = q["roof"]
    e = q["wall"] - 0.005
    # Behind the door the fence turns to the house.
    low = soil((f + e) / 2, q["back"]) + 0.05
    for i in range(int(1.95 / 0.118)):
        y = low + i * 0.118
        box(m, "cedar", f + 0.045, e, y, y + 0.103, q["back"] - 0.012, q["back"] + 0.012, 0.5)
    block(f, e, q["back"] - 0.06, q["back"] + 0.06, low - 0.5, low + 1.95)
    box(m, "cedar", f - 0.035, f + 0.035, 2.16, 2.28, a - 0.25, b + 0.10, 0.5)
    box(m, "cedar", e - 0.03, e, 2.10, 2.20, a - 0.25, b + 0.10, 0.5)
    for z in np.arange(a - 0.10, b + 0.05, 0.27):
        box(m, "cedar", f - 0.22, e, 2.20, 2.285, z - 0.02, z + 0.02, 0.35)
    # Two steps before the door, and slabs along the slope with soil and gravel between.
    x0, x1, z0, z1, y = q["landing"]
    box(m, "concrete.step", x0 + 0.06, x1, y - 0.45, y, z0, z1, 0.4, "xXYz")
    box(m, "concrete.step", x0 + 0.06, x1, q["step"] - 0.35, q["step"], z0 - 0.34, z0, 0.4, "xXYz")
    z = z0 - 0.40
    while z - 0.86 > q["ends"]:
        ring = P.to_plan(np.array([(f + 0.24, z - 0.86), (q["wall"] - 0.16, z - 0.86), (q["wall"] - 0.16, z), (f + 0.24, z)]))
        c = np.array([h(r)[0] for r in ring]) + 0.018
        corner = [np.array([r[0], v, r[1]]) for r, v in zip(ring, c)]
        m.quad("concrete.step", *corner, (0, 1, 0), step=0.3)
        for i in range(4):
            a_, b_ = corner[i], corner[(i + 1) % 4]
            out = np.cross(b_ - a_, [0, 1, 0])
            out = out if out @ (a_ - np.mean(corner, 0)) > 0 else -out
            m.quad("concrete.step", a_ - [0, 0.05, 0], b_ - [0, 0.05, 0], b_, a_, out, step=9)
        z -= 0.94
    # Pots: by the door, along the addition and where one comes in from the street.
    for x, z, r, tall, finish, kind, size in (
        (-9.28, 5.30, 0.17, 0.36, "pot.grey", "garden", 0.30), (-8.90, 5.36, 0.13, 0.28, "pot.clay", "scrub", 0.26), (-7.89, 3.25, 0.15, 0.30, "pot.clay", "garden", 0.20), (-7.91, 2.20, 0.11, 0.22, "pot.grey", "scrub", 0.20),
        (-9.34, -4.05, 0.19, 0.40, "pot.clay", "garden", 0.27), (-5.40, -0.55, 0.21, 0.44, "pot.grey", "garden", 0.34), (-7.30, -0.52, 0.18, 0.36, "pot.clay", "scrub", 0.34),
    ):  # fmt: skip
        foot = y if z > z0 else soil(x, z)
        c = P.to_plan(np.array([x, z]))
        m.lathe(finish, c[0], c[1], [(r * 0.70, foot), (r * 0.92, foot + tall * 0.55), (r, foot + tall), (r * 0.88, foot + tall), (r * 0.84, foot + tall - 0.05)], 20)
        m.area("soil", [(c[0] + r * 0.86 * np.cos(v), c[1] + r * 0.86 * np.sin(v)) for v in np.linspace(0, 2 * np.pi, 15)[:-1]], lambda p, v=foot + tall - 0.045: np.full(len(p), v))
        plants.append((kind, float(c[0]), float(c[1]), x * 7 % 6.28, size, 0.5, foot + tall - 0.06))
        block(x - r, x + r, z - r, z + r, foot, foot + tall + 0.25)
    # Two letter boxes without a name on the fence at the street's end.
    for z in (-3.66, -3.32):
        s = soil(f, z) + 1.02
        box(m, "iron", f + 0.012, f + 0.13, s, s + 0.30, z - 0.14, z + 0.14, 9)
        box(m, "metal.steel", f + 0.13, f + 0.134, s + 0.21, s + 0.235, z - 0.10, z + 0.10, 9)
    # The kerb of the roof light.
    x0, x1, z0, z1 = -3.20, -2.20, 3.35, 4.95
    for a_, b_, c_, d_ in ((x0, x1, z0, z0 + 0.06), (x0, x1, z1 - 0.06, z1), (x0, x0 + 0.06, z0 + 0.06, z1 - 0.06), (x1 - 0.06, x1, z0 + 0.06, z1 - 0.06)):
        box(m, "metal.steel", a_, b_, 2.55, 2.94, c_, d_, 9)
    # A planter of cedar under the living room's window.
    x0, x1, z0, z1 = -4.95, -2.62, -0.66, -0.24
    low = min(soil(x0, z0), soil(x1, z0), soil(x0, z1), soil(x1, z1)) - 0.1
    high = max(soil(x0, z0), soil(x1, z0)) + 0.42
    for v in range(3):
        y0, y1 = (low if v == 0 else high - 0.14 * (3 - v) + 0.006), high - 0.14 * (2 - v)
        for a_, b_, c_, d_ in ((x0, x1, z0, z0 + 0.03), (x0, x0 + 0.03, z0 + 0.03, z1), (x1 - 0.03, x1, z0 + 0.03, z1)):
            box(m, "cedar", a_, b_, y0, y1, c_, d_, 0.5)
    ring = P.to_plan(np.array([(x0 + 0.03, z0 + 0.03), (x1 - 0.03, z0 + 0.03), (x1 - 0.03, z1), (x0 + 0.03, z1)]))
    m.area("soil", [tuple(v) for v in ring], lambda p, v=high - 0.06: np.full(len(p), v))
    for i in range(7):
        c = P.to_plan(np.array([x0 + 0.22 + i * 0.315, (z0 + z1) / 2 + 0.04 * (-1) ** i]))
        plants.append((("garden", "scrub", "garden")[i % 3], float(c[0]), float(c[1]), i * 2.1 % 6.28, 0.20 + 0.04 * (i % 3), 0.5, high - 0.08))
    block(x0, x1, z0, z1, low, high + 0.2)
    # The bay: a white tee at either end and the kerb line between, worn as all paint there.
    kerb = paint.curve(P.KERB_SOUTH)
    i, n = int(np.linalg.norm(kerb - P.to_plan(np.array(P.BAY["kerb"])), axis=1).argmin()), int(P.BAY["long"])
    line = kerb[i - n : i + n + 1]
    for e, w in ((0, slice(0, 2)), (-1, slice(-2, None))):
        t = unit(line[w][1] - line[w][0])
        side = np.array([t[1], -t[0]])
        for a_, b_, c_, d_ in ((-0.05, 0.05, 0.45, 2.20), (-0.45, 0.45, 2.10, 2.20)):
            paint.shape(m, "paint.white", np.array([line[e] + t * u + side * v for u, v in ((a_, c_), (b_, c_), (b_, d_), (a_, d_))]), h)
    return plants, solid


# ---------- into the shipped street ----------

MINE = ("wall.22", "roof.22", "flat.22")
ABOUT = ("trim", "window.frame", "pane.dark", "pane.blind", "metal.steel", "panel", "lantern", "lantern.glass", "garage.gap", "door", "wall.step", "bin.black", "bin.blue", "bin.green", "bin.wheel")


def read(path):
    """{finish: (points, normals, uv, faces, light)} of a block as tools/kerbside wrote it."""
    b = path.read_bytes()
    k = struct.unpack("<I", b[12:16])[0]
    g, o = json.loads(b[20 : 20 + k]), 28 + k

    def rows(i):
        a = g["accessors"][i]
        v = g["bufferViews"][a["bufferView"]]
        t, c = {5126: "<f4", 5125: "<u4", 5121: "u1"}[a["componentType"]], {"VEC4": 4, "VEC3": 3, "VEC2": 2, "SCALAR": 1}[a["type"]]
        return np.frombuffer(b, t, a["count"] * c, o + v.get("byteOffset", 0)).reshape(-1, c)

    out = {}
    for p in g["meshes"][0]["primitives"]:
        q = p["attributes"]
        out[g["materials"][p["material"]]["name"]] = (rows(q["POSITION"]), rows(q["NORMAL"]), rows(q["TEXCOORD_0"]) if "TEXCOORD_0" in q else None,
                                                      rows(p["indices"]).reshape(-1, 3).astype("i8"), rows(q["COLOR_0"]) / 255 if "COLOR_0" in q else None)  # fmt: skip
    return out


def less(part, gone):
    """A surface without some of its faces, and without the points that only they had."""
    p, n, uv, f, light = part
    f = f[~gone]
    used, f = np.unique(f, return_inverse=True)
    return tuple(None if a is None else a[used] for a in (p, n, uv)) + (f.reshape(-1, 3), None if light is None else light[used])


# What the rooms take of my own house: x, y and z of the shared area's two halves, and of the bedroom's side of the wall that was the wing's outer one.
# Ten centimetres over the ceilings, as what is left ends in teeth of that size.
ROOMS = [((-7.60, -0.40), (-0.4, 2.60), (3.08, 9.70)), ((-7.60, -1.85), (-0.4, 2.60), (-0.10, 3.10)), ((-1.90, 3.60), (-0.4, 2.60), (-0.10, 4.00)),
         ((-3.14, -2.26), (2.40, 3.50), (3.41, 4.89))]  # the last is the roof light's shaft


def clear(parts):
    """Walls that the addition made inner ones, and eaves where roofs run through each other: what of them lies in the rooms goes."""
    for name in ("roof.22", "flat.22", "trim", "wall.22"):
        if name not in parts:
            continue
        p, n, uv, f = parts[name]
        tris, more = f, [[p], [n], [uv]]
        count, kept = len(p), []
        for _ in range(18):
            P_, N_, U_ = (np.concatenate(v) for v in more)
            q = at_room(P_[tris.reshape(-1)]).reshape(-1, 3, 3)
            size = np.linalg.norm(q - np.roll(q, 1, 1), axis=2).max(1)
            low, high, mid = q.min(1), q.max(1), q.mean(1)
            touch, within, whole = (np.zeros(len(tris), bool) for _ in range(3))
            for box_ in ROOMS:
                a, b = np.array(box_).T
                touch |= (high > a).all(1) & (low < b).all(1)
                whole |= (low > a).all(1) & (high < b).all(1)
                within |= (mid > a).all(1) & (mid < b).all(1)
            split = touch & ~whole & (size > 0.12)
            kept.append(tris[~split & ~within])
            tris = tris[split]
            if not len(tris):
                break
            # In two across the longest side.
            e = q[split] - np.roll(q[split], -1, 1)
            k = np.linalg.norm(e, axis=2).argmax(1)
            row = np.arange(len(tris))
            a, b, c = tris[row, k], tris[row, (k + 1) % 3], tris[row, (k + 2) % 3]
            new = count + row
            for v, old in zip(more, (P_, N_, U_)):
                v.append((old[a] + old[b]) / 2)
            count += len(row)
            tris = np.r_[np.stack([a, new, c], 1), np.stack([new, b, c], 1)]
        else:
            kept.append(tris)
        f = np.concatenate(kept)
        P_, N_, U_ = (np.concatenate(v) for v in more)
        used, f = np.unique(f, return_inverse=True)
        parts[name] = (P_[used], N_[used], U_[used], f.reshape(-1, 3))
    return parts


def at_room(p):
    q = P.to_room(p[:, [0, 2]])
    return np.c_[q[:, 0], p[:, 1], q[:, 1]]


def main():
    clock = time.time()
    import block
    from tools.kerbside import light as daylight

    came, out = Path(sys.argv[2]), Path(sys.argv[3])
    told, had = json.loads((came / "block.json").read_text()), read(came / "block.glb.bin")
    feet = np.fromfile(came / "ground.bin", "<i2").astype("f8")
    side = int(round(len(feet) ** 0.5))
    feet = feet.reshape(side, side) / 1000
    half, cell = told["half"], 2 * told["half"] / side
    mid = (np.arange(side)) * cell - half
    room = P.to_room(np.stack(np.meshgrid(mid, mid), -1))
    inside = (room[..., 0] > -7.7) & (room[..., 0] < 5.3) & (room[..., 1] < 9.8) & ((room[..., 1] > 4.0) | ((room[..., 0] > -7.4) & (room[..., 0] < -1.95) & (room[..., 1] > 0.3)))
    feet = np.where(inside, np.minimum(feet, -0.13), feet)

    def h(p):
        p = np.asarray(p, float).reshape(-1, 2)
        return nd.map_coordinates(feet, [(p[:, 1] + half) / cell, (p[:, 0] + half) / cell], order=1, mode="nearest")

    # What goes: my house with all that hangs on it, the bins, the bed's old wall, the cycle lane where the car stands.
    kerb = paint.curve(P.KERB_SOUTH)
    i, n = int(np.linalg.norm(kerb - P.to_plan(np.array(P.BAY["kerb"])), axis=1).argmin()), int(P.BAY["long"])
    bay, behind = P.to_room(kerb[i - n : i + n + 1]), P.to_room(kerb[i - n - 3 : i - n + 1])
    was = P.to_room(np.array([(1.55, -0.78), (-0.05, -3.36), (-4.38, -5.49)]))
    dropped = {}
    for name, part in list(had.items()):
        p, f = part[0], part[3]
        c = p[f].mean(1)
        gone = np.zeros(len(f), bool)
        if name in MINE or name == "bed.wall":
            gone[:] = True
        elif name in ABOUT:
            gone = (c[:, 0] > -8.4) & (c[:, 0] < 6.0) & (c[:, 2] > -0.9) & (c[:, 2] < 20.1)
        elif name == "concrete.kerb":
            for a, b in zip(was, was[1:]):
                t = np.clip(((c[:, [0, 2]] - a) @ (b - a)) / ((b - a) @ (b - a)), 0, 1)[:, None]
                gone |= np.linalg.norm(c[:, [0, 2]] - a - t * (b - a), axis=1) < 0.16
        elif name.startswith(("paint.white", "paint.green", "post.")):
            d = np.linalg.norm(c[:, None, [0, 2]] - bay[None], axis=2)
            near = d.argmin(1)
            gone = (d.min(1) < 2.5) & (near > 0) & (near < len(bay) - 1)
            if name == "paint.white":  # the lines of the cycle lane go as far back as they were drawn
                gone |= (np.linalg.norm(c[:, None, [0, 2]] - behind[None], axis=2).min(1) < 2.5) & (c[:, 2] < -7.2)
        if gone.any():
            dropped[name] = int(gone.sum())
            had[name] = less(part, gone)
            if not len(had[name][3]):
                del had[name]
    print("lifted out", dropped)
    # No ground under the rooms. The wing's was cut already.
    p, nrm, uv, f, _ = had["ground"]
    there = P.to_plan(p[:, [0, 2]])
    got = np.c_[there[:, 0], p[:, 1], there[:, 1]].astype("f8"), np.tile([0, 1.0, 0], (len(p), 1)), uv.astype("f8"), f
    for space in block.rooms()[1:]:
        got = block.cut(*got, space)
    fresh = got[0][len(p) :]
    # Back by the very way it came: P.to_room is some millimetres off at ten metres, and light falls through such a seam.
    back = np.linalg.lstsq(np.c_[there, np.ones(len(p))], p[:, [0, 2]].astype("f8"), rcond=None)[0]
    r = np.c_[fresh[:, [0, 2]], np.ones(len(fresh))] @ back
    fresh = np.c_[r[:, 0], fresh[:, 1], r[:, 1]].astype("f4")
    far, same = cKDTree(p).query(fresh)
    fresh = np.where((far < 1e-3)[:, None], p[same], fresh)
    had["ground"] = (np.r_[p, fresh], np.r_[nrm, np.tile([0, 1, 0], (len(fresh), 1)).astype("f4")], got[2].astype("f4"), got[3], None)
    # What comes.
    m = Mesh()
    look = {a: b for a, b in P.HOUSE_LOOK.items()} | dict(wall="wall.22", roof="roof.22", flat="flat.22")
    plain.build(m, P.HOUSE, 0.0, look)
    windows(m)
    block.panels(m)
    porch, bins = block.dress(m, h)
    block.bed(m, h)
    pots, solid = draw(m, h)
    new = clear(m.merged())
    print(f"drawn {time.time() - clock:.0f} s: {m.triangles():,} triangles in {len(new)} finishes")
    # The light, with everything that stands there now in its way.
    def world(p):
        q = P.to_plan(p[:, [0, 2]])
        return np.c_[q[:, 0], p[:, 1], q[:, 1]]

    thin = ("paint", "wire", "concrete.gutter")
    tris = [world(v[0])[v[3]] for name, v in had.items() if not name.startswith(thin)] + [v[0][v[3]] for name, v in new.items() if not name.startswith(thin)]
    keep, plants = {}, []
    tall = dict(ficus=7.6, gum=5.0, garden=2.2, scrub=1.5)
    for kind, rows in told["plants"].items():
        a = np.array(rows).reshape(-1, 5)
        a = a[~((a[:, 0] > -9.8) & (a[:, 0] < -1.9) & (a[:, 2] > -0.2) & (a[:, 2] < 5.8))]
        keep[kind] = a
        g = P.to_plan(a[:, [0, 2]])
        plants += [(kind, x, z, t, s, s * tall[kind]) for (x, z), t, s in zip(g, a[:, 3], a[:, 4])]

    class Land:
        feet = None
        of = staticmethod(lambda _: h)

    rays = daylight.Rays(np.concatenate([*tris, block.crowns(plants, Land)]), block.LATITUDE, block.DECLINATION, block.HOURS)
    for name, (p, nrm, uv, f) in new.items():
        light = rays.light(p, nrm, 64, 6)
        q, k = P.to_room(p[:, [0, 2]]), P.to_room(nrm[:, [0, 2]] + P.ZERO)
        q, k = np.c_[q[:, 0], p[:, 1], q[:, 1]], np.c_[k[:, 0], nrm[:, 1], k[:, 1]]
        if name in had:
            a = had[name]
            had[name] = (np.r_[a[0], q], np.r_[a[1], k], np.r_[a[2], uv[:, :2]], np.r_[a[3], f + len(a[0])], np.r_[a[4], light])
        else:
            had[name] = (q, k, uv[:, :2], f, light)
    print(f"points lit {time.time() - clock:.0f} s")
    shade(came, out, rays, h, half)
    print(f"ground lit {time.time() - clock:.0f} s")
    size = write(out / "block.glb.bin", {"Block": [(name, *had[name]) for name in sorted(had)]})
    np.round(feet * 1000).astype("<i2").tofile(out / "ground.bin")
    for kind, x, z, t, s, _, y in pots:
        q = P.to_room(np.array([x, z]))
        keep[kind] = np.r_[keep[kind], [[q[0], y, q[1], t, s]]]
    told["plants"] = {k: [round(float(v), 3) for v in a.ravel()] for k, a in keep.items()}
    ring = lambda s: dict(s, ring=[[round(float(v), 3) for v in P.to_room(np.array(p, float))] for p in s["ring"]])  # noqa: E731
    bin_ = lambda s: not s["mine"] and -5.0 < s["ring"][0][0] < -2.5 and 4.5 < s["ring"][0][1] < 5.0  # noqa: E731
    added = P.HOUSE["parts"][4]
    x0, z0, x1, z1 = added["box"]
    told["solids"] = [s for s in told["solids"] if not bin_(s)] + [dict(ring=[[x0, z0], [x1, z0], [x1, z1], [x0, z1]], low=-0.5, high=added["eave"], mine=True)] + [ring(s) for s in bins + solid]
    for k, s in enumerate(s for s in told["solids"] if s["mine"]):
        s["walked"] = k in P.WALKED  # sm_dewey.tscn has the walls of those
    told["porch"] = [[*(round(float(v), 3) for v in P.to_room(np.array([x, z]))), round(float(y), 2)] for x, y, z in porch]
    told["finishes"] |= {k: v for k, v in block.finishes({}).items() if k in had and k not in told["finishes"]}
    told["finishes"] = {k: v for k, v in told["finishes"].items() if k in had}
    (out / "block.json").write_text(json.dumps(told, separators=(",", ":")))
    print(f"written {time.time() - clock:.0f} s, {size / 1e6:.1f} MB, {len(had)} finishes")


def windows(m):
    """Boards round the openings that hall.py fills, and two windows that nobody comes near."""
    own = Mesh()
    parts = P.HOUSE["parts"]
    for name, (k, s, *hole) in P.OPENINGS.items():
        if name != "door":
            plain.casing(own, plain.Wall(parts[k], s), hole, "trim")
    for k, s, a, b, y0, y1 in P.PANES:
        plain.window(own, plain.Wall(parts[k], s), (a + 0.003, b - 0.003, y0 + 0.003, y1 - 0.003), "trim", "pane.blind")
    for finish, rows in own.parts.items():
        for p, n, uv, f in rows:
            g, d = P.to_plan(p[:, [0, 2]]), P.to_plan(n[:, [0, 2]]) - P.ZERO
            m.add(finish, np.c_[g[:, 0], p[:, 1], g[:, 1]], np.c_[d[:, 0], n[:, 1], d[:, 1]], uv, f)


def shade(came, out, rays, h, half):
    """The picture of the ground's light, made again round the house and laid softly into the old one."""
    old = np.asarray(Image.open(came / "shade.png").convert("RGBA"), "f4") / 255
    s = old.shape[0]
    g = (np.arange(s) + 0.5) * 2 * half / s - half
    q = np.stack(np.meshgrid(g, g), -1)
    r = P.to_room(q)
    near = np.minimum(np.minimum(r[..., 0] + 14, 8.5 - r[..., 0]), np.minimum(r[..., 1] + 11, 8 - r[..., 1]))
    todo = near > -0.6
    w = np.clip(near / 1.5, 0, 1)[..., None]
    p = q[todo]
    y = h(p)
    e = 0.3
    slope = np.stack([h(p - (e, 0)) - h(p + (e, 0)), np.full(len(p), 2 * e), h(p - (0, e)) - h(p + (0, e))], -1)
    made = old.copy()
    made[todo] = rays.light(np.c_[p[:, 0], y + 0.02, p[:, 1]], unit(slope), 48, 4)
    weight = nd.gaussian_filter(todo.astype("f4"), 0.8)
    for i in range(4):  # as block.pictures smooths it, but inside what was made only
        made[..., i] = nd.gaussian_filter(np.where(todo, made[..., i], 0), 0.8) / np.maximum(weight, 1e-3)
    both = np.where(todo[..., None], old * (1 - w) + made * w, old)
    full = (np.clip(both, 0, 1) * 255 + 0.5).astype("u1") & 0xFC
    kept = (np.asarray(Image.open(came / "shade.png").convert("RGBA")))
    full = np.where(todo[..., None], full | (full >> 6), kept)
    Image.fromarray(full, "RGBA").save(out / "shade.png", optimize=True)


if __name__ == "__main__":
    main()
