"""The front of a town house that stands in a row, wall to wall with its neighbours, as triangles: storeys, windows set into the
wall, bays that hang over the pavement, cornices, a parapet, an iron fire escape, a porch, a shop front.

    from tools.houses import terrace
    marks = terrace.build(mesh, plan, at=(x, y, z), along=(1, 0))     # mesh: tools/kerbside/mesh.py

``plain.py`` draws houses that stand alone under a roof with eaves. This draws the house of an American or European inner town
of about 1900, of which one sees the front and little else. ``at`` is the foot of the front's left end as seen from the street,
on the floor of the ground storey; ``along`` is where its right end lies from there, as (x, z). The street is to the left of
``along`` turned a quarter... put simply: stand in the street, look at the house, and ``along`` points to your right.

``plan``, in metres:

  width      of the front
  depth      of the house behind it, for its sides, back and roof. 0 draws the front alone
  floors     [height of each storey], the ground storey first
  foot       how far the wall goes on below the ground storey's floor, for a street that falls: 0.6
  thick      of the front wall, 0.3. Openings show that much reveal, and rooms behind see the wall's inside
  ground     [opening, ...] of the ground storey. Each {"kind": "door" | "window" | "shop" | "garage" | "gap", "at": middle along the
             front, "wide", "low", "high"} and for a window "panes" across and "transom" (height of a row of small lights on top).
             A "gap" is left open for a room that is modelled on its own
  porch      {"at", "wide", "deep", "high", "gable"}: two posts and a small roof before a door, or none
  band       {"high": 0.35, "out": 0.3, "rail": 0.0}: the cornice over the ground storey, and a railing on it if `rail` is its height
  bays       [{"at": middle, "wide": 2.6, "face": 1.3, "deep": 0.6, "from": 1, "to": 3, "roof": "cone" | "flat", "rise": 1.2}]: a bay
             with three sides, on storeys `from` to `to` (0 is the ground storey), with a window in each side on each storey
  windows    [{"at": middle, "wide": 0.9, "floors": [1, 2, 3]}]: windows in the flat wall
  window     {"sill": 0.75, "head": 2.5, "side": 0.5}: where every upper window begins and ends above its floor, and how wide those in
             the slanting sides of a bay are
  open       [[storey, from, to]]: the wall of an upper storey is left open between two places along the front, for a room modelled on its own
  cornice    {"high": 0.4, "out": 0.35}: under the roof
  parapet    [[share of the width, metres above the roof], ...]: its outline from left to right, such as a stepped gable. Or none
  escape     {"at": middle, "wide": 2.2, "deep": 0.9, "floors": [1, 2, 3], "drop": true}: balconies of iron with ladders between
  seed       which windows are curtained and which are lit
  detail     "far" for a house that nobody stands before: windows without depth, rails and ladders of fewer bars
  shaded     true for a far house that tells a shader as much of its walls and glass as a near one does (see below)
  reveal     how far a window stands back in the flat wall, 0.2
  brackets   metres between the blocks under the top cornice, 0.55, or 0 for none
  fittings   [{"kind": "pipe" | "meter" | "standpipe" | "plate", "at": place along the front}]: a rain pipe from the roof down,
             a gas meter at the foot, a fire brigade's inlet with two mouths, a brass plate of bells beside a door

A ground opening may also say "recess" (a door that stands so far back in an alcove with a step), "awning" ({"out": 1.1,
"drop": 0.6}: cloth over a shop on its arms) and, for a garage, "panels" across each of its four sections.

A house that is not "far", or is `shaded`, tells a shader more of each point (kerbside/mesh.py has where it goes). On `wall`, beside its metres
along the face and up: how high it is over the wall's foot, and how far below the ledge that sheds water on it, a sill, a
course, a cornice, each plus 1, so that 0 says nothing is known. Its glass is one finish, `window`, a quad a window: metres
across and up in it, its size, and as a colour a seed, whether a lamp burns behind it, and its kind (0 a sash, 0.5 a shop
or a parlour, 1 the glass of a door). architecture/painted.gdshader and architecture/sash.gdshader of the addon read both.

Finishes are names: wall, wall.side, wall.inside, trim, band, window.frame, door, shop.frame, roof.bay, roof.flat, iron, garage,
awning, pipe, step; a far house has window.pane, window.lit, window.curtain and door.glass, a near one `window`. ``marks`` says where things came to lie, in the mesh's metres:
"door" (middle of its sill), "porch" (the board over it, for a name), "windows" ([[x, y, z, wide, tall, lit], ...]),
"garages" ([[x, y, z, wide], ...]: the middle of each garage's sill, for a lowered kerb).
"""

import math
import random

import numpy as np

WINDOW = dict(sill=0.75, head=2.5, side=0.5)
UP = np.array([0.0, 1.0, 0.0])


