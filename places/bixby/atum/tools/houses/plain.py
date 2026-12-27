"""Small American houses, bungalows and their garages, as triangles for a place whose light is baked: massing.py's boxes with
walls, eaves, casings, windows, doors and garage doors.

    from tools.houses import plain
    plain.build(mesh, house, base, look)         # mesh: tools/kerbside/mesh.py, house: a row of massing.py, base: y of its ground

``dress.py`` writes records for addons/anka_world/fronts, whose shader draws whole streets of thousands of windows. This one draws a few
houses that somebody stands before. ``look``:

  wall, trim, roof, door, garage   finishes, by default "wall", "trim", "roof", "door", "garage"
  overhang   metres of eaves, 0.45
  doors      [[part, side, place]], garages the same: which part of the house, which side (0 is +z, 1 +x, 2 -z, 3 -x in its frame), and
             where along it from 0 to 1
  windows    {"wide", "tall", "head", "every"}: size, height of the upper edge, and metres of wall for each
  holes      [[part, side, from, to, low, high]]: an opening that something else fills, in metres along x or z
  deep       how far the faces of such an opening go into the wall, 0.14
  no         [[part, side]] walls without any
  seed       which windows have a curtain
"""

import numpy as np

from ..kerbside.mesh import Mesh, unit
from .dress import exposed
from .massing import basis, top_at

WINDOW = dict(wide=1.25, tall=1.15, head=2.08, every=2.9)
OUT = ((0, 0, 1), (1, 0, 0), (0, 0, -1), (-1, 0, 0))


class Wall:
    """One side of a part: ``at(t, y, out)`` gives the point at t metres along x or z, y up and so far out of the wall."""

    def __init__(self, part, side):
        x0, z0, x1, z1 = part["box"]
        self.part, self.side, self.line = part, side, (z1, x1, z0, x0)[side]
        self.out = np.array(OUT[side], float)

    def at(self, t, y, out=0.0):
        p = np.array([t, y, self.line]) if self.side % 2 == 0 else np.array([self.line, y, t])
        return p + self.out * out

    def top(self, t):
        return float(top_at(self.part, *((t, self.line) if self.side % 2 == 0 else (self.line, t))))

    def ridge(self):
        x0, z0, x1, z1 = self.part["box"]
        return (x0 + x1) / 2 if self.side % 2 == 0 else (z0 + z1) / 2

    def box(self, m, finish, t0, t1, y0, y1, low, high, sides=None, step=9):
        """A bar on the wall from ``low`` to ``high`` metres out of it."""
        a, b = self.at(t0, y0, low), self.at(t1, y1, high)
        m.box(finish, (a + b) / 2, np.abs(b - a), step=step)


def panel(m, finish, wall, a, b, low, holes, step):
    """A wall from the ground to the roof with holes (from, to, low, high)."""
    cuts = {a, b} | {v for h in holes for v in h[:2]}
    if a < wall.ridge() < b:
        cuts.add(wall.ridge())
    cuts = sorted(cuts)
    for t0, t1 in zip(cuts, cuts[1:]):
        if t1 - t0 < 1e-3:
            continue
        y, top = low, (wall.top(t0), wall.top(t1))
        for h in sorted((h for h in holes if h[0] <= t0 + 1e-6 and h[1] >= t1 - 1e-6), key=lambda h: h[2]):
            if h[2] > y:
                m.quad(finish, wall.at(t0, y), wall.at(t1, y), wall.at(t1, h[2]), wall.at(t0, h[2]), wall.out, (t0, y), step)
            y = max(y, h[3])
        m.quad(finish, wall.at(t0, y), wall.at(t1, y), wall.at(t1, top[1]), wall.at(t0, top[0]), wall.out, (t0, y), step)


def reveal(m, finish, wall, hole, deep, step=9):
    """The four inner faces of a hole."""
    a, b, y0, y1 = hole
    way = wall.at(1, 0) - wall.at(0, 0)
    for p, q, n in (((a, y0), (a, y1), way), ((b, y0), (b, y1), -way), ((a, y0), (b, y0), (0, 1, 0)), ((a, y1), (b, y1), (0, -1, 0))):
        m.quad(finish, wall.at(*p), wall.at(*q), wall.at(*q, -deep), wall.at(*p, -deep), n, step=step)


