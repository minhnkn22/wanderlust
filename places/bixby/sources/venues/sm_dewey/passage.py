"""The shared passage from the front door to the pavement, and the kerb bay: fence, gate, lattice, slabs, pots, letter boxes, the bay's paint. block.py draws it into the bend (`draw`),
takes out what would stand in the house's rooms (`clear`) and gives the addition its windows (`windows`).
"""
import numpy as np
from scipy import ndimage as nd

import plan as P
from tools.houses import plain
from tools.kerbside import paint
from tools.kerbside.mesh import Mesh, unit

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