class Face:
    """A flat piece of front: ``p(u, y, o)`` is u metres along it, y up, o out of it towards the street."""

    far = False
    told = True         # walls say where their ledges are, and glass is one quad a window
    foot = 0.0          # how far the wall goes on below y = 0

    def __init__(self, at, along, length=None):
        self.at = np.asarray(at, float)
        a = np.array([along[0], 0.0, along[1]], float)
        self.length = float(np.linalg.norm(a)) if length is None else length
        self.a = a / np.linalg.norm(a)
        self.n = np.cross(self.a, UP)          # stand in the street, the house before you, `a` to your right: this points at you
        self.yaw = math.atan2(-self.a[2], self.a[0])

    def p(self, u, y, o=0.0):
        return self.at + self.a * u + UP * y + self.n * o

    def face(self, u0, o0, u1, o1):
        """Another face that runs from (u0, o0) to (u1, o1) in this one's plan."""
        a = self.p(u0, 0, o0)
        b = self.p(u1, 0, o1)
        g = Face(a, ((b - a)[0], (b - a)[2]))
        g.far, g.foot, g.told = self.far, self.foot, self.told
        return g

    def quad(self, m, finish, u0, u1, y0, y1, o=0.0, back=False, top=None):
        """``top``: the ledge over this piece, from which rain runs down it."""
        if u1 - u0 < 1e-4 or y1 - y0 < 1e-4: return
        extra = None
        if top is not None and self.told:
            low, high = [y0 + self.foot + 1, top - y0 + 1], [y1 + self.foot + 1, top - y1 + 1]
            extra = [low, low, high, high]
        m.quad(finish, self.p(u0, y0, o), self.p(u1, y0, o), self.p(u1, y1, o), self.p(u0, y1, o), -self.n if back else self.n, at=(u0, y0), extra=extra)

    def glass(self, m, u0, u1, y0, y1, o, seed, lit, kind=0.0):
        """One window for a shader: metres in it, its size, and seed, lamp and kind as a colour."""
        m.quad("window", self.p(u0, y0, o), self.p(u1, y0, o), self.p(u1, y1, o), self.p(u0, y1, o), self.n, step=1e6, extra=[u1 - u0, y1 - y0, seed, float(lit), kind, 1.0])

    def box(self, m, finish, u0, u1, y0, y1, o0, o1, sides="xXyYzZ"):
        if min(u1 - u0, y1 - y0, abs(o1 - o0)) < 1e-4: return
        m.box(finish, self.p((u0 + u1) / 2, (y0 + y1) / 2, (o0 + o1) / 2), (u1 - u0, y1 - y0, abs(o1 - o0)), yaw=self.yaw, sides=sides)

    def bar(self, m, finish, a, b, r, k=5):
        m.tube(finish, [self.p(*a), self.p(*b)], r, k=min(k, 3) if self.far else k)


def panel(m, f, finish, u0, u1, y0, y1, holes=(), o=0.0, back=False):
    """A wall with holes [(u0, u1, y0, y1), ...], cut along their edges."""
    us = sorted({u0, u1} | {min(max(v, u0), u1) for h in holes for v in h[:2]})
    ys = sorted({y0, y1} | {min(max(v, y0), y1) for h in holes for v in h[2:4]})
    for i in range(len(us) - 1):
        run = None
        for j in range(len(ys) - 1):
            cu, cy = (us[i] + us[i + 1]) / 2, (ys[j] + ys[j + 1]) / 2
            if any(h[0] < cu < h[1] and h[2] < cy < h[3] for h in holes):
                if run is not None: f.quad(m, finish, us[i], us[i + 1], run, ys[j], o, back, top=None if back else ys[j])
                run = None
            elif run is None: run = ys[j]
        if run is not None: f.quad(m, finish, us[i], us[i + 1], run, y1, o, back, top=None if back else y1)


def reveal(m, f, finish, hole, thick, o=0.0):
    """The four faces of an opening through a wall."""
    u0, u1, y0, y1 = hole
    for a, b, out in (((u0, y0), (u0, y1), f.a), ((u1, y1), (u1, y0), -f.a), ((u0, y0), (u1, y0), UP), ((u1, y1), (u0, y1), -UP)):
        m.quad(finish, f.p(*a, o), f.p(*b, o), f.p(*b, o - thick), f.p(*a, o - thick), out)


