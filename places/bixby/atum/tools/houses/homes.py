"""Whole small houses on the roofs that planes.py found: walls below their eaves, windows with frames, doors with steps, garages, porches, gutters, chimneys, all of it seen from the street, from a roof's height and from the garden.

    from tools.houses import homes, planes
    found = planes.houses(...)
    drawn = homes.Drawn()                                   # one for a square of the town
    homes.draw(drawn, found[0], soil, look)                 # soil(x, z): the ground of the game, in the place's metres. look: see LOOK
    drawn.write("a.glb.bin", palette)                       # two meshes, "base" and "fine", each with the finishes "paint", "roofing", "glass"

plain.py draws boxes with roofs of a kind. Here a house is as many slopes as the survey saw, at any angle, and every wall stands where a slope ends: `overhang` inside a pitched edge, flush below a flat roof
with its parapet, and on the roof below where one part stands over another. "base" is what one sees from across the town, "fine" what one sees within some sixty metres: sills, bars, gutters, vents, meters.

Three materials draw a street: architecture/painted.gdshader takes its colours from a small picture of all paints, roofing.gdshader knows shingles, clay tiles, gravel and felt, sash.gdshader is glass with a room behind it.
"""

import math
import zlib

import mapbox_earcut
import numpy as np
import shapely
from shapely.geometry import LineString, MultiPolygon, Point, Polygon, box
from shapely.ops import unary_union

from ..kerbside.mesh import Mesh, write
from . import yard

# What one can say of a house. Colours are linear, roofs too.
LOOK = dict(
    kind="bungalow",        # a key of KINDS
    front=0,                # the side that looks at the street: 0 is +z of its own frame, 1 +x, 2 -z, 3 -x
    seen=(),                # other sides that a street runs by: they have the windows of a front, and no door
    room=99.0,              # metres from the front to the pavement: how far a porch may come out
    wall=(0.62, 0.58, 0.5), trim=(0.75, 0.75, 0.72), door=(0.1, 0.05, 0.03), garage=(0.7, 0.7, 0.67), frame=(0.75, 0.75, 0.72),
    skin="stucco",          # of the walls: smooth, brick, stucco, boards
    base=None,              # [finish skin, colour, metres high]: a wainscot of brick or boards below the windows of the front
    skirt=None,             # [finish skin, colour]: boards or sheet from the ground up to the floor, all the way round, where a house stands on piers
    porch=None,             # over the door: None, "shed" a sloping roof on two posts, "gable" one with a gable, "slab" a flat one
    bay=False,              # a window that stands out of the front, where a wall is long enough
    shutters=None,          # their colour, beside windows of one light
    cloth=None,             # the colour of awnings over some windows
    roof=("shingle", (0.12, 0.11, 0.1)),    # what a pitched roof is covered with
    flat=("felt", (0.5, 0.5, 0.48)),        # and a flat one
    overhang=0.45, parapet=0.35, eaves=False,       # `eaves`: flat roofs end in a board as pitched ones do, and have no parapet
    garage_at=None,         # (x, z) of the place: a drive ends there, and the wall behind it has the gate
    walk_at=None,           # (x, z): a path ends there, and the door is as near to it as a wall allows
    stacks=(),              # chimneys that the survey saw: [x, z, wide, deep, top] in the house's frame
    seed=0,
)
# What the windows of a kind are like: [wide, high, head over the floor, metres of wall for each, which bars]
KINDS = {
    "bungalow": dict(front=(1.5, 1.35, 2.1, 3.6, "hung"), side=(0.85, 1.15, 2.1, 3.4, "hung"), floor=0.42, casing=0.1, deep=0.07, vents=True),
    "cottage": dict(front=(1.3, 1.3, 2.08, 3.2, "cross"), side=(0.8, 1.1, 2.08, 3.2, "hung"), floor=0.42, casing=0.11, deep=0.06, vents=True),
    "ranch": dict(front=(2.1, 1.25, 2.08, 4.2, "slide"), side=(1.1, 0.95, 2.08, 3.7, "slide"), floor=0.2, casing=0.07, deep=0.06, vents=True),
    "spanish": dict(front=(1.4, 1.45, 2.15, 3.8, "cross"), side=(0.8, 1.15, 2.15, 3.6, "cross"), floor=0.35, casing=0.0, deep=0.16, vents=False),
    "modern": dict(front=(2.4, 1.9, 2.5, 4.0, "plain"), side=(1.2, 1.3, 2.5, 4.4, "plain"), floor=0.15, casing=0.0, deep=0.1, vents=False),
    "flats": dict(front=(1.8, 1.25, 2.1, 3.4, "slide"), side=(1.2, 1.0, 2.1, 3.5, "slide"), floor=0.12, casing=0.0, deep=0.08, vents=False),
    # A home that came on wheels: narrow, on piers behind a skirt, a small window for every room along its sides. For it: skirt, eaves, skin="boards", a small overhang.
    "mobile": dict(front=(1.6, 1.05, 2.0, 2.6, "slide"), side=(1.0, 0.95, 2.0, 2.7, "slide"), floor=0.62, casing=0.05, deep=0.04, vents=False),
    "shed": dict(front=(0.8, 0.7, 2.0, 6.0, "slide"), side=(0.8, 0.7, 2.0, 7.0, "slide"), floor=0.05, casing=0.08, deep=0.05, vents=True),
}
SKINS = {"smooth": 0.0, "brick": 0.25, "stucco": 0.5, "boards": 1.0}
COVERS = {"shingle": 0.0, "tile": 0.25, "gravel": 0.5, "felt": 0.75, "metal": 1.0}
SURE = {"steel": (0.42, 0.42, 0.41), "dark": (0.015, 0.015, 0.016), "stone": (0.36, 0.35, 0.33), "wood": (0.2, 0.13, 0.08), "black": (0.03, 0.03, 0.032), "brick": (0.28, 0.11, 0.07), "clay": (0.36, 0.13, 0.07), "bin": (0.03, 0.05, 0.1), "lamp": (0.8, 0.75, 0.6)}
OUT = ((0, 0, 1), (1, 0, 0), (0, 0, -1), (-1, 0, 0))
STEP = 0.3              # metres between two roofs that are a wall
STOREY = 2.75           # metres of a storey
LEAST = 2.25            # of wall over a floor that has windows