def casing(m, wall, hole, trim, wide=0.09, sill=True):
    a, b, y0, y1 = hole
    wall.box(m, trim, a - wide, a, y0, y1, 0, 0.022)
    wall.box(m, trim, b, b + wide, y0, y1, 0, 0.022)
    wall.box(m, trim, a - wide - 0.02, b + wide + 0.02, y1, y1 + wide + 0.015, 0, 0.03)
    if sill:
        wall.box(m, trim, a - wide - 0.03, b + wide + 0.03, y0 - 0.045, y0, -0.02, 0.055)
        wall.box(m, trim, a - wide, b + wide, y0 - 0.12, y0 - 0.045, 0, 0.018)


def window(m, wall, hole, trim, pane, frame="window.frame"):
    """Two sashes side by side or one over the other, set 7 cm into the wall."""
    a, b, y0, y1 = hole
    reveal(m, trim, wall, hole, 0.09)
    casing(m, wall, hole, trim)
    t, z0, z1 = 0.045, -0.085, -0.05
    for u0, u1, v0, v1 in ((a, a + t, y0, y1), (b - t, b, y0, y1), (a, b, y0, y0 + t), (a, b, y1 - t, y1)):
        wall.box(m, frame, u0, u1, v0, v1, z0, z1)
    if b - a > 1.1:
        wall.box(m, frame, (a + b) / 2 - 0.03, (a + b) / 2 + 0.03, y0, y1, z0, z1 + 0.012)
    else:
        wall.box(m, frame, a, b, (y0 + y1) / 2 - 0.022, (y0 + y1) / 2 + 0.022, z0, z1 + 0.012)
    m.quad(pane, wall.at(a, y0, -0.07), wall.at(b, y0, -0.07), wall.at(b, y1, -0.07), wall.at(a, y1, -0.07), wall.out, step=9)


def garage(m, wall, hole, finish, trim, rows=4, columns=4):
    """A sectional door of raised panels."""
    a, b, y0, y1 = hole
    reveal(m, trim, wall, hole, 0.14)
    casing(m, wall, hole, trim, 0.11, False)
    m.quad(finish, wall.at(a, y0, -0.12), wall.at(b, y0, -0.12), wall.at(b, y1, -0.12), wall.at(a, y1, -0.12), wall.out, (a, y0), 0.6)
    columns = max(columns, round((b - a) / 0.62))
    w, h = (b - a) / columns, (y1 - y0) / rows
    for r in range(rows):
        wall.box(m, "garage.gap", a, b, y0 + r * h - 0.004, y0 + r * h + 0.004, -0.12, -0.1185)
        for c in range(columns):
            wall.box(m, finish, a + c * w + 0.07, a + (c + 1) * w - 0.07, y0 + r * h + 0.09, y0 + (r + 1) * h - 0.09, -0.12, -0.108)


def door(m, wall, hole, finish, trim):
    a, b, y0, y1 = hole
    reveal(m, trim, wall, hole, 0.1)
    casing(m, wall, hole, trim, 0.09, False)
    m.quad(finish, wall.at(a, y0, -0.06), wall.at(b, y0, -0.06), wall.at(b, y1, -0.06), wall.at(a, y1, -0.06), wall.out, (a, y0), 0.5)
    w = b - a
    for u0, u1, v0, v1 in ((0.14, 0.86, 0.08, 0.42), (0.14, 0.46, 0.5, 0.93), (0.54, 0.86, 0.5, 0.93)):
        wall.box(m, finish, a + u0 * w, a + u1 * w, y0 + v0 * (y1 - y0), y0 + v1 * (y1 - y0), -0.06, -0.052)
    wall.box(m, "metal.steel", b - 0.09, b - 0.05, y0 + 0.93, y0 + 1.04, -0.06, -0.01)
    wall.box(m, "wall.step", a - 0.2, b + 0.2, y0 - 0.14, y0, -0.1, 0.5)