def sash(m, f, hole, rng, o=-0.1, bars=1, lit=None, marks=None, frame="window.frame", trim="trim", casing=True):
    """A window that slides up: a frame, two sashes that meet in the middle, glass, and behind it a room with curtains."""
    u0, u1, y0, y1 = hole
    t = 0.045
    if f.far:
        # Seen from across a street: flat strips for the frame, glass, curtains, a sill. A fifth of the triangles.
        for a, b, c, d in ((u0, u0 + t, y0, y1), (u1 - t, u1, y0, y1), (u0 + t, u1 - t, y0, y0 + t), (u0 + t, u1 - t, y1 - t, y1), (u0 + t, u1 - t, (y0 + y1) / 2 - t / 2, (y0 + y1) / 2 + t / 2)):
            f.quad(m, frame, a, b, c, d, o + 0.03)
        is_lit = rng.random() < 0.45 if lit is None else lit
        if f.told: f.glass(m, u0, u1, y0, y1, o, rng.random(), is_lit)
        else: f.quad(m, "window.lit" if is_lit else "window.pane", u0, u1, y0, y1, o)
        if not f.told and rng.random() < 0.8:
            wide = (u1 - u0) * rng.uniform(0.18, 0.34)
            f.quad(m, "window.curtain", u0 + t, u0 + wide, y0 + t, y1 - t, o + 0.004)
            f.quad(m, "window.curtain", u1 - wide, u1 - t, y0 + t, y1 - t, o + 0.004)
        if casing: f.box(m, trim, u0 - 0.1, u1 + 0.1, y0 - 0.07, y0, 0.0, 0.07, sides="YZ")
        if marks is not None: marks["windows"].append([*np.round(f.p((u0 + u1) / 2, (y0 + y1) / 2, o), 3).tolist(), round(u1 - u0, 3), round(y1 - y0, 3), bool(is_lit)])
        return
    for a, b, c, d in ((u0, u0 + t, y0, y1), (u1 - t, u1, y0, y1), (u0, u1, y0, y0 + t), (u0, u1, y1 - t, y1), (u0, u1, (y0 + y1) / 2 - t / 2, (y0 + y1) / 2 + t / 2)):
        f.box(m, frame, a, b, c, d, o - 0.02, o + 0.03, sides="xXyYZ")
    for k in range(1, bars):
        u = u0 + (u1 - u0) * k / bars
        f.box(m, frame, u - 0.015, u + 0.015, y0, y1, o - 0.01, o + 0.02, sides="xXZ")
    is_lit = rng.random() < 0.45 if lit is None else lit
    f.glass(m, u0, u1, y0, y1, o, rng.random(), is_lit)
    if casing:
        f.box(m, trim, u0 - 0.1, u1 + 0.1, y0 - 0.07, y0, 0.0, 0.07, sides="xXyYZ")
        f.box(m, trim, u0 - 0.08, u1 + 0.08, y1, y1 + 0.1, 0.0, 0.035, sides="xXyYZ")
    if marks is not None: marks["windows"].append([*np.round(f.p((u0 + u1) / 2, (y0 + y1) / 2, o), 3).tolist(), round(u1 - u0, 3), round(y1 - y0, 3), bool(is_lit)])


def cornice(m, f, finish, u0, u1, y, high, out, o=0.0, ends="xX"):
    """Three steps that grow outwards as they rise, ending at y + high."""
    for k, (share, reach) in enumerate(((0.4, 0.35), (0.3, 0.7), (0.3, 1.0))):
        low = y + high * sum(s for s, _ in ((0.4, 0), (0.3, 0), (0.3, 0))[:k])
        f.box(m, finish, u0 - out * reach * 0.3, u1 + out * reach * 0.3, low, low + high * share, o - 0.02, o + out * reach, sides=ends + "yYZ")


def railing(m, f, u0, u1, y, o, high=1.0, every=0.13, ends=True, finish="iron"):
    """Bars along a balcony's edge, and round its two ends back to the wall."""
    runs = [((u0, o), (u1, o))] + ([((u0, 0.0), (u0, o)), ((u1, o), (u1, 0.0))] if ends else [])
    for (a, oa), (b, ob) in runs:
        length = math.hypot(b - a, ob - oa)
        for h in (0.08, high): f.bar(m, finish, (a, y + h, oa), (b, y + h, ob), 0.016)
        n = max(1, round(length / (every * 2.5 if f.far else every)))
        for i in range(n + 1):
            s = i / n
            f.bar(m, finish, (a + (b - a) * s, y + 0.08, oa + (ob - oa) * s), (a + (b - a) * s, y + high, oa + (ob - oa) * s), 0.007, k=4)