class Drawn:
    """Houses as they are gathered: finishes by name until `write`, when every paint gets its place in one picture."""

    def __init__(self):
        self.base, self.fine, self.paints = Mesh(), Mesh(), {}
        self.base.step = self.fine.step = 1e6

    def paint(self, colour, skin="smooth", seed=0.5):
        """The name of a finish. Two houses with the same colour share it."""
        name = "p|%s|%s|%.3f" % (",".join("%.3f" % c for c in colour), skin, seed)
        self.paints[name] = (tuple(round(float(c), 3) for c in colour), SKINS[skin], seed)
        return name

    def colours(self):
        return sorted({c for c, _, _ in self.paints.values()})

    def surfaces(self, mesh, palette, side):
        """{"paint" | "roofing" | "glass": (points, normals, layout, faces)}. `palette`: the colours in the order of the picture, `side` its breadth in points."""
        rows = {}
        for finish, (p, n, uv, f) in mesh.merged().items():
            uv = np.pad(uv, ((0, 0), (0, 8 - uv.shape[1])))
            if finish in self.paints:
                colour, skin, seed = self.paints[finish]
                k = palette.index(colour)
                uv[:, 4:8] = [(k % side + 0.5) / side, (k // side + 0.5) / side, skin, seed]
                finish = "paint"
            rows.setdefault(finish, []).append((p, n, uv, f))
        out = {}
        for finish, some in sorted(rows.items()):
            base = np.cumsum([0] + [len(r[0]) for r in some])
            # In steps of 4 mm: a file of numbers that repeat packs to a third of one whose last digits are noise.
            p, n, uv = (np.concatenate([r[i] for r in some]) for i in range(3))
            uv[:, :4] = np.round(uv[:, :4] * 256) / 256
            out[finish] = (np.round(p * 256) / 256, np.round(n * 128) / 128, uv, np.concatenate([r[3] + b for r, b in zip(some, base)]))
        return out

    def write(self, path, palette, side):
        groups = {name: [(finish, *row, None) for finish, row in self.surfaces(mesh, palette, side).items()] for name, mesh in (("base", self.base), ("fine", self.fine)) if mesh.parts}
        return write(path, groups)


class Piece:
    """One slope of a house in its own frame."""

    def __init__(self, shape, plane):
        self.shape, self.plane = shape, np.asarray(plane, float)
        self.steep = float(np.hypot(*self.plane[:2]))
        self.open = False
        shapely.prepare(self.shape)

    def y(self, p):
        p = np.asarray(p, float)
        return p[..., 0] * self.plane[0] + p[..., 1] * self.plane[1] + self.plane[2]


class Face:
    """A wall along x or z, its feet and its top a line of short straight pieces: rows of (from, to, low, low, top, top). `at`, `top` and `box` are those of plain.Wall."""

    def __init__(self, side, line, rows):
        self.side, self.line, self.rows = side, line, sorted(rows)
        self.out = np.array(OUT[side], float)
        self.a, self.b = self.rows[0][0], self.rows[-1][1]

    def at(self, t, y, out=0.0):
        p = np.array([t, y, self.line]) if self.side % 2 == 0 else np.array([self.line, y, t])
        return p + self.out * out

    def _read(self, t, k):
        for r in self.rows:
            if t <= r[1] + 1e-6: break
        s = 0.0 if r[1] - r[0] < 1e-6 else min(max((t - r[0]) / (r[1] - r[0]), 0.0), 1.0)
        return r[k] + (r[k + 1] - r[k]) * s

    def low(self, t): return self._read(t, 2)

    def top(self, t): return self._read(t, 4)

    def least(self, a, b): return min(self.top(t) for t in np.linspace(a, b, 5))

    def box(self, m, finish, t0, t1, y0, y1, low, high, sides=None, step=None):
        a, b = self.at(t0, y0, low), self.at(t1, y1, high)
        m.box(finish, (a + b) / 2, np.abs(b - a), sides=sides or "xXyYzZ", step=step)

    def bar(self, m, finish, t0, t1, y0, y1, out):
        """Only the front of a bar."""
        m.quad(finish, self.at(t0, y0, out), self.at(t1, y0, out), self.at(t1, y1, out), self.at(t0, y1, out), self.out, (t0, y0))

    def place(self, t, y=0.0, out=0.0):
        return tuple(self.at(t, y, out)), (0.0, math.pi / 2, math.pi, -math.pi / 2)[self.side]


def rings(shape):
    return [p for p in (shape.geoms if hasattr(shape, "geoms") else [shape]) if isinstance(p, Polygon) and p.area > 1e-4]


def runs(piece, k, others, here=None):
    """The edge of a piece as rows (from, to, what, who): what lies beyond it, "out", "up" (this one stands over it), "down" (it stands over this one) or "level"."""
    out = []
    for poly in rings(here if here is not None else piece.shape):
        poly = shapely.geometry.polygon.orient(poly, 1.0)
        for ring in (poly.exterior, *poly.interiors):
            at = np.asarray(ring.coords)
            for a, b in zip(at, at[1:]):
                long = np.linalg.norm(b - a)
                if long < 0.02: continue
                way = (b - a) / long
                right = np.array([way[1], -way[0]])           # out of the shape: it runs against the clock
                n = max(1, round(long / 0.2))
                t = (np.arange(n) + 0.5) / n
                p = a + (b - a) * t[:, None] + right * 0.12
                mine = piece.y(p)
                what, who = np.full(n, "out", "U5"), np.full(n, -1)
                best = np.full(n, -1e9)
                for j, other in others:
                    if j == k: continue
                    m = shapely.contains_xy(other.shape, p[:, 0], p[:, 1])
                    if not m.any(): continue
                    h = other.y(p)
                    m &= h > best
                    best = np.where(m, h, best)
                    who = np.where(m, j, who)
                gap = mine - best
                what = np.where(who < 0, "out", np.where(gap > STEP, "up", np.where(gap < -STEP, "down", "level")))
                cuts = [0] + [i for i in range(1, n) if what[i] != what[i - 1] or who[i] != who[i - 1]] + [n]
                rows = [[i / n, j / n, str(what[i]), int(who[i])] for i, j in zip(cuts, cuts[1:])]
                while len(rows) > 1:
                    i = min(range(len(rows)), key=lambda r: rows[r][1] - rows[r][0])
                    if (rows[i][1] - rows[i][0]) * long > 0.35: break
                    if i: rows[i - 1][1] = rows[i][1]
                    else: rows[1][0] = rows[0][0]
                    rows.pop(i)
                out += [(a + (b - a) * r[0], a + (b - a) * r[1], r[2], r[3]) for r in rows]
    return out


def sheet(m, finish, shape, piece, lift, up=1.0, more=None):
    """A piece of a slope, its layout running level and up the slope, in metres."""
    g = piece.plane[:2]
    s = piece.steep
    rise = g / s if s > 0.02 else np.array([0.0, 1.0])
    level = np.array([rise[1], -rise[0]])
    n = np.array([-g[0], 1.0, -g[1]]) * up
    for poly in rings(shape):
        parts = [np.asarray(r.coords)[:-1] for r in (poly.exterior, *poly.interiors)]
        p = np.concatenate(parts)
        f = mapbox_earcut.triangulate_float64(p, np.cumsum([len(r) for r in parts]).astype("u4")).reshape(-1, 3)
        if len(f) == 0: continue
        uv = np.c_[p @ level, p @ rise * math.sqrt(1 + s * s)]
        if more is not None: uv = np.c_[uv, np.zeros((len(p), 2)), np.tile(more, (len(p), 1))]
        m.add(finish, np.c_[p[:, 0], piece.y(p) + lift, p[:, 1]], np.tile(n, (len(p), 1)), uv, f)


def upright(m, finish, a, b, low, high, normal, at=0.0):
    """A face over the line a-b, low and high at both ends."""
    n = np.array([normal[0], 0.0, normal[1]])
    p = [np.array([a[0], low[0], a[1]]), np.array([b[0], low[1], b[1]]), np.array([b[0], high[1], b[1]]), np.array([a[0], high[0], a[1]])]
    m.quad(finish, *p, n, (at, min(low)))


def shell(house, look):
    """The pieces of a house with what is below each: (pieces, [(k, body)], roofs as they are drawn, edges)."""
    pieces = [Piece(r["shape"].buffer(0), r["plane"]) for r in house["roofs"]]
    every = list(enumerate(pieces))
    edges = [runs(p, k, every) for k, p in every]
    return pieces, edges


def bodies(pieces, edges, look):
    """What stands below each slope, and how far each roof reaches in under the one over it."""
    out, reach = [], [p.shape for p in pieces]
    for k, p in enumerate(pieces):
        if p.open:
            out.append(None)
            continue
        if p.steep < 0.07:
            out.append(p.shape)
            continue
        strips = [(LineString([a, b]).buffer(look["overhang"], cap_style="square", join_style="mitre"), what, who) for a, b, what, who in edges[k] if what in ("out", "up")]
        body = p.shape.difference(unary_union([s for s, _, _ in strips])) if strips else p.shape
        body = unary_union([q for q in rings(body.buffer(-0.02).buffer(0.02, join_style="mitre")) if q.area > 0.4])
        if body.is_empty: body = p.shape
        else:
            for s, what, who in strips:
                if what == "up" and who >= 0: reach[who] = reach[who].union(s.intersection(p.shape)).buffer(0)
        out.append(body)
    return out, reach


def faces(pieces, body, reach, look, soil):
    """Every wall, on the ground or on a roof: (faces along the axes, the slanting rest as (a, b, low, high, normal))."""
    lines, rest = {}, []
    for shape in reach: shapely.prepare(shape)
    stand = [(k, Piece(b, pieces[k].plane)) for k, b in enumerate(body) if b is not None and not b.is_empty]
    for k, own in stand:
        p = pieces[k]
        lift = look["parapet"] if p.steep < 0.07 and not look.get("eaves") else -0.04
        for poly in rings(own.shape):
            poly = shapely.geometry.polygon.orient(poly.simplify(0.02), 1.0)
            for ring in (poly.exterior, *poly.interiors):
                at = np.asarray(ring.coords)
                for a, b in zip(at, at[1:]):
                    long = np.linalg.norm(b - a)
                    if long < 0.04: continue
                    way = (b - a) / long
                    right = np.array([way[1], -way[0]])
                    n = max(1, round(long / 0.2))
                    t = (np.arange(n) + 0.5) / n
                    q = a + (b - a) * t[:, None] + right * 0.07
                    mine = p.y(q)
                    low = np.full(n, -1e9)
                    on = np.full(n, -1)
                    for j, other in stand:
                        if j == k: continue
                        m = shapely.contains_xy(other.shape, q[:, 0], q[:, 1])
                        if m.any():
                            h = np.where(m, other.y(q), -1e9)
                            on, low = np.where(h > low, j, on), np.maximum(low, h)
                    for j, shape in enumerate(reach):
                        if j == k or pieces[j].open: continue
                        m = shapely.contains_xy(shape, q[:, 0], q[:, 1]) & (pieces[j].y(q) < mine - STEP)
                        if m.any():
                            h = np.where(m, pieces[j].y(q), -1e9)
                            on, low = np.where(h > low, j, on), np.maximum(low, h)
                    none = low > mine - 0.02
                    key = np.where(none, -2, on)
                    cuts = [0] + [i for i in range(1, n) if key[i] != key[i - 1]] + [n]
                    for i, j in zip(cuts, cuts[1:]):
                        if key[i] == -2: continue
                        c, d = a + (b - a) * i / n, a + (b - a) * j / n
                        top = float(p.y(c)) + lift, float(p.y(d)) + lift
                        if key[i] >= 0:
                            q_ = pieces[key[i]]
                            foot = min(float(q_.y(c)) - 0.05, top[0] - 0.01), min(float(q_.y(d)) - 0.05, top[1] - 0.01)
                        else: foot = None, None
                        axis = 0 if abs(way[1]) < 0.02 else 1 if abs(way[0]) < 0.02 else None
                        if axis is None: rest.append((c, d, foot, top, right))
                        else:
                            side = (0 if right[1] > 0 else 2) if axis == 0 else (1 if right[0] > 0 else 3)
                            line = float(c[1 - axis] if axis == 0 else c[0])
                            u, v = float(c[axis]), float(d[axis])
                            row = (u, v, *foot, *top) if u < v else (v, u, foot[1], foot[0], top[1], top[0])
                            lines.setdefault((side, round(line / 0.08), foot[0] is None), []).append((line, row))
    out = []
    for (side, _, ground), rows in lines.items():
        rows.sort(key=lambda r: r[1][0])
        part = [rows[0]]
        for r in rows[1:]:
            if r[1][0] - part[-1][1][1] > 0.06 or (not ground and abs(r[1][2] - part[-1][1][3]) > 0.25):
                out.append((side, ground, part))
                part = []
            part.append(r)
        out.append((side, ground, part))
    made = []
    for side, ground, part in out:
        f = Face(side, float(np.mean([r[0] for r in part])), [r[1] for r in part])
        f.ground = ground
        made.append(f)
    return made, rest


def wall(m, finish, face, holes, skin_low=None):
    """A face with openings (from, to, low, high). Its layout tells the shader how far it is from the ground and from the eaves."""
    cuts = {v for r in face.rows for v in r[:2]} | {v for h in holes for v in h[:2]}
    cuts = [c for c in sorted(cuts) if face.a - 1e-6 <= c <= face.b + 1e-6]
    for a, b in zip(cuts, cuts[1:]):
        if b - a < 2e-3: continue
        lows, tops = (face.low(a + 1e-5), face.low(b - 1e-5)), (face.top(a + 1e-5), face.top(b - 1e-5))
        foot = face.foot if face.ground else min(lows)
        y = np.array(lows)

        def strip(lo, hi):
            if (hi - lo).max() < 1e-3: return
            c = [face.at(a, lo[0]), face.at(b, lo[1]), face.at(b, hi[1]), face.at(a, hi[0])]
            extra = [[max(v[1] - foot, 0) + 1, max(t - v[1], 0) + 1] for v, t in zip(c, (tops[0], tops[1], tops[1], tops[0]))]
            p = np.array(c)
            uv = np.c_[[a, b, b, a], p[:, 1] - foot, extra]
            m.add(finish, p, np.tile(face.out, (4, 1)), uv, [[0, 1, 2], [0, 2, 3]])

        for h in sorted((h for h in holes if h[0] <= a + 1e-6 and h[1] >= b - 1e-6), key=lambda h: h[2]):
            strip(y, np.maximum(y, h[2]))
            y = np.maximum(y, h[3])
        strip(y, np.maximum(y, np.array(tops)))


def reveal(m, finish, face, hole, deep):
    a, b, y0, y1 = hole
    way = face.at(1, 0) - face.at(0, 0)
    for p, q, n in (((a, y0), (a, y1), way), ((b, y0), (b, y1), -way), ((a, y0), (b, y0), np.array([0, 1, 0])), ((a, y1), (b, y1), np.array([0, -1, 0]))):
        m.quad(finish, face.at(*p), face.at(*q), face.at(*q, -deep), face.at(*p, -deep), n)


def pane(m, face, hole, deep, seed, lit, kind=0.0):
    a, b, y0, y1 = hole
    p = np.array([face.at(a, y0, -deep), face.at(b, y0, -deep), face.at(b, y1, -deep), face.at(a, y1, -deep)])
    # Its layout runs to the right as somebody outside sees it.
    u = [0, b - a, b - a, 0] if face.side in (0, 3) else [b - a, 0, 0, b - a]
    uv = np.c_[u, [0, 0, y1 - y0, y1 - y0], np.tile([b - a, y1 - y0, seed, float(lit), kind, 1.0], (4, 1))]
    m.add("glass", p, np.tile(face.out, (4, 1)), uv, [[0, 1, 2], [0, 2, 3]])


LIGHTS = {1: (1.0,), 2: (0.5, 0.5), 3: (0.24, 0.52, 0.24)}


def window(d, face, hole, f, style, rng, bars, whole=True, lights=1):
    """A window of one light, of two beside each other or of a wide one between two narrow ones."""
    a, b, y0, y1 = hole
    deep, t = style["deep"], 0.05
    reveal(d.base, f["trim"] if style["casing"] else f["wall"], face, hole, deep)
    front = -deep + 0.03
    seed, lit = rng.random(), rng.random() < 0.45
    at = a
    for k, share in enumerate(LIGHTS[lights]):
        u, v = at, at + (b - a) * share
        at = v
        if k: face.box(d.base, f["frame"], u - 0.045, u + 0.045, y0, y1, -deep, -0.01, sides=ends(face))
        pane(d.base, face, (u, v, y0, y1), deep, (seed + 0.013 * k) % 1.0, lit)
        for u0, u1, v0, v1 in ((u, u + t, y0, y1), (v - t, v, y0, y1), (u + t, v - t, y0, y0 + t), (u + t, v - t, y1 - t, y1)): face.bar(d.base, f["frame"], u0, u1, v0, v1, front)
        middle, wide = (u + v) / 2, v - u
        # The wide light in the middle does not open.
        still = lights == 3 and k == 1
        if (bars == "slide" and not still) or (bars in ("hung", "cross") and wide > 1.25 and not still): face.bar(d.base, f["frame"], middle - 0.035, middle + 0.035, y0 + t, y1 - t, front + 0.004)
        if bars == "hung" and not still: face.bar(d.base, f["frame"], u + t, v - t, (y0 + y1) / 2 - 0.022, (y0 + y1) / 2 + 0.022, front + 0.008)
        if bars == "plain" and wide > 1.7: face.bar(d.base, f["frame"], u + wide * 0.33 - 0.025, u + wide * 0.33 + 0.025, y0 + t, y1 - t, front + 0.004)
        if bars == "cross":
            # Small panes: thin bars across each light.
            halves = [(u, middle), (middle, v)] if wide > 1.25 and not still else [(u, v)]
            for u0, u1 in halves:
                n = max(2, round((u1 - u0) / 0.38))
                for i in range(1, n): face.bar(d.fine, f["frame"], u0 + (u1 - u0) * i / n - 0.011, u0 + (u1 - u0) * i / n + 0.011, y0 + t, y1 - t, front + 0.002)
                n = max(2, round((y1 - y0) / 0.42))
                for i in range(1, n): face.bar(d.fine, f["frame"], u0 + t, u1 - t, y0 + (y1 - y0) * i / n - 0.011, y0 + (y1 - y0) * i / n + 0.011, front + 0.002)
    w = style["casing"]
    if w:
        for u0, u1, v0, v1 in ((a - w, a, y0, y1), (b, b + w, y0, y1), (a - w - 0.02, b + w + 0.02, y1, y1 + w + 0.015)): face.box(d.base if whole else d.fine, f["trim"], u0, u1, v0, v1, 0, 0.024, sides=ends(face))
        face.box(d.base, f["trim"], a - w - 0.03, b + w + 0.03, y0 - 0.045, y0, 0, 0.06, sides=ends(face))
        face.box(d.fine, f["trim"], a - w, b + w, y0 - 0.13, y0 - 0.045, 0, 0.018, sides=ends(face))
    else: face.box(d.base, f["wall"] if style["deep"] > 0.12 else f["trim"], a - 0.04, b + 0.04, y0 - 0.05, y0, 0, 0.045, sides=ends(face))


def shutters(d, face, hole, finish, casing):
    """A pair that nobody has closed for years, each as wide as half the window, with its slats."""
    a, b, y0, y1 = hole
    wide = min(0.5, (b - a) / 2)
    for u in (a - casing - 0.02 - wide, b + casing + 0.02):
        face.box(d.base, finish, u, u + wide, y0 - 0.02, y1 + 0.02, 0.0, 0.035, sides=ends(face))
        for lo, hi in ((0.05, 0.47), (0.53, 0.95)):
            n = max(3, round((y1 - y0) * (hi - lo) / 0.09))
            for i in range(n):
                y = y0 + (y1 - y0) * (lo + (hi - lo) * (i + 0.5) / n)
                p = [face.at(u + 0.05, y - 0.02, 0.052), face.at(u + wide - 0.05, y - 0.02, 0.052), face.at(u + wide - 0.05, y + 0.025, 0.036), face.at(u + 0.05, y + 0.025, 0.036)]
                d.fine.quad(finish, *p, face.out + np.array([0, 0.35, 0]), (u, y))


def awning(d, face, hole, finish, out=0.8):
    """Cloth on a frame over a window: a slope, a hanging edge and two cheeks, seen from below too."""
    a, b, y0, y1 = hole
    a, b, top, low = a - 0.12, b + 0.12, y1 + 0.22, y1 - 0.42
    c = [face.at(a, top, 0.02), face.at(b, top, 0.02), face.at(b, low, out), face.at(a, low, out)]
    edge = [face.at(a, low - 0.16, out), face.at(b, low - 0.16, out)]
    n = face.out * (top - low) + np.array([0, out, 0])
    way = face.at(1, 0) - face.at(0, 0)
    for up in (1, -1):
        d.base.quad(finish, c[3], c[2], c[1], c[0], n * up, (a, 0))
        d.base.quad(finish, edge[0], edge[1], c[2], c[3], face.out * up, (a, 0))
        for p, q, e, side in ((c[0], c[3], face.at(a, low, 0.02), -way), (c[1], c[2], face.at(b, low, 0.02), way)): d.base.quad(finish, e, q, q, p, side * up, (0, 0))


def cover(d, look, points, normal, u, v):
    """Four corners of a small roof with the cover of the house."""
    tone = look["roof"] if look["pitched"] else look["flat"]
    extra = [0, 0, *np.sqrt(np.clip(tone[1], 0, 1)), COVERS[tone[0]]]
    p = np.array(points, float)
    d.base.add("roofing", p, np.tile(np.asarray(normal, float), (4, 1)), np.c_[[0, u, u, 0], [0, 0, v, v], np.tile(extra, (4, 1))], [[0, 1, 2], [0, 2, 3]])


def porch(d, face, t, wide, floor, f, look, kind, deep):
    """A small roof over a door on two posts. False where the wall is too low for it."""
    a, b = t - wide / 2, t + wide / 2
    over = face.least(max(a, face.a), min(b, face.b)) - 0.1
    heavy = look["kind"] == "spanish"
    post, thick = (0.32, f["wall"]) if heavy else (0.14, f["trim"])
    if kind == "gable" and over < floor + 3.35: kind = "shed"
    top = min(over, floor + (2.85 if kind == "shed" else 2.62))
    if top < floor + 2.3: return False
    low = max(top - 0.24 * deep, floor + 2.12) if kind == "shed" else top
    # Beams, and posts below them.
    face.box(d.base, thick, a, b, low - 0.24, low - 0.05, deep - post, deep - 0.02)
    for u0 in (a, b - post):
        face.box(d.base, thick, u0, u0 + post, floor - 0.02, low - 0.24, deep - post, deep, sides="xXzZ")
        if not heavy:
            for y0, y1 in ((floor - 0.02, floor + 0.16), (low - 0.33, low - 0.24)): face.box(d.fine, thick, u0 - 0.03, u0 + post + 0.03, y0, y1, deep - post - 0.03, deep + 0.03)
        face.box(d.base, thick, u0, u0 + post, low - 0.24, low - 0.05, 0.0, deep - post)
    e = 0.22                # how far it hangs over
    if kind == "slab":
        face.box(d.base, f["trim"], a - e, b + e, top - 0.05, top + 0.13, 0.0, deep + e)
        return True
    if kind == "shed":
        fall = (top - low) / deep
        c = [face.at(a - e, top + 0.02, 0.0), face.at(b + e, top + 0.02, 0.0), face.at(b + e, low - fall * e + 0.02, deep + e), face.at(a - e, low - fall * e + 0.02, deep + e)]
        n = face.out * fall + np.array([0, 1, 0])
        cover(d, look, c, n, wide + 2 * e, (deep + e) * math.hypot(1, fall))
        down = [p - np.array([0, 0.07, 0]) for p in c]
        d.base.quad(f["trim"], *down, -n, (0, 0))
        way = face.at(1, 0) - face.at(0, 0)
        for i, j, out in ((2, 3, face.out), (0, 3, -way), (1, 2, way)): d.base.quad(f["trim"], down[i] - np.array([0, 0.06, 0]), down[j] - np.array([0, 0.06, 0]), c[j], c[i], out, (0, 0))
        return True
    # A gable towards the street.
    high = 0.36 * (wide / 2 + e)
    way = face.at(1, 0) - face.at(0, 0)
    ridge = [face.at(t, top + high, 0.0), face.at(t, top + high, deep + e)]
    for u, side in ((a - e, -1), (b + e, 1)):
        n = way * side * 0.36 + np.array([0, 1, 0])
        foot = [face.at(u, top, 0.0), face.at(u, top, deep + e)]
        cover(d, look, [foot[0], foot[1], ridge[1], ridge[0]], n, deep + e, math.hypot(high, wide / 2 + e))
        drop = np.array([0, 0.12, 0])
        d.base.quad(f["trim"], foot[0] - drop, foot[1] - drop, ridge[1] - drop, ridge[0] - drop, -n, (0, 0))
        d.base.quad(f["trim"], foot[1] - drop, ridge[1] - drop, ridge[1] + drop * 0.1, foot[1] + drop * 0.1, face.out, (0, 0))
        d.base.quad(f["trim"], foot[0] - drop, foot[1] - drop, foot[1], foot[0], way * side, (0, 0))
    d.base.quad(f["wall"], face.at(a, top - 0.06, deep - 0.05), face.at(b, top - 0.06, deep - 0.05), face.at(t, top + high - 0.1, deep - 0.05), face.at(t, top + high - 0.1, deep - 0.05), face.out, (0, 0))
    return True


def bay(d, face, a, b, level, floor, f, style, look, rng, out=0.6):
    """A window that stands out of the wall from the ground up, glass on three sides, with a roof of its own. Returns its three walls and how high they are, or None if the wall is too low."""
    wide, tall, head, _, bars = style["front"]
    top = floor + head + 0.24
    if top + 0.3 > face.least(a, b): return None
    line = face.line + (out if face.side < 2 else -out)
    low = min(face.soil(a), face.soil(b)) - 0.45
    foot = min(face.soil(a), face.soil(b))
    lo, hi = sorted((face.line, line))
    parts = [Face(face.side, line, [(a, b, low, low, top, top)])] + [Face(s, at, [(lo, hi, low, low, top, top)]) for s, at in (((3, a), (1, b)) if face.side % 2 == 0 else ((2, a), (0, b)))]
    for k, one in enumerate(parts):
        one.ground, one.foot = True, foot
        inset = 0.16 if k == 0 else 0.13
        hole = (one.a + inset, one.b - inset, floor + head - max(tall, 1.35), floor + head)
        window(d, one, hole, f, {**style, "casing": 0.0, "deep": 0.05}, rng, bars, lights=3 if k == 0 else 1)
        wall(d.base, f["wall"], one, [hole])
    e = 0.14
    c = [face.at(a - e, top + 0.28, 0.0), face.at(b + e, top + 0.28, 0.0), face.at(b + e, top, out + e), face.at(a - e, top, out + e)]
    n = face.out * 0.28 + np.array([0, out, 0])
    cover(d, look, c, n, b - a + 2 * e, out + e)
    face.box(d.base, f["trim"], a - e, b + e, top - 0.13, top - 0.005, 0.0, out + e)
    way = face.at(1, 0) - face.at(0, 0)
    for u, side in ((a - e, -way), (b + e, way)): d.base.quad(f["trim"], face.at(u, top - 0.01, 0), face.at(u, top - 0.01, out + e), face.at(u, top, out + e), face.at(u, top + 0.28, 0), side, (0, 0))
    return parts, top


def ends(face):
    """The faces of a box on this wall that somebody can see: not its back."""
    return {0: "xXyYZ", 1: "zZyYX", 2: "xXyYz", 3: "zZyYx"}[face.side]


def door(d, face, hole, f, rng, floor, soil):
    a, b, y0, y1 = hole
    reveal(d.base, f["trim"], face, hole, 0.1)
    face.bar(d.base, f["door"], a, b, y0, y1, -0.07)
    w = 0.1
    for u0, u1, v0, v1 in ((a - w, a, y0, y1), (b, b + w, y0, y1), (a - w - 0.02, b + w + 0.02, y1, y1 + w + 0.02)): face.box(d.base, f["trim"], u0, u1, v0, v1, 0, 0.026, sides=ends(face))
    wide = b - a
    if rng.random() < 0.5:
        for u0, u1, v0, v1 in ((0.14, 0.46, 0.08, 0.44), (0.54, 0.86, 0.08, 0.44), (0.14, 0.46, 0.52, 0.93), (0.54, 0.86, 0.52, 0.93)): face.box(d.fine, f["door"], a + u0 * wide, a + u1 * wide, y0 + v0 * (y1 - y0), y0 + v1 * (y1 - y0), -0.07, -0.058, sides=ends(face))
    else:
        light = (a + 0.2 * wide, b - 0.2 * wide, y0 + 0.5 * (y1 - y0), y0 + 0.92 * (y1 - y0))
        pane(d.base, face, light, 0.062, rng.random(), False, 1.0)
        for i in range(3): face.box(d.fine, f["door"], a + 0.16 * wide, b - 0.16 * wide, y0 + (0.1 + 0.12 * i) * (y1 - y0), y0 + (0.19 + 0.12 * i) * (y1 - y0), -0.07, -0.058, sides=ends(face))
    face.box(d.fine, f["steel"], b - 0.1, b - 0.055, y0 + 0.92, y0 + 1.08, -0.07, -0.02)
    at, yaw = face.place(b + 0.32, y0 + 1.75, 0.0)
    yard.lantern(d.fine, at, yaw, f["black"], f["lamp"])


def garage(d, face, hole, f, rng):
    """A sectional door, or on a newer house one of flat bands with a row of lights."""
    a, b, y0, y1 = hole
    reveal(d.base, f["trim"], face, hole, 0.16)
    face.bar(d.base, f["garage"], a, b, y0, y1, -0.14)
    for u0, u1, v0, v1 in ((a - 0.12, a, y0, y1), (b, b + 0.12, y0, y1), (a - 0.14, b + 0.14, y1, y1 + 0.14)): face.box(d.base, f["trim"], u0, u1, v0, v1, 0, 0.026, sides=ends(face))
    rows, columns = 4, max(4, round((b - a) / 0.62))
    w, h = (b - a) / columns, (y1 - y0) / rows
    lights = rng.random() < 0.35
    for r in range(rows):
        if r: face.bar(d.base, f["dark"], a, b, y0 + r * h - 0.006, y0 + r * h + 0.006, -0.1385)
        for c in range(columns):
            hole_ = (a + c * w + 0.07, a + (c + 1) * w - 0.07, y0 + r * h + 0.09, y0 + (r + 1) * h - 0.09)
            if lights and r == rows - 1: pane(d.fine, face, hole_, 0.132, rng.random(), False, 1.0)
            else: face.box(d.fine, f["garage"], *hole_, -0.14, -0.126, sides=ends(face))


def steps(d, face, t, wide, floor, ground, f, deep=1.1):
    """A landing before a door and the steps down from it. Returns how far it comes out."""
    n = max(0, round((floor - ground) / 0.165) - 1)
    face.box(d.base, f["stone"], t - wide / 2, t + wide / 2, ground - 0.5, floor - 0.02, 0, deep, sides=ends(face))
    for i in range(n):
        y = floor - 0.02 - (i + 1) * (floor - ground) / (n + 1)
        face.box(d.base, f["stone"], t - wide / 2, t + wide / 2, ground - 0.5, y, deep + 0.3 * i, deep + 0.3 * (i + 1), sides=ends(face))
    return deep + 0.3 * n


def eaves(d, piece, edges, look, f, drawn):
    """Boards round a slope, a gutter below its low edge, tiles over its ridges."""
    flat = piece.steep < 0.07
    parapet = flat and not look.get("eaves")
    for a, b, what, who in edges:
        long = float(np.linalg.norm(b - a))
        if long < 0.05: continue
        way = (b - a) / long
        n = np.array([way[1], -way[0]])
        ya, yb = float(piece.y(a)), float(piece.y(b))
        if what in ("out", "up"):
            if parapet:
                # The wall goes on over the roof: its inner face, and a cap on it.
                h, w = look["parapet"], 0.2
                c, e = a - n * w, b - n * w
                upright(d.base, f["wall"], c, e, (ya - 0.05, yb - 0.05), (ya + h, yb + h), -n)
                cap = Polygon([a + n * 0.03 - way * 0.03, b + n * 0.03 + way * 0.03, e - n * 0.03 + way * 0.03, c - n * 0.03 - way * 0.03])
                sheet(d.base, f["trim"], cap, piece, h + 0.045)
                upright(d.base, f["trim"], a + n * 0.03, b + n * 0.03, (ya + h - 0.02, yb + h - 0.02), (ya + h + 0.045, yb + h + 0.045), n)
                upright(d.base, f["trim"], c - n * 0.03, e - n * 0.03, (ya + h - 0.02, yb + h - 0.02), (ya + h + 0.045, yb + h + 0.045), -n)
                continue
            upright(d.base, f["trim"], a, b, (ya - 0.17, yb - 0.17), (ya + 0.012, yb + 0.012), n)
            fall = -float(n @ piece.plane[:2]) / max(piece.steep, 1e-6)
            if fall > 0.9 and long > 1.2 and piece.steep >= 0.07:
                m = d.fine
                g0, g1 = a + n * 0.055, b + n * 0.055
                y = min(ya, yb) - 0.055
                m.box(f["trim"], ((g0[0] + g1[0]) / 2, y, (g0[1] + g1[1]) / 2), (long, 0.1, 0.11), math.atan2(-way[1], way[0]))
                if look["tails"] and what == "out":
                    # The ends of the rafters, as one sees them from the pavement.
                    count = int((long - 0.5) / 0.61)
                    for i in range(count + 1):
                        q = a + way * ((long - 0.61 * count) / 2 + 0.61 * i) - n * (look["overhang"] / 2 + 0.03)
                        m.box(f["trim"], (q[0], float(piece.y(q)) - 0.18, q[1]), (0.055, 0.1, look["overhang"] - 0.06), math.atan2(-way[1], way[0]), sides="xXyZz")
        elif what == "level" and who >= 0:
            other = drawn[who]
            gap = (ya - float(other.y(a)), yb - float(other.y(b)))
            if max(gap) > 0.02: upright(d.base, f["trim"], a, b, (min(ya, float(other.y(a))) - 0.02, min(yb, float(other.y(b))) - 0.02), (ya, yb), n)
            # A ridge or a hip: both fall away from the line.
            if who > 0 and piece.steep > 0.07 and other.steep > 0.07 and long > 0.8 and max(map(abs, gap)) < 0.12:
                mine, its = float(n @ piece.plane[:2]), float(-n @ other.plane[:2])
                if mine > 0.03 and its > 0.03 and drawn.index(piece) < who:
                    for q, side in ((piece, -n), (other, n)):
                        c = [a, b, b + side * 0.13, a + side * 0.13]
                        p = np.array([[v[0], float(q.y(v)) + 0.035, v[1]] for v in c])
                        cover = look["roof"]
                        extra = [0, 0, *np.sqrt(cover[1]), COVERS["felt"]]
                        d.base.add("roofing", p, np.tile([-q.plane[0], 1, -q.plane[1]], (4, 1)), np.c_[[0, long, long, 0], [0, 0, 0.13, 0.13], np.tile(extra, (4, 1))], [[0, 1, 2], [0, 2, 3]])


def draw(d, house, soil, look):
    """One house into `d`, a Drawn. Returns {"doors": [[x, z, out x, out z, wide, y]], "gates": the same, "outline": rings, "floor": y, "walls": [[ax, az, bx, bz, top]], "bay": its corners, if there is one} in the place."""
    look = {**LOOK, **look}
    style = KINDS[look["kind"]]
    rng = np.random.default_rng(zlib.crc32(str(look["seed"]).encode()))
    seed = float(rng.random())
    c, s = math.cos(house["yaw"]), math.sin(house["yaw"])
    turn, at = np.array([[c, -s], [s, c]]), np.asarray(house["at"], float)
    place = lambda p: np.asarray(p, float) @ turn.T + at
    own = lambda p: (np.asarray(p, float) - at) @ turn
    ground = lambda p: soil(*np.moveaxis(place(np.atleast_2d(p)), -1, 0))
    keep = d
    d = Drawn()
    f = {k: keep.paint(v, seed=0.5) for k, v in SURE.items()}
    f.update(wall=keep.paint(look["wall"], look["skin"], seed), trim=keep.paint(look["trim"]), door=keep.paint(look["door"]), garage=keep.paint(look["garage"]), frame=keep.paint(look["frame"]))
    look["tails"] = look["kind"] in ("bungalow", "cottage", "spanish") and look["overhang"] > 0.28
    if look["base"]: f["base"] = keep.paint(look["base"][1], look["base"][0], seed)
    if look["skirt"]: f["skirt"] = keep.paint(look["skirt"][1], look["skirt"][0], seed)
    if look["shutters"]: f["shutters"] = keep.paint(look["shutters"])
    if look["cloth"]: f["cloth"] = keep.paint(look["cloth"])
    pieces, edges = shell(house, look)
    look["pitched"] = any(p.steep >= 0.07 for p in pieces)
    whole = unary_union([p.shape for p in pieces])
    # A low flat piece that leans on the house and is open on most sides is a porch or the cover of a patio.
    for k, p in enumerate(pieces):
        long = {w: sum(float(np.linalg.norm(b - a)) for a, b, what, _ in edges[k] if what == w) for w in ("out", "up", "down", "level")}
        q = np.asarray(p.shape.representative_point().coords[0])
        over = float(p.y(q)) - float(ground(q)[0])
        p.open = p.steep < 0.25 and over < 3.3 and 4 < p.shape.area < 45 and long["down"] > 0.22 * sum(long.values()) and long["out"] > 0.4 * sum(long.values()) and len(pieces) > 1
    body, reach = bodies(pieces, edges, look)
    # The floor: over the ground along the front, or over the highest ground if the hill is behind.
    # Two slopes that share a hip may lie a hair apart.
    outer = unary_union([b for b in body if b is not None]).buffer(0.05, join_style="mitre").buffer(-0.05, join_style="mitre").simplify(0.04)
    shapely.prepare(outer)
    if outer.is_empty: return None
    rim = np.asarray(outer.convex_hull.exterior.segmentize(1.0).coords)
    n = np.array(OUT[look["front"]])[[0, 2]]
    far = (rim @ n)
    base = float(np.median(ground(rim[far > far.max() - 1.5] + n * 0.4)))
    floor = base + style["floor"]
    # Covers.
    for k, p in enumerate(pieces):
        cover = look["flat"] if p.steep < 0.07 else look["roof"]
        if "tones" in look and look["tones"][k] is not None: cover = (cover[0], look["tones"][k])
        extra = [*np.sqrt(np.clip(cover[1], 0, 1)), COVERS[cover[0]]]
        sheet(d.base, "roofing", reach[k], p, 0.0, more=extra)
        if p.steep >= 0.07 or look.get("eaves") or p.open: sheet(d.base, f["trim"], p.shape if p.open else p.shape.difference(body[k].buffer(-0.02)), p, -0.13, up=-1.0)
        if p.open: posts(d, p, edges[k], f, ground, look, rng)
        eaves(d, p, edges[k], {**look, "eaves": True} if p.open else look, f, pieces)
    made, rest = faces(pieces, body, reach, look, ground)
    told = {"doors": [], "gates": [], "walls": [], "floor": floor}
    for face in made:
        if not face.ground: continue
        ts = np.linspace(face.a, face.b, 5)
        out = np.array(face.out)[[0, 2]]
        feet = ground(np.array([face.at(t, 0)[[0, 2]] for t in ts]) + out * 0.15)
        face.soil = lambda t, ts=ts, feet=feet: float(np.interp(t, ts, feet))
        low = float(feet.min()) - 0.45
        face.rows = [(r[0], r[1], low, low, r[4], r[5]) for r in face.rows]
        face.foot = float(feet.min())
        q = place(np.array([face.at(face.a, 0)[[0, 2]], face.at(face.b, 0)[[0, 2]]]))
        told["walls"].append([*q[0], *q[1], face.top((face.a + face.b) / 2)])
    openings(d, made, outer, look, style, f, rng, floor, ground, own, place, told)
    # A bay stands on the ground like the rest of the house. It reaches a little into it here, so that both are one.
    whole = outer if "bay" not in told else unary_union([outer, Polygon(own(told["bay"])).buffer(0.08, join_style="mitre").intersection(outer.buffer(0.08)).union(Polygon(own(told["bay"])))])
    # What stands in its court lies within its outline, and a town has no wall for it.
    around = [Polygon(q.exterior) for q in rings(whole)]
    told["outline"] = [place(np.asarray(q.exterior.coords)).tolist() for q in around if not any(o is not q and o.contains(q) for o in around)]
    for a, b, foot, top, n_ in rest:
        if foot[0] is None:
            y = float(ground((a + b) / 2)[0]) - 0.4
            foot = (y, y)
        upright(d.base, f["wall"], a, b, foot, top, n_)
    # What sticks out of the roof.
    for x, z, w, l, top in look["stacks"]:
        under = max((float(p.y((x, z))) for p in pieces if p.shape.buffer(0.2).contains(Point(x, z))), default=None)
        if under is None: continue
        skin = f["wall"] if rng.random() < 0.5 else keep.paint(SURE["brick"], "brick", seed)
        # One at an outer wall comes up from the ground, one inside the house out of the roof.
        foot = float(ground((x, z))[0]) - 0.4 if outer.boundary.distance(Point(x, z)) < 0.35 + min(w, l) / 2 or not outer.contains(Point(x, z)) else under - 0.6
        d.base.box(skin, (x, (foot + top) / 2, z), (w, top - foot, l), sides="xXzZ")
        d.base.box(f["stone"], (x, top + 0.03, z), (w + 0.1, 0.08, l + 0.1))
        d.fine.box(f["clay"], (x, top + 0.18, z), (0.24, 0.24, 0.24))
    pipes(d, pieces, f, rng)
    # Into the place.
    full = np.array([[turn[0, 0], 0, turn[0, 1]], [0, 1, 0], [turn[1, 0], 0, turn[1, 1]]])
    offset = np.array([at[0], 0, at[1]])
    for mine, all_ in ((d.base, keep.base), (d.fine, keep.fine)):
        for finish, rows in mine.parts.items(): all_.parts.setdefault(finish, []).extend((p @ full.T + offset, n_ @ full.T, uv, t) for p, n_, uv, t in rows)
    keep.paints.update(d.paints)
    return told


def posts(d, piece, edges, f, ground, look, rng):
    """A roof on posts, with a floor below."""
    ring = piece.shape.buffer(-0.18, join_style="mitre")
    if ring.is_empty: return
    y0 = float(np.max(ground(np.asarray(rings(piece.shape)[0].exterior.coords)))) + 0.05
    d.base.area(f["stone"], np.asarray(rings(piece.shape.buffer(-0.05, join_style="mitre"))[0].exterior.coords)[:-1], lambda p: np.full(len(p), y0))
    done = []
    for a, b, what, _ in edges:
        if what not in ("out", "up"): continue
        way = (b - a) / max(np.linalg.norm(b - a), 1e-6)
        n = np.array([way[1], -way[0]])
        long = float(np.linalg.norm(b - a))
        upright(d.base, f["stone"], a - n * 0.05, b - n * 0.05, (y0 - 0.6, y0 - 0.6), (y0, y0), n)
        count = max(1, round(long / 2.8))
        for i in range(count + 1):
            q = a + way * (0.18 + (long - 0.36) * i / count) - n * 0.18
            if long < 0.8 or any(np.hypot(*(q - o)) < 0.9 for o in done): continue
            done.append(q)
            top = float(piece.y(q)) - 0.13
            d.base.box(f["trim"], (q[0], (y0 + top) / 2, q[1]), (0.13, top - y0, 0.13), sides="xXzZ")
        q = (a + b) / 2 - n * 0.18
        if long > 1: d.base.box(f["trim"], (q[0], float(piece.y(q)) - 0.23, q[1]), (long - 0.2, 0.2, 0.09), math.atan2(-way[1], way[0]))


def pipes(d, pieces, f, rng):
    """Vents of the plumbing and of the attic, where nobody measured them: two or three on the larger slopes."""
    for p in sorted(pieces, key=lambda p: -p.shape.area)[:3]:
        if p.shape.area < 14 or p.open: continue
        inside = p.shape.buffer(-1.0)
        if inside.is_empty: continue
        x0, z0, x1, z1 = inside.bounds
        q = np.array([rng.uniform(x0, x1), rng.uniform(z0, z1)])
        if not inside.contains(Point(q)): continue
        y = float(p.y(q))
        if rng.random() < 0.6: d.fine.tube(f["steel"], [(q[0], y - 0.05, q[1]), (q[0], y + 0.38, q[1])], 0.045, 8, ends=True)
        else: d.fine.box(f["steel"], (q[0], y + 0.1, q[1]), (0.34, 0.24, 0.34))


def plainly(w, wide, tall, every, storey, look, style, busy, rng):
    """The windows of a wall that no street sees: (middle, breadth, height, lights). Newer houses have fewer and larger ones, and no wall is evenly full."""
    long = w.b - w.a
    count = max(1, int((long - 0.6) // every)) if long > wide + 0.7 else int(long > 1.5)
    out = []
    for i in range(count):
        t = w.a + long * (i + 0.5) / count + rng.uniform(-0.25, 0.25) * (count > 1)
        span, h = min(wide * rng.choice([0.6, 0.8, 1.0, 1.0]), long - 0.5), tall * rng.choice([0.6, 1.0, 1.0])
        if rng.random() >= 0.1: out.append((t, span, h, 1))
    return out


def facing(w, wide, tall, every, storey, look, style, busy, rng):
    """Those of a front: between doors and corners as many as fit, in groups, the widest one in the widest place, and upstairs smaller ones in an even row."""
    edges = sorted([(w.a - 1, w.a + 0.42), (w.b - 0.42, w.b + 1), *busy])
    free = [(a[1], b[0]) for a, b in zip(edges, edges[1:]) if b[0] - a[1] > 0.75]
    out = []
    most = max((b - a for a, b in free), default=0)
    for a, b in free:
        long = b - a
        if long == most and storey == 0 and long > 2.1:
            # The living room.
            span = min(long - 0.3, wide * 1.7, 3.1)
            rest = long - span
            if rest > 2.4:
                left = rng.random() < 0.5
                t = a + span / 2 + 0.25 if left else b - span / 2 - 0.25
                out.append((t, span, tall, 3))
                a, b = (t + span / 2 + 0.55, b) if left else (a, t - span / 2 - 0.55)
                long = b - a
            else:
                out.append(((a + b) / 2, span, tall, 3))
                continue
        one = min(wide * (1.0 if storey == 0 else 0.85), long)
        n = max(1, int((long + 0.95) // (one + 0.95)))
        for i in range(n):
            pair = one > 1.25
            out.append((a + long * (i + 0.5) / n, one, tall if storey == 0 else tall * 0.92, 2 if pair else 1))
    return out


def skirt(d, w, holes, f, floor):
    """What hides the piers: from below the ground to a hand below the floor, and a strip over it. Only a gate goes through it."""
    gates = sorted((h[0] - 0.05, h[1] + 0.05) for h in holes if h[2] < floor - 0.2)
    for u0, u1 in zip([w.a] + [g[1] for g in gates], [g[0] for g in gates] + [w.b]):
        if u1 - u0 < 0.1: continue
        w.box(d.base, f["skirt"], u0, u1, w.foot - 0.45, floor - 0.1, 0.0, 0.03, sides=ends(w))
        w.box(d.fine, f["trim"], u0, u1, floor - 0.1, floor - 0.04, 0.0, 0.045, sides=ends(w))


def openings(d, made, outer, look, style, f, rng, floor, ground, own, place, told):
    """Doors, gates and windows into the walls, and what hangs on them."""
    grounds = [w for w in made if w.ground]
    long = lambda w: w.b - w.a
    fronts = sorted((w for w in grounds if w.side == look["front"] and long(w) > 1.4), key=lambda w: -(w.out[[0, 2]] @ np.array([w.line, w.line])) - long(w) * 0.2)
    holes = {id(w): [] for w in made}
    busy = {id(w): [] for w in made}
    free = lambda w, a, b: a > w.a + 0.12 and b < w.b - 0.12 and not any(a < v and b > u for u, v in busy[id(w)])

    def nearest(spot, some, wide):
        """The wall and the place on it that are nearest to somewhere."""
        p = own(spot)
        best = None
        for w in some:
            if long(w) < wide + 0.4: continue
            t = float(np.clip(p[0] if w.side % 2 == 0 else p[1], w.a + wide / 2 + 0.2, w.b - wide / 2 - 0.2))
            far = float(np.linalg.norm(w.at(t, 0)[[0, 2]] - p))
            if best is None or far < best[0]: best = (far, w, t)
        return best

    if look["garage_at"] is not None:
        two = nearest(look["garage_at"], grounds, 2.7)
        if two:
            _, w, t = two
            wide = 4.9 if long(w) > 5.7 else min(2.9, long(w) - 0.5)
            t = float(np.clip(t, w.a + wide / 2 + 0.25, w.b - wide / 2 - 0.25))
            y0 = max(w.soil(t - wide / 2), w.soil(t + wide / 2)) + 0.02
            high = min(2.15, w.least(t - wide / 2, t + wide / 2) - y0 - 0.3)
            if high > 1.75:
                hole = (t - wide / 2, t + wide / 2, y0, y0 + high)
                garage(d, w, hole, f, rng)
                holes[id(w)].append(hole), busy[id(w)].append((hole[0] - 0.3, hole[1] + 0.3))
                told["gates"].append([*place(w.at(t, 0)[[0, 2]]).tolist(), *(place(w.out[[0, 2]]) - place((0, 0))).tolist(), wide, y0])
                for e in (hole[0] - 0.3,):
                    if e > w.a + 0.2 and rng.random() < 0.6:
                        at, yaw = w.place(e, y0 + 1.95)
                        yard.lantern(d.fine, at, yaw, f["black"], f["lamp"])
    if look["kind"] != "shed" or look["garage_at"] is None:
        spot = look["walk_at"] if look["walk_at"] is not None else (place(fronts[0].at((fronts[0].a + fronts[0].b) / 2 + rng.uniform(-0.2, 0.2) * long(fronts[0]), 0)[[0, 2]]) if fronts else None)
        some = [w for w in fronts if w.least(w.a, w.b) > floor + 2.2] or [w for w in grounds if w.least(w.a, w.b) > floor + 2.2]
        got = nearest(spot, some, 1.0) if spot is not None else None
        if got:
            _, w, t = got
            for shift in (0, 0.8, -0.8, 1.6, -1.6, 2.4, -2.4, 3.2, -3.2):
                hole = (t + shift - 0.47, t + shift + 0.47, floor, floor + 2.08)
                if free(w, hole[0] - 0.15, hole[1] + 0.15): break
            else: hole = None
            if hole:
                door(d, w, hole, f, rng, floor, ground)
                middle_, wide, deep = (hole[0] + hole[1]) / 2, 1.7, 1.1
                side = 0.6
                if look["porch"]:
                    reach = min(1.75, look["room"] - 1.6)
                    broad = 2.5 if look["porch"] != "shed" else float(rng.choice([2.6, 3.2, 4.2]))
                    broad = min(broad, 2 * min(middle_ - w.a, w.b - middle_) + 0.3)
                    if reach > 0.9 and broad > 1.9 and not outer.contains(Point(w.at(middle_, 0, reach)[[0, 2]])) and porch(d, w, middle_, broad, floor, f, look, look["porch"], reach): wide, deep, side = broad, reach + 0.1, 0.6
                holes[id(w)].append(hole), busy[id(w)].append((hole[0] - side, hole[1] + side))
                out = steps(d, w, middle_, wide, floor, w.soil(middle_), f, deep)
                told["doors"].append([*place(w.at((hole[0] + hole[1]) / 2, 0, out)[[0, 2]]).tolist(), *(place(w.out[[0, 2]]) - place((0, 0))).tolist(), 1.7, w.soil((hole[0] + hole[1]) / 2)])
    looks_on = {look["front"], *look["seen"]}
    for w in made:
        out = np.array(w.out)[[0, 2]]
        front = w.side in looks_on
        wide, tall, head, every, bars = style["front" if front else "side"]
        if long(w) < 1.3 or long(w) * (w.least(w.a, w.b) - (w.foot if w.ground else w.low(w.a))) < 2.0:
            if look["skirt"] and w.ground: skirt(d, w, holes[id(w)], f, floor)
            wall(d.base, f["wall"], w, holes[id(w)])
            continue
        level = floor
        storeys = 0
        top = w.least(w.a + 0.2, w.b - 0.2)
        while level + LEAST < top + (0.0 if storeys else 0.1) and storeys < 6:
            sill = level + head - tall
            if sill > (w.low(w.a) + 0.25 if not w.ground else -1e9):
                for t, span, h, lights in (facing if front else plainly)(w, wide, tall, every, storeys, look, style, busy[id(w)] if storeys == 0 and w.ground else [], rng):
                    high = min(level + head, w.least(t - span / 2, t + span / 2) - 0.22)
                    hole = (t - span / 2, t + span / 2, high - h, high)
                    if high - h < level + 0.2 or (w.ground and high - h < max(w.soil(hole[0]), w.soil(hole[1])) + 0.3): continue
                    q = w.at(t, 0)[[0, 2]] + out * 0.8
                    if outer.contains(Point(q)): continue
                    if storeys == 0 and w.ground and not free(w, hole[0] - 0.1, hole[1] + 0.1): continue
                    if any(hole[0] - 0.1 < v[1] and hole[1] + 0.1 > v[0] and hole[2] < v[3] + 0.1 and hole[3] > v[2] - 0.1 for v in holes[id(w)]): continue
                    if front and look["bay"] and storeys == 0 and w.ground and w.side == look["front"] and span > 1.9 and long(w) > 4.5 and look["room"] > 2.5 and "bay" not in told and (stands := bay(d, w, hole[0] - 0.05, hole[1] + 0.05, level, floor, f, style, look, rng)):
                        ends_ = [[one.at(v, 0)[[0, 2]] for v in (one.a, one.b)] for one in stands[0]]
                        told["walls"] += [[*place(p), *place(q), stands[1]] for p, q in ends_]
                        told["bay"] = place(np.asarray(Polygon(np.concatenate(ends_)).convex_hull.exterior.coords)[:-1]).tolist()
                        busy[id(w)].append((hole[0] - 0.3, hole[1] + 0.3))
                        continue
                    window(d, w, hole, f, style, rng, bars, whole=front, lights=lights)
                    holes[id(w)].append(hole)
                    if not front: continue
                    room = min(hole[0] - w.a, w.b - hole[1], *(abs(e - m) for m, e in ((hole[0], v[1]) for v in holes[id(w)][:-1] if v[1] <= hole[0])), *(abs(v[0] - hole[1]) for v in holes[id(w)][:-1] if v[0] >= hole[1]))
                    if look["shutters"] and lights < 3 and span < 1.7 and room > 0.72: shutters(d, w, hole, f["shutters"], style["casing"])
                    elif look["cloth"] and high + 0.3 < w.least(hole[0], hole[1]) and rng.random() < 0.6: awning(d, w, hole, f["cloth"])
            level += STOREY
            storeys += 1
        if front and w.ground:
            gaps = sorted((h[0] - 0.13, h[1] + 0.13) for h in holes[id(w)] if h[2] < floor + 0.3)
            ends_ = [w.a] + [v for g in gaps for v in g] + [w.b]
            if look["base"]:
                # Brick or boards up to the sills, with a course on it.
                y1 = floor + look["base"][2]
                y1 = min([y1] + [h[2] - 0.14 for h in holes[id(w)] if h[2] >= floor + 0.3])
                for u0, u1 in zip(ends_[::2], ends_[1::2]):
                    if u1 - u0 < 0.1: continue
                    w.box(d.base, f["base"], u0, u1, w.foot - 0.45, y1, 0.0, 0.05, sides=ends(w))
                    w.box(d.base, f["stone"], u0, u1, y1, y1 + 0.05, 0.0, 0.075, sides=ends(w))
            if storeys > 1 and look["kind"] in ("spanish", "flats", "bungalow"): w.box(d.base, f["trim"], w.a, w.b, floor + STOREY - 0.12, floor + STOREY + 0.06, 0.0, 0.045, sides=ends(w))
        if look["skirt"] and w.ground: skirt(d, w, holes[id(w)], f, floor)
        wall(d.base, f["wall"], w, holes[id(w)])
        middle = [r for r in zip(w.rows, w.rows[1:]) if r[0][5] > r[0][4] + 0.2 and r[1][4] > r[1][5] + 0.2]
        if style["vents"] and middle:
            t = middle[0][0][1]
            y = w.top(t) - 0.75
            if not any(h[0] - 0.3 < t < h[1] + 0.3 and h[3] > y - 0.35 for h in holes[id(w)]):
                spot, yaw = w.place(t, y)
                yard.gable_vent(d.fine, spot, yaw, 0.46, 0.36, f["trim"], f["dark"])
        if w.ground and long(w) > 2.5:
            # Rain comes down at a corner, below a level eave.
            level_ = abs(w.top(w.a + 0.1) - w.top(w.b - 0.1)) < 0.1 and look["overhang"] > 0
            if level_ and rng.random() < 0.75:
                e = w.a + 0.12 if rng.random() < 0.5 else w.b - 0.12
                y = w.soil(e)
                spot, yaw = w.place(e, y)
                yard.downspout(d.fine, spot, w.top(e) - y - 0.05, yaw, f["trim"], reach=look["overhang"] if made else 0.1)
            if not front and w.side == (look["front"] + 1) % 4 and "meter" not in told and long(w) > 4:
                for e in (w.a + 0.9, w.b - 0.9, w.a + 1.8):
                    if any(h[0] - 0.4 < e < h[1] + 0.4 for h in holes[id(w)]): continue
                    spot, yaw = w.place(e, w.soil(e) + 1.35)
                    yard.meter(d.fine, spot, yaw, f["steel"], f["dark"], up=max(0.3, w.top(e) - w.soil(e) - 1.8))
                    told["meter"] = True
                    break


def lacking(walls, outlines, by=0.3, least=0.15):
    """What of these walls a town does not have which knows these outlines: `drawn` in tools/streets makes walls of them, and nothing should be told twice. What of a wall runs along such an outline, up to
    `by` metres beside it, is the town's, and what is inside stands behind it. The rest of it stays, if it is longer than `least`."""
    if not len(outlines): return list(walls)
    solid = [Polygon(r).buffer(by) for r in outlines]
    tree, out = shapely.STRtree(solid), []
    for one in walls:
        line = LineString([one[:2], one[2:4]])
        near = tree.query(line, predicate="intersects")
        if not len(near):
            out.append(one)
            continue
        left = line.difference(unary_union([solid[k] for k in near]))
        out += [[*p.coords[0], *p.coords[-1], *one[4:]] for p in getattr(left, "geoms", [left]) if p.length > least]
    return out


def paints(drawn, side=32):
    """The colours of many Drawn as one palette, and its picture as an array of side x side x 3, 0 to 255."""
    palette = sorted({c for d in drawn for c in d.colours()})
    if len(palette) > side * side: raise ValueError("%d paints are too many for a picture of %d" % (len(palette), side))
    c = np.zeros((side * side, 3))
    c[:len(palette)] = palette
    srgb = np.where(c <= 0.0031308, c * 12.92, 1.055 * np.maximum(c, 1e-9) ** (1 / 2.4) - 0.055)
    return palette, (srgb * 255 + 0.5).astype("u1").reshape(side, side, 3)