def slab(m, corners, thick, roof, trim, step):
    """A slope of a roof: shingles above, boards below, a fascia round it. The first two corners are its eave, all in turn."""
    p = np.array(corners, float)
    # On a square hip both ends of the ridge are the same peak.
    if len(p) == 4 and np.linalg.norm(p[2] - p[3]) < 1e-6: p = p[:3]
    up = np.array([0, thick, 0])
    n = unit(np.cross(p[1] - p[0], p[-1] - p[0]))
    n = n if n[1] > 0 else -n
    wide = np.linalg.norm(p[1] - p[0])
    if len(p) == 4:
        m.quad(roof, *(p + up), n, step=step)
        m.quad(trim, *p, -n, step=max(step, 1.2))
    else:
        along = (p[1] - p[0]) / wide
        rise = np.cross(n, along)
        rise = rise if rise[1] > 0 else -rise
        uv = np.c_[(p - p[0]) @ along, (p - p[0]) @ rise]
        m.add(roof, p + up, np.tile(n, (3, 1)), uv, [[0, 1, 2]])
        m.add(trim, p, np.tile(-n, (3, 1)), uv, [[0, 1, 2]])
    middle = p.mean(0)
    for a, b in zip(p, np.roll(p, -1, 0)):
        k = np.cross(b - a, [0, 1.0, 0])
        k = k if k @ (a - middle) > 0 else -k
        m.quad(trim, a - [0, 0.02, 0], b - [0, 0.02, 0], b + up, a + up, k, step=max(step, 1.2))


def roof(m, part, look, lift=0.0):
    x0, z0, x1, z1 = part["box"]
    o, step, thick = look["overhang"], look["step"], 0.12
    r, t = look["roof"], look["trim"]
    kind, way = part["roof"], part["way"]
    e, h = part["eave"] + lift, part["eave"] + part["rise"] + lift
    X0, X1, Z0, Z1 = x0 - o, x1 + o, z0 - o, z1 + o
    if kind == "flat":
        o *= 0.6
        slab(m, [(x0 - o, e, z1 + o), (x1 + o, e, z1 + o), (x1 + o, e, z0 - o), (x0 - o, e, z0 - o)], 0.16, look.get("flat", r), t, step)
    elif kind == "gable" and way == 0:
        s = part["rise"] / ((z1 - z0) / 2)
        c, low = (z0 + z1) / 2, e - s * o
        slab(m, [(X0, low, Z1), (X1, low, Z1), (X1, h, c), (X0, h, c)], thick, r, t, step)
        slab(m, [(X1, low, Z0), (X0, low, Z0), (X0, h, c), (X1, h, c)], thick, r, t, step)
    elif kind == "gable":
        s = part["rise"] / ((x1 - x0) / 2)
        c, low = (x0 + x1) / 2, e - s * o
        slab(m, [(X1, low, Z1), (X1, low, Z0), (c, h, Z0), (c, h, Z1)], thick, r, t, step)
        slab(m, [(X0, low, Z0), (X0, low, Z1), (c, h, Z1), (c, h, Z0)], thick, r, t, step)
    elif kind == "shed":
        run = (x1 - x0) if way % 2 == 0 else (z1 - z0)
        s = part["rise"] / run * o
        ring = {0: [(X0, Z0), (X0, Z1), (X1, Z1), (X1, Z0)], 2: [(X1, Z1), (X1, Z0), (X0, Z0), (X0, Z1)],
                1: [(X1, Z0), (X0, Z0), (X0, Z1), (X1, Z1)], 3: [(X0, Z1), (X1, Z1), (X1, Z0), (X0, Z0)]}[way]  # fmt: skip
        slab(m, [(x, y, z) for (x, z), y in zip(ring, (e - s, e - s, h + s, h + s))], thick, r, t, step)
    else:
        a = min(x1 - x0, z1 - z0) / 2
        low = e - part["rise"] / a * o
        if x1 - x0 >= z1 - z0:
            p, q = (x0 + a, h, (z0 + z1) / 2), (x1 - a, h, (z0 + z1) / 2)
            slab(m, [(X0, low, Z1), (X1, low, Z1), q, p], thick, r, t, step), slab(m, [(X1, low, Z0), (X0, low, Z0), p, q], thick, r, t, step)
            slab(m, [(X0, low, Z0), (X0, low, Z1), p], thick, r, t, step), slab(m, [(X1, low, Z1), (X1, low, Z0), q], thick, r, t, step)
        else:
            p, q = ((x0 + x1) / 2, h, z0 + a), ((x0 + x1) / 2, h, z1 - a)
            slab(m, [(X0, low, Z0), (X0, low, Z1), q, p], thick, r, t, step), slab(m, [(X1, low, Z1), (X1, low, Z0), p, q], thick, r, t, step)
            slab(m, [(X1, low, Z0), (X0, low, Z0), p], thick, r, t, step), slab(m, [(X0, low, Z1), (X1, low, Z1), q], thick, r, t, step)