def bay(m, f, one, levels, window, rng, marks, thick, open_storeys=()):
    """A bay of three sides, with a window in each on every storey, a foot below and a roof above."""
    c, wide, face, deep = one["at"], one.get("wide", 2.6), one.get("face", 1.3), one.get("deep", 0.6)
    first, last = one.get("from", 1), one.get("to", len(levels) - 2)
    plan = [(c - wide / 2, 0.0), (c - face / 2, deep), (c + face / 2, deep), (c + wide / 2, 0.0)]
    y0, y1 = levels[first], levels[last + 1]
    sides = [f.face(*plan[i], *plan[i + 1]) for i in range(3)]
    for k, g in enumerate(sides):
        length = g.length
        for storey in range(first, last + 1):
            base, top = levels[storey], levels[storey + 1]
            w = face - 0.3 if k == 1 else min(window["side"], length - 0.24)
            hole = (length / 2 - w / 2, length / 2 + w / 2, base + window["sill"], base + window["head"])
            panel(m, g, "wall", 0, length, base, top, [hole])
            if not f.far: panel(m, g, "wall.inside", 0, length, base, top, [hole], o=-thick * 0.6, back=True)
            reveal(m, g, "trim", hole, max(thick * 0.6, 0.16))
            sash(m, g, hole, rng, o=-0.08 if f.far else -0.13, marks=marks, casing=False)
            g.box(m, "trim", hole[0] - 0.06, hole[1] + 0.06, hole[2] - 0.06, hole[2], 0.0, 0.05, sides="xXyYZ")
            # A sunk panel below each window, and a string course at each floor.
            g.box(m, "trim", hole[0], hole[1], base + 0.16, hole[2] - 0.16, 0.0, 0.02, sides="Z" if f.far else "xXyYZ")
            g.box(m, "wall", hole[0] + 0.06, hole[1] - 0.06, base + 0.22, hole[2] - 0.22, 0.02, 0.03, sides="Z")
            g.box(m, "trim", -0.02, length + 0.02, base - 0.05, base + 0.06, 0.0, 0.04, sides="YZ" if f.far else "xXyYZ")
        # Corner posts.
        g.box(m, "trim", -0.03, 0.05, y0, y1, 0.0, 0.03, sides="Z" if f.far else "xXZ")
        g.box(m, "trim", length - 0.05, length + 0.03, y0, y1, 0.0, 0.03, sides="Z" if f.far else "xXZ")
        cornice(m, g, "trim", 0, length, y1 - 0.3, 0.3, 0.16, ends="")
    ring = [f.p(u, 0, o) for u, o in plan]
    for y, out, finish in ((y0, -UP, "trim"), ):
        m.add(finish, [q + UP * y for q in ring], [out] * 4, [(q[0], q[2]) for q in ring], [[0, 1, 2], [0, 2, 3]])
    # A foot that narrows to the wall below it.
    foot = [f.p(c - wide / 2 + 0.25, y0 - 0.45, 0.0), f.p(c - face / 2 + 0.1, y0 - 0.45, deep * 0.35), f.p(c + face / 2 - 0.1, y0 - 0.45, deep * 0.35), f.p(c + wide / 2 - 0.25, y0 - 0.45, 0.0)]
    for i in range(3):
        a, b = ring[i] + UP * y0, ring[i + 1] + UP * y0
        m.quad("trim", foot[i], foot[i + 1], b, a, sides[i].n - UP * 0.5)
    # Floors and ceilings inside it, for a room that looks into it.
    for storey in range(first, last + 1) if not f.far else ():
        for y, out, finish in ((levels[storey] + 0.001, UP, "floor.inside"), (levels[storey + 1] - 0.3, -UP, "wall.inside")):
            inner = [f.p(u, y, o - (thick * 0.6 if 0 < i < 3 else 0)) for i, (u, o) in enumerate(plan)]
            inner = [f.p(plan[0][0], y, -thick), *inner, f.p(plan[3][0], y, -thick)]
            m.add(finish, inner, [out] * 6, [(q[0], q[2]) for q in inner], [[0, 1, 2], [0, 2, 3], [0, 3, 4], [0, 4, 5]])
    top = y1
    if one.get("roof", "cone") == "cone":
        rise = one.get("rise", 1.2)
        apex = f.p(c, top + rise, deep * 0.25)
        eave = [f.p(c - wide / 2 - 0.12, top, -0.02), f.p(c - face / 2 - 0.08, top, deep + 0.16), f.p(c + face / 2 + 0.08, top, deep + 0.16), f.p(c + wide / 2 + 0.12, top, -0.02)]
        for i in range(3):
            mid = (eave[i] + eave[i + 1]) / 2
            n = np.cross(eave[i + 1] - eave[i], apex - eave[i])
            n = n if n[1] > 0 else -n
            m.add("roof.bay", [eave[i], eave[i + 1], apex], [n] * 3, [(0, 0), (np.linalg.norm(eave[i + 1] - eave[i]), 0), (np.linalg.norm(mid - eave[i]), np.linalg.norm(apex - mid))], [[0, 1, 2]])
        m.tube("roof.bay", [apex, apex + UP * 0.25], [0.03, 0.005], k=5)
    else:
        m.add("roof.flat", [q + UP * top for q in ring], [UP] * 4, [(q[0], q[2]) for q in ring], [[0, 1, 2], [0, 2, 3]])
    return (c - wide / 2, c + wide / 2, y0, y1)


def escape(m, f, one, levels, reach=0.0):
    """Balconies of iron bars on brackets, a ladder from each to the next, and one that hangs down from the lowest."""
    c, wide, deep = one["at"], one.get("wide", 2.2), one.get("deep", 0.9)
    u0, u1 = c - wide / 2, c + wide / 2
    floors = sorted(one["floors"])
    for i, storey in enumerate(floors):
        y = levels[storey] + 0.1
        f.box(m, "iron.grate", u0, u1, y - 0.03, y, 0.0, deep)
        for u in (u0 + 0.1, u1 - 0.1): f.bar(m, "iron", (u, y - 0.03, deep), (u, y - 0.6, 0.0), 0.014)
        railing(m, f, u0, u1, y, deep, high=0.95, every=0.14)
        if i + 1 < len(floors):
            # A steep stair from this balcony to the next one, slanting across the wall.
            top = levels[floors[i + 1]] + 0.1
            a, b = (u0 + 0.25, u1 - 0.35) if i % 2 == 0 else (u1 - 0.25, u0 + 0.35)
            for o in (deep * 0.3, deep * 0.3 + 0.5):
                f.bar(m, "iron", (a, y, o), (b, top, o), 0.016)
                f.bar(m, "iron", (a, y + 0.9, o), (b, top + 0.9, o), 0.012)
            n = max(3, round((top - y) / (0.5 if f.far else 0.24)))
            for k in range(1, n):
                s = k / n
                f.box(m, "iron.grate", a + (b - a) * s - 0.1, a + (b - a) * s + 0.1, y + (top - y) * s - 0.012, y + (top - y) * s, deep * 0.3, deep * 0.3 + 0.5)
    if one.get("drop", True) and floors:
        y = levels[floors[0]] + 0.1
        u = u1 - 0.3
        for du in (-0.2, 0.2): f.bar(m, "iron", (u + du, y + 1.0, deep + 0.03), (u + du, y - 1.9, deep + 0.03), 0.012)
        for k in range(0, 9, 2 if f.far else 1): f.bar(m, "iron", (u - 0.2, y + 0.8 - k * 0.3, deep + 0.03), (u + 0.2, y + 0.8 - k * 0.3, deep + 0.03), 0.008, k=4)