def build(mesh, one, base, look):
    """Draw a house into ``mesh``. Returns its boxes in the place: [(corners (x, z), low, high)]."""
    look = dict(dict(wall="wall", trim="trim", roof="roof", door="door", garage="garage", overhang=0.45, step=1.0, seed=0), **look)
    rng = np.random.default_rng(look["seed"])
    size = dict(WINDOW, **look.get("windows", {}))
    m, parts = Mesh(), one["parts"]
    closed = {tuple(v) for v in look.get("no", [])}
    named = [(k, d) for k in ("doors", "garages") for d in look.get(k, [])]
    for k, part in enumerate(parts):
        roof(m, part, look, 0.006 * k if part["roof"] == "flat" else 0.0)
        for side, a, b, low, _ in exposed(parts, k):
            wall, (a, b) = Wall(part, side), sorted((a, b))
            given = [h[2:] for h in look.get("holes", []) if h[0] == k and h[1] == side and h[2] >= a - 0.05 and h[3] <= b + 0.05]
            holes, busy = [tuple(h) for h in given], [(h[0] - 0.4, h[1] + 0.4) for h in given]
            low = low - 0.15 if low > 0.1 else -1.6
            if low < 0:
                for what, (p, s, f) in named:
                    if (p, s) != (k, side):
                        continue
                    x0, z0, x1, z1 = part["box"]
                    t = (x0 + (x1 - x0) * f) if side % 2 == 0 else (z0 + (z1 - z0) * f)
                    half = 0.46 if what == "doors" else min(2.45, (b - a) / 2 - 0.35)
                    if t - half < a + 0.05 or t + half > b - 0.05:
                        continue
                    hole = (t - half, t + half, 0.14 if what == "doors" else 0.02, 2.17 if what == "doors" else 2.15)
                    (door if what == "doors" else garage)(m, wall, hole, look["door" if what == "doors" else "garage"], look["trim"])
                    holes.append(hole), busy.append((hole[0] - 0.35, hole[1] + 0.35))
            high = min(wall.top(a + 0.1), wall.top(b - 0.1), wall.top((a + b) / 2))
            if (k, side) not in closed and low < 0 and high > size["head"] + 0.15:
                count = int((b - a - 0.5) // size["every"]) or int(b - a > size["wide"] + 0.9)
                for i in range(count):
                    t = a + (b - a) * (i + 0.5) / count
                    wide = size["wide"] * rng.choice([0.7, 1.0, 1.0, 1.35])
                    hole = (t - wide / 2, t + wide / 2, size["head"] - size["tall"], size["head"])
                    if rng.random() < 0.12 or hole[0] < a + 0.25 or hole[1] > b - 0.25 or any(hole[0] < v and hole[1] > u for u, v in busy):
                        continue
                    window(m, wall, hole, look["trim"], "pane.blind" if rng.random() < 0.55 else "pane.dark")
                    holes.append(hole)
            for h in given:
                reveal(m, look["wall"], wall, h, look.get("deep", 0.14), 0.5)
            panel(m, look["wall"], wall, a, b, low, holes, look["step"])
    turn = basis(one["yaw"])
    full = np.array([[turn[0, 0], 0, turn[0, 1]], [0, 1, 0], [turn[1, 0], 0, turn[1, 1]]])
    offset = np.array([one["at"][0], base, one["at"][1]])
    for finish, rows in m.parts.items():
        mesh.parts.setdefault(finish, []).extend((p @ full + offset, n @ full, uv, f) for p, n, uv, f in rows)
    out = []
    for part in parts:
        x0, z0, x1, z1 = part["box"]
        out.append((np.array([[x0, z0], [x1, z0], [x1, z1], [x0, z1]]) @ turn + one["at"], base - 0.5, base + part["eave"]))
    return out