def ground_opening(m, f, one, rng, marks, thick, name):
    u0, u1, y0, y1 = one["at"] - one["wide"] / 2, one["at"] + one["wide"] / 2, one.get("low", 0.0), one["high"]
    hole = (u0, u1, y0, y1)
    kind = one["kind"]
    if kind == "gap": return hole
    near = f.told
    deep = max(thick, one.get("recess", 0.0)) if kind == "door" else thick
    reveal(m, f, "wall" if deep > thick + 0.2 else "trim", hole, deep)
    if kind == "door":
        leaf = one.get("leaf", 2.1)
        f.box(m, "trim", u0 - 0.1, u0, y0, y1 + 0.1, 0.0, 0.04, sides="xXyYZ")
        f.box(m, "trim", u1, u1 + 0.1, y0, y1 + 0.1, 0.0, 0.04, sides="xXyYZ")
        f.box(m, "trim", u0 - 0.1, u1 + 0.1, y1, y1 + 0.12, 0.0, 0.05, sides="xXyYZ")
        if deep > thick + 0.2:
            # An alcove: its floor a step up from the pavement, the leaf at its back.
            f.box(m, "step", u0, u1, y0 - 0.02, y0 + 0.03, -deep, 0.06, sides="YZ")
        if not one.get("open", False):
            o = -deep + 0.06
            f.box(m, "door", u0, u1, y0, y0 + leaf, o - 0.04, o, sides="Z")
            if near: f.glass(m, u0 + 0.14, u1 - 0.14, y0 + 0.95, y0 + leaf - 0.16, o + 0.004, rng.random(), rng.random() < 0.5, 1.0)
            else: f.quad(m, "door.glass", u0 + 0.14, u1 - 0.14, y0 + 0.95, y0 + leaf - 0.16, o + 0.004)
            for a, b, c, d in ((u0 + 0.14, u1 - 0.14, y0 + 0.2, y0 + 0.8),): f.box(m, "trim.dark", a, b, c, d, o, o + 0.012, sides="xXyYZ")
            f.bar(m, "brass", (u1 - 0.12, y0 + 0.95, o + 0.05), (u1 - 0.12, y0 + 1.25, o + 0.05), 0.012)
        if y1 - leaf > 0.25:
            f.box(m, "trim", u0, u1, y0 + leaf, y0 + leaf + 0.06, -deep, -deep + 0.1, sides="yYZ")
            if near: f.glass(m, u0, u1, y0 + leaf + 0.06, y1, -deep + 0.05, rng.random(), True, 1.0)
            else: f.quad(m, "window.lit", u0, u1, y0 + leaf + 0.06, y1, -deep + 0.05)
        marks[name] = np.round(f.p(one["at"], y0, 0.0), 3).tolist()
    elif kind == "garage":
        o = -thick * 0.5
        f.quad(m, "garage", u0, u1, y0, y1, o)
        rows, across = 4, one.get("panels", 4) if not f.far else 0
        for k in range(1, rows): f.box(m, "trim.dark", u0, u1, y0 + (y1 - y0) * k / rows - 0.01, y0 + (y1 - y0) * k / rows + 0.01, o, o + 0.01, sides="yYZ")
        # Each section of a door that rolls up is pressed into raised panels.
        for k in range(rows):
            for i in range(across):
                a, b = u0 + (u1 - u0) * (i + 0.1) / across, u0 + (u1 - u0) * (i + 0.9) / across
                c, d = y0 + (y1 - y0) * (k + 0.16) / rows, y0 + (y1 - y0) * (k + 0.84) / rows
                f.box(m, "garage", a, b, c, d, o, o + 0.018, sides="xXyYZ")
        marks.setdefault("garages", []).append([*np.round(f.p(one["at"], y0, 0.0), 3).tolist(), round(u1 - u0, 3)])
    else:
        # A window of several lights under a row of small ones, as a shop or a parlour has.
        panes, transom = one.get("panes", 3), one.get("transom", 0.0)
        frame = "shop.frame" if kind == "shop" else "window.frame"
        o = -thick * 0.45
        t = 0.06
        split = y1 - transom
        lit = one.get("lit", True)
        if near: f.glass(m, u0, u1, y0, y1, o, rng.random(), lit, 0.5)
        else: f.quad(m, "window.lit" if lit else "window.pane", u0, u1, y0, y1, o)
        for a, b, c, d in ((u0, u0 + t, y0, y1), (u1 - t, u1, y0, y1), (u0, u1, y0, y0 + t), (u0, u1, y1 - t, y1)): f.box(m, frame, a, b, c, d, o - 0.02, o + 0.05, sides="xXyYZ")
        if transom: f.box(m, frame, u0, u1, split - t / 2, split + t / 2, o - 0.02, o + 0.05, sides="yYZ")
        for k in range(1, panes):
            u = u0 + (u1 - u0) * k / panes
            f.box(m, frame, u - t / 2, u + t / 2, y0, y1, o - 0.02, o + 0.05, sides="xXZ")
        if transom:
            for k in range(1, panes * 2):
                u = u0 + (u1 - u0) * k / (panes * 2)
                f.box(m, frame, u - 0.012, u + 0.012, split, y1, o - 0.01, o + 0.03, sides="xXZ")
        f.box(m, "trim", u0 - 0.1, u1 + 0.1, y0 - 0.08, y0, 0.0, 0.08, sides="xXyYZ")
        if not f.told and (kind == "shop" or not one.get("room", False)): f.quad(m, "window.room", u0 - 0.2, u1 + 0.2, y0 - 0.2, y1 + 0.2, o - 0.9)
        marks["windows"].append([*np.round(f.p(one["at"], (y0 + y1) / 2, o), 3).tolist(), round(u1 - u0, 3), round(y1 - y0, 3), True])
    awning = one.get("awning")
    if awning:
        # Cloth from the wall over the opening out and down to a bar, with a hanging edge and closed ends.
        out, drop, top = awning.get("out", 1.1), awning.get("drop", 0.6), y1 + 0.25
        a0, a1 = u0 - 0.15, u1 + 0.15
        slope = np.array(f.n) * drop + UP * out
        m.quad("awning", f.p(a0, top - drop, out), f.p(a1, top - drop, out), f.p(a1, top, 0.02), f.p(a0, top, 0.02), slope, at=(a0, 0))
        f.quad(m, "awning", a0, a1, top - drop - 0.22, top - drop, out)
        for u, way in ((a0, -f.a), (a1, f.a)):
            m.add("awning", [f.p(u, top, 0.02), f.p(u, top - drop, out), f.p(u, top - drop, 0.02)], [way] * 3, [(0, drop), (out, 0), (0, 0)], [[0, 1, 2]])
            f.bar(m, "iron", (u, top - drop, out), (u, top - drop, 0.0), 0.012, k=4)
    return hole


FITTINGS = ("pipe", "meter", "standpipe", "plate")


def fitting(m, f, one, roof, foot):
    """What is screwed to a front: see `fittings` at the top."""
    u, kind = one["at"], one["kind"]
    if kind == "pipe":
        # Down from the gutter, with a kink over the ground storey's cornice, into the pavement.
        o = 0.07
        m.tube("pipe", [f.p(u, roof - 0.5, o), f.p(u, 4.3, o), f.p(u, 4.0, o + 0.3), f.p(u, 3.4, o + 0.3), f.p(u, 3.1, o), f.p(u, -foot, o)], 0.045, k=6)
        for y in np.arange(1.2, roof - 1.0, 2.4): f.box(m, "pipe", u - 0.07, u + 0.07, y, y + 0.03, 0.0, 0.13, sides="xXyYZ")
    elif kind == "meter":
        f.box(m, "pipe", u - 0.16, u + 0.16, 0.45, 0.8, 0.02, 0.2)
        m.tube("pipe", [f.p(u - 0.1, -foot, 0.1), f.p(u - 0.1, 0.45, 0.1)], 0.02, k=5)
        m.tube("pipe", [f.p(u + 0.1, 0.8, 0.1), f.p(u + 0.1, 1.05, 0.1), f.p(u + 0.1, 1.05, 0.0)], 0.02, k=5)
    elif kind == "standpipe":
        f.box(m, "brass", u - 0.2, u + 0.2, 0.62, 0.86, 0.0, 0.03, sides="xXyYZ")
        for du in (-0.1, 0.1): m.tube("brass", [f.p(u + du, 0.74, 0.02), f.p(u + du, 0.72, 0.16)], [0.04, 0.05], k=8, ends=True)
    elif kind == "plate":
        f.box(m, "brass", u - 0.09, u + 0.09, 1.2, 1.55, 0.0, 0.015, sides="xXyYZ")


def porch(m, f, one, marks):
    """Two posts, a beam with a board for a name, and a small gable."""
    c, wide, deep, high = one["at"], one["wide"], one.get("deep", 0.9), one.get("high", 2.6)
    for u in (c - wide / 2 + 0.07, c + wide / 2 - 0.07):
        f.box(m, "porch", u - 0.07, u + 0.07, one.get("foot", -0.3), high, deep - 0.14, deep)
        f.box(m, "porch", u - 0.1, u + 0.1, high - 0.12, high, deep - 0.17, deep + 0.03)
    f.box(m, "porch", c - wide / 2 - 0.1, c + wide / 2 + 0.1, high, high + 0.32, 0.0, deep + 0.08)
    f.box(m, "porch.board", c - wide / 2 + 0.12, c + wide / 2 - 0.12, high + 0.04, high + 0.28, deep + 0.08, deep + 0.1, sides="Z")
    rise = one.get("gable", 0.45)
    y = high + 0.32
    a, b, top = f.p(c - wide / 2 - 0.18, y, deep + 0.14), f.p(c + wide / 2 + 0.18, y, deep + 0.14), f.p(c, y + rise, deep + 0.14)
    a2, b2, top2 = f.p(c - wide / 2 - 0.18, y, 0.0), f.p(c + wide / 2 + 0.18, y, 0.0), f.p(c, y + rise, 0.0)
    m.add("porch", [a, b, top], [f.n] * 3, [(0, 0), (wide, 0), (wide / 2, rise)], [[0, 1, 2]])
    for p, q, p2, q2 in ((a, top, a2, top2), (top, b, top2, b2)):
        n = np.cross(q - p, p2 - p)
        m.quad("roof.bay", p, q, q2, p2, n if n[1] > 0 else -n)
    m.quad("porch", a, b, b2, a2, -UP)
    marks["porch"] = np.round(f.p(c, high + 0.16, deep + 0.105), 3).tolist()


def build(mesh, plan, at=(0, 0, 0), along=(1, 0)):
    m, rng = mesh, random.Random(plan.get("seed", 1))
    f = Face(at, along)
    f.far = plan.get("detail") == "far"
    f.foot = plan.get("foot", 0.6)
    f.told = not f.far or plan.get("shaded", False)
    wide, thick, foot = plan["width"], plan.get("thick", 0.3), plan.get("foot", 0.6)
    levels = [0.0]
    for h in plan["floors"]: levels.append(levels[-1] + h)
    roof = levels[-1]
    window = dict(WINDOW, **plan.get("window", {}))
    marks = {"windows": [], "levels": levels, "roof": roof}
    holes = []
    for i, one in enumerate(plan.get("ground", [])):
        holes.append(ground_opening(m, f, one, rng, marks, thick, one.get("name", "door" if one["kind"] == "door" else f"opening_{i}")))
    for one in plan.get("bays", []):
        u0, u1, y0, y1 = bay(m, f, one, levels, window, rng, marks, thick)
        holes.append((u0 + 0.02, u1 - 0.02, y0, y1 - 0.3))
    for storey, a, b in plan.get("open", []): holes.append((a, b, levels[storey], levels[storey + 1] - 0.3))
    for one in plan.get("windows", []):
        for storey in one["floors"]:
            hole = (one["at"] - one.get("wide", 0.9) / 2, one["at"] + one.get("wide", 0.9) / 2, levels[storey] + one.get("sill", window["sill"]), levels[storey] + one.get("head", window["head"]))
            holes.append(hole)
            back = 0.12 if f.far else plan.get("reveal", 0.2)
            reveal(m, f, "trim", hole, back + 0.03)
            sash(m, f, hole, rng, o=-back, marks=marks)
    panel(m, f, "wall", 0, wide, -foot, roof, holes)
    if not f.far: panel(m, f, "wall.inside", 0, wide, 0, roof, holes, o=-thick, back=True)
    band = plan.get("band")
    if band:
        y = levels[1] - band.get("high", 0.35)
        cornice(m, f, "band", 0, wide, y, band.get("high", 0.35), band.get("out", 0.3))
        if band.get("rail"): railing(m, f, 0.05, wide - 0.05, levels[1], band.get("out", 0.3) + 0.25, high=band["rail"], every=0.14, ends=True)
    top = plan.get("cornice")
    if top:
        high, out = top.get("high", 0.4), top.get("out", 0.35)
        cornice(m, f, "trim", 0, wide, roof - high, high, out)
        every = plan.get("brackets", 0.55)
        if every and not f.far:
            # Blocks that seem to carry it, between the bays.
            taken = [(b["at"] - b.get("wide", 2.6) / 2 - 0.1, b["at"] + b.get("wide", 2.6) / 2 + 0.1) for b in plan.get("bays", []) if b.get("to", len(levels) - 2) >= len(levels) - 2]
            n = max(2, round(wide / every))
            for i in range(n + 1):
                u = 0.1 + (wide - 0.2) * i / n
                if any(a < u < b for a, b in taken): continue
                f.box(m, "trim", u - 0.05, u + 0.05, roof - high - 0.22, roof - high, 0.0, out * 0.55, sides="xXyZ")
                f.box(m, "trim", u - 0.05, u + 0.05, roof - high - 0.34, roof - high - 0.22, 0.0, out * 0.25, sides="xXyZ")
    for one in plan.get("fittings", []): fitting(m, f, one, roof, f.foot)
    para = plan.get("parapet")
    if para:
        pts = [(s * wide, roof + r) for s, r in para]
        for (ua, ya), (ub, yb) in zip(pts, pts[1:]):
            if ub - ua < 1e-4: continue
            for o, out in ((0.0, f.n), (-thick, -f.n)): m.quad("wall", f.p(ua, roof, o), f.p(ub, roof, o), f.p(ub, yb, o), f.p(ua, ya, o), out, at=(ua, roof))
            m.quad("trim", f.p(ua, ya, 0.06), f.p(ub, yb, 0.06), f.p(ub, yb, -thick - 0.03), f.p(ua, ya, -thick - 0.03), UP)
            m.quad("trim", f.p(ua, ya - 0.1, 0.06), f.p(ub, yb - 0.1, 0.06), f.p(ub, yb, 0.06), f.p(ua, ya, 0.06), f.n)
        for (ua, ya), (ub, yb) in zip(pts, pts[1:]):
            if abs(ub - ua) < 1e-4 and abs(yb - ya) > 1e-4:
                lo, hi = min(ya, yb), max(ya, yb)
                m.quad("wall", f.p(ua, lo, 0.0), f.p(ua, lo, -thick), f.p(ua, hi, -thick), f.p(ua, hi, 0.0), f.a if yb < ya else -f.a)
    if plan.get("porch"): porch(m, f, plan["porch"], marks)
    if plan.get("escape"): escape(m, f, plan["escape"], levels)
    depth = plan.get("depth", 0.0)
    if depth:
        sides = plan.get("sides", {})
        for u, out, name in ((0.0, -f.a, "left"), (wide, f.a, "right")):
            low = sides.get(name, 0.0)          # a neighbour hides the wall up to here
            if roof + 0.6 - low > 0.05: m.quad("wall.side", f.p(u, low, 0.0), f.p(u, low, -depth), f.p(u, roof + 0.6, -depth), f.p(u, roof + 0.6, 0.0), out)
            m.quad("wall.side", f.p(u, roof, -0.2 if u else 0.0), f.p(u, roof, -depth), f.p(u, roof + 0.6, -depth), f.p(u, roof + 0.6, -0.2 if u else 0.0), -out)
        m.quad("wall.side", f.p(0, -foot, -depth), f.p(wide, -foot, -depth), f.p(wide, roof + 0.6, -depth), f.p(0, roof + 0.6, -depth), -f.n)
        m.quad("roof.flat", f.p(0, roof, 0.0), f.p(wide, roof, 0.0), f.p(wide, roof, -depth), f.p(0, roof, -depth), UP)
    return marks
