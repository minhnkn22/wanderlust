"""What stands beside the streets of a town, from a plan of places: python3 -m tools.kerbside.street PLAN.json TOWN OUT

Wooden poles and their wires, street lamps, stop signs, bus stops, bins, and flat bridges that carry another road over the street. TOWN is a town of tools/streets/build.py, for the ground.
OUT gets street.glb.bin, one node for each square of the town so that a game draws only the near ones, and street.json for addons/anka_world/kerbside/street.gd: the squares, what stops feet and
wheels, and where the lamps shine.

Metres, x east, z south. Everything is optional:
  tile     the squares' side, 64
  poles    {"at": [x, z], "along": [dx, dz] the way of its cross-arms, "high", "arms": [[height, length], ...] the highest first}
  wires    [a, b] two poles by their number. Arms are joined from the top, each wire to the seat on its own side
  lamps    {"at": foot, "to": [x, z] below its light, "high"}
  stops    {"at", "to": [dx, dz] where the sign looks, "all": whether every road stops there}
  buses    {"at", "to": [dx, dz] towards the road, "canopy", "bench", "bin": whether it has them}
  bins     {"at"}
  hydrants {"at"}
  decks    see `deck`
  rails    {"line": [[x, z] or [x, z, y], ...], "style": "arches" a balustrade of concrete with a row of round-headed openings, "wall" a low barrier that is broader at its foot, or "bars" of steel,
           "high" 1.07, "thick" 0.3, "every" 3 metres a post}. Without heights they stand on the ground
  footbridges  {"line": [[x, z, y], ...] the middle of the path and its height, "wide" 2.4, "deep" 0.55, "rail" 1.1, "columns": [[x, z], ...], "column": how thick}. Ramps may wind
  viaducts     the same for trains and cars, heavier: "wide" 10, "deep" 2, "column" 1.8, and "parapet" .9 metres of concrete in place of the rail. Between "filled": [[s, s], ...], metres along the line,
           it is a ramp of earth between two walls
  colours  {finish: "#rrggbb"} instead of those below
"""
import json
import sys
from pathlib import Path

import numpy as np

from tools.streets.ground import Slope
from . import rails, things
from .mesh import Mesh, plain, unit, write

COLOURS = {"pole.wood": "#6b5a4a", "pole.iron": "#5c5f60", "pole.glass": "#3f5a55", "lamp.steel": "#9a9fa0", "post.foot": "#8c8f90", "meter.post": "#8d9191", "stop.red": "#a8161c", "stop.white": "#e6e6e2",
           "stop.back": "#9a9d9e", "bus.post": "#8f9698", "bus.plate": "#2d6ea8", "bus.roof": "#2f7fc0", "bus.seat": "#2f7fc0", "bin.body": "#4a4f4d", "bin.rim": "#2e3130", "hydrant.body": "#c9a227",
           "hydrant.cap": "#c9a227", "deck.concrete": "#9b978e", "deck.under": "#8f8b83", "deck.deep": "#55555a", "deck.road": "#7d7b77", "deck.wall": "#a59c8c", "wire": "#1c1c1d"}
MADE = "atum-world tools/kerbside/street"


def ground(town):
    """The town's own ground, without its kerbs, and how high those are."""
    made = json.loads((Path(town) / "town.json").read_text())
    slope = made.get("slope")
    if slope and "y" in slope and len(slope["y"]) == slope["rows"] * slope["columns"]: return Slope(slope), made["kerb"]
    if slope:
        from tools.streets.bridge import grids
        return grids(Path(town))[0], made["kerb"]
    return Slope(), made["kerb"]


def spans(mesh, seats, a, b, sag=0.022):
    """The wires between two poles, arm by arm from the top. An arm with fewer seats takes the outer ones."""
    for one, two in zip(seats[a], seats[b]):
        p, q = np.array(one), np.array(two)
        n = min(len(p), len(q))
        p, q = (v[np.linspace(0, len(v) - 1, n).round().astype(int)] for v in (p, q))
        # Each to its own side: arms may be told the other way round.
        if np.linalg.norm(p - q, axis=1).sum() > np.linalg.norm(p - q[::-1], axis=1).sum(): q = q[::-1]
        for u, v in zip(p, q): things.wire(mesh, u, v, sag, n=9)


def deck(put, plan, height):
    """A flat bridge over a street, of beams of concrete, as roads cross in cities. It is far wider than the street below and may lie askew.
      zero, way  [x, z] and a direction along the road that it carries. s runs along it, o across, to the right of it
      edge       [o, o] of the slab, `ends` [[s, o0], ...]: s of both ends at the first edge, and of both at the second: [[s, s], [s, s]]
      deck       [[s, y], ...] the road's height, as measured
      slab       its thickness; `beam` [how deep with the slab, how thick, from one to the next]
      bents      where its columns stand, as shares of the way from end to end; `column` [how thick, from one to the next]
      barrier    how high the rail of concrete at both edges is; `middle` o of one between the carriageways
      walls      [{"line": [[s, o], ...], "top": y, "side"}] walls against the noise, on the deck and past its ends on the ground
      joints     how wide the gaps are that let a bridge grow in the sun, across edge, rail and wall over every row of columns and at both ends; without it none are drawn
      panels     {"long", "wide", "foot"}: the walls are laid in lengths with a finer gap between, on a foot of concrete so high. Gaps are lines a centimetre off the face: they take no other finish
    Gives back what stops feet and wheels: posts [x, z, how thick] and walls [x, z, x, z, top, foot]."""
    zero, way = np.array(plan["zero"], float), np.array(plan["way"], float) / np.hypot(*plan["way"])
    side = np.array([-way[1], way[0]])
    e0, e1 = plan["edge"]
    marks = np.array(plan["deck"], float)
    (a0, b0), (a1, b1) = plan["ends"]
    deep, thick, pitch = plan["beam"]
    slab = plan["slab"]
    road = lambda s: np.interp(s, marks[:, 0], marks[:, 1])
    at = lambda s, o, y: np.array([*(zero + way * s + side * o), y])[[0, 2, 1]]
    first = lambda o: np.interp(o, [e0, e1], [a0, a1])
    last = lambda o: np.interp(o, [e0, e1], [b0, b1])
    land = lambda s, o: float(height(*(zero + way * s + side * o)))
    posts, walls = [], []

    def quad(finish, a, b, c, d, out):
        m = Mesh()
        m.quad(finish, a, b, c, d, np.array(out, float), step=99)
        put((a + c) / 2, m)

    def bar(finish, s0, s1, o0, o1, low, high, faces="tblre", t0=None, t1=None):
        """Along the road from s0 to s1, both heights over s. `t0` and `t1` are the ends at o1, if they lie askew."""
        t0, t1 = s0 if t0 is None else t0, s1 if t1 is None else t1
        n = max(1, round(abs(s1 - s0) / 12))
        for k in range(n):
            u0, u1 = k / n, (k + 1) / n
            p, q, r, w = s0 + (s1 - s0) * u0, s0 + (s1 - s0) * u1, t0 + (t1 - t0) * u0, t0 + (t1 - t0) * u1
            L, H = (v if callable(v) else (lambda s, v=v: v) for v in (low, high))
            if "t" in faces: quad(finish, at(p, o0, H(p)), at(q, o0, H(q)), at(w, o1, H(w)), at(r, o1, H(r)), (0, 1, 0))
            if "b" in faces: quad(finish, at(p, o0, L(p)), at(r, o1, L(r)), at(w, o1, L(w)), at(q, o0, L(q)), (0, -1, 0))
            if "l" in faces: quad(finish, at(p, o0, L(p)), at(q, o0, L(q)), at(q, o0, H(q)), at(p, o0, H(p)), at(0, -1, 0) - at(0, 0, 0))
            if "r" in faces: quad(finish, at(r, o1, L(r)), at(r, o1, H(r)), at(w, o1, H(w)), at(w, o1, L(w)), at(0, 1, 0) - at(0, 0, 0))
            for name, s, t, way_ in (("e", p, r, -1) if k == 0 else (None,) * 4, ("e", q, w, 1) if k == n - 1 else (None,) * 4):
                if name in faces if name else False: quad(finish, at(s, o0, L(s)), at(t, o1, L(t)), at(t, o1, H(t)), at(s, o0, H(s)), at(way_, 0, 0) - at(0, 0, 0))

    # The slab in strips, each with the beam below its middle.
    many = max(1, round((e1 - e0) / pitch))
    cuts = np.linspace(e0, e1, many + 1)
    for o0, o1 in zip(cuts, cuts[1:]):
        bar("deck.road", first(o0), last(o0), o0, o1, lambda s: road(s) - slab, road, "t", first(o1), last(o1))
        bar("deck.under", first(o0), last(o0), o0, o1, lambda s: road(s) - slab, road, "b", first(o1), last(o1))
    for k, o in enumerate(np.linspace(e0 + thick / 2, e1 - thick / 2, many + 1)):
        if k in (0, many): bar("deck.concrete", first(o), last(o), o - thick / 2, o + thick / 2, lambda s: road(s) - deep, road, "blr")
        else:
            # What two beams have between them sees neither sky nor sun, which no material knows: it is painted darker.
            for finish, faces in (("deck.under", "b"), ("deck.deep", "lr")): bar(finish, first(o), last(o), o - thick / 2, o + thick / 2, lambda s: road(s) - deep, lambda s: road(s) - slab, faces)
    # A beam across over each row of columns, askew as the ends are, and the columns.
    size, apart = plan["column"]
    lean = unit(at(first(e1), e1, 0) - at(first(e0), e0, 0))
    out = np.array([-lean[2], 0, lean[0]])
    for share in plan["bents"]:
        spot = lambda o: first(o) + (last(o) - first(o)) * share
        ends = [at(spot(o), o, 0.0) for o in (e0 + .3, e1 - .3)]
        n = max(2, round((e1 - e0) / 6))
        rows = [(lambda o: at(spot(o), o, road(spot(o))))(o) for o in np.linspace(e0 + .3, e1 - .3, n + 1)]
        for p, q in zip(rows, rows[1:]):
            for f in (1, -1): quad("deck.deep", p + out * f * size * .55 - [0, deep + .05, 0], q + out * f * size * .55 - [0, deep + .05, 0], q + out * f * size * .55 - [0, slab, 0], p + out * f * size * .55 - [0, slab, 0], out * f)
            quad("deck.under", p + out * size * .55 - [0, deep + .05, 0], q + out * size * .55 - [0, deep + .05, 0], q - out * size * .55 - [0, deep + .05, 0], p - out * size * .55 - [0, deep + .05, 0], (0, -1, 0))
        long = np.linalg.norm(ends[1] - ends[0])
        n = max(2, round(long / apart))
        for k in range(n):
            p = ends[0] + (ends[1] - ends[0]) * (k + .5) / n
            s = (p[[0, 2]] - zero) @ way
            foot, top = float(height(p[0], p[2])), road(s) - deep
            if top - foot < .5: continue
            m = Mesh()
            m.tube("deck.concrete", [[p[0], foot - 1, p[2]], [p[0], top, p[2]]], size / 2, 16)
            put(p, m)
            posts.append([float(p[0]), float(p[2]), size, float(top), float(foot) - 1])
    # What the ends rest on: a wall down into the bank.
    for end, way_ in ((first, 1), (last, -1)):
        rows = np.linspace(e0, e1, 9)
        for o0, o1 in zip(rows, rows[1:]):
            p, q = at(end(o0), o0, 0), at(end(o1), o1, 0)
            low = min(land(end(o) + way_ * 1.0, o) for o in (o0, o1)) - 1.5
            h = [road(end(o)) - slab for o in (o0, o1)]
            up = lambda v, y: np.array([v[0], y, v[2]])
            face = np.cross(q - p, [0, 1.0, 0])
            face *= np.sign(face @ (at(way_, 0, 0) - at(0, 0, 0)))
            shift = unit(face) * .02
            quad("deck.concrete", up(p, low) + shift, up(q, low) + shift, up(q, h[1]) + shift, up(p, h[0]) + shift, unit(face))

    def carried(s, o):
        """The road on the deck, the ground past its ends."""
        return road(s) if first(o) - .2 <= s <= last(o) + .2 else land(s, o)

    high = plan.get("barrier", .8)
    for o, face in ((e0, 1), (e1, -1)):
        bar("deck.concrete", first(o), last(o), *sorted((o, o + face * .22)), lambda s: road(s) - .02, lambda s: road(s) + high, "tlre")
    if "middle" in plan:
        o, reach = plan["middle"], 24.0
        s = np.arange(first(o) - reach, last(o) + reach, 6.0)
        for p, q in zip(s, s[1:]):
            y = (carried(p, o), carried(q, o))
            for f in (1, -1):
                for (w0, h0), (w1, h1) in zip(((.3, -.05), (.24, .08), (.1, .35)), ((.24, .08), (.1, .35), (.08, high))):
                    quad("deck.concrete", at(p, o + f * w0, y[0] + h0), at(q, o + f * w0, y[1] + h0), at(q, o + f * w1, y[1] + h1), at(p, o + f * w1, y[0] + h1), at(0, f, .4) - at(0, 0, 0))
            quad("deck.concrete", at(p, o - .08, y[0] + high), at(q, o - .08, y[1] + high), at(q, o + .08, y[1] + high), at(p, o + .08, y[0] + high), (0, 1, 0))
    for wall in plan.get("walls", []):
        line = np.array(wall["line"], float)
        s = np.unique(np.r_[np.arange(line[0, 0], line[-1, 0], 6.0), line[:, 0], first(line[:, 1].mean()), last(line[:, 1].mean())])
        o = np.interp(s, line[:, 0], line[:, 1])
        for i in range(len(s) - 1):
            foot = [min(carried(s[i], o[i]), carried(s[i + 1], o[i + 1])) - .3] * 2
            p, q = at(s[i], o[i], 0), at(s[i + 1], o[i + 1], 0)
            n = unit(np.cross(q - p, [0, 1.0, 0])) * .1
            y = lambda v, h: np.array([v[0], h, v[2]])
            top = wall["top"]
            for f in (1, -1): quad("deck.wall", y(p + n * f, foot[0]), y(q + n * f, foot[1]), y(q + n * f, top), y(p + n * f, top), n * f)
            quad("deck.wall", y(p + n, top), y(q + n, top), y(q - n, top), y(p - n, top), (0, 1, 0))
            for v, e in ((p, -1), (q, 1)):
                if (i == 0 and e < 0) or (i == len(s) - 2 and e > 0): quad("deck.wall", y(v + n, foot[0]), y(v - n, foot[0]), y(v - n, top), y(v + n, top), unit(q - p) * e)
            walls.append([float(p[0]), float(p[2]), float(q[0]), float(q[2]), top, foot[0] + .3])
    gap, panels = plan.get("joints", 0), plan.get("panels")

    def line(o, s, faces, low, high, wide):
        """A gap across what stands along the road at o, on each of its two faces: [how far out, to which side]."""
        for off, f in faces:
            quad("deck.deep", *(at(s + a * wide / 2, o(s) + off, y) for a, y in ((-1, low), (1, low), (1, high), (-1, high))), at(0, f, 0) - at(0, 0, 0))
    joints = lambda o: [first(o) + (last(o) - first(o)) * k for k in (0, *plan["bents"], 1)]
    if gap:
        for e, f in ((e0, -1), (e1, 1)):
            for s in joints(e): line(lambda s: e, s, [(f * .01, f)], road(s) - deep, road(s) + high, gap)
    for wall in plan.get("walls", []):
        marks_ = np.array(wall["line"], float)
        o = lambda s: np.interp(s, marks_[:, 0], marks_[:, 1])
        cuts = joints(marks_[:, 1].mean()) if gap else []
        both = [(.11, 1), (-.11, -1)]
        for s in cuts: line(o, s, both, road(s), wall["top"], gap)
        if not panels: continue
        ends = marks_[0, 0], *cuts, marks_[-1, 0]
        for a, b in zip(ends, ends[1:]):
            for s in np.linspace(a, b, max(1, round((b - a) / panels["long"])) + 1)[1:-1]: line(o, s, both, carried(s, o(s)), wall["top"], panels["wide"])
            for p, q in zip((c := np.linspace(a, b, max(1, round((b - a) / 6)) + 1)), c[1:]):
                y = [carried(v + d, o(v)) + panels["foot"] for v, d in ((p, .3), (q, -.3))]
                for f in (1, -1):
                    quad("deck.concrete", at(p, o(p) + f * .16, y[0] - panels["foot"] - .3), at(q, o(q) + f * .16, y[1] - panels["foot"] - .3), at(q, o(q) + f * .16, y[1]), at(p, o(p) + f * .16, y[0]), at(0, f, 0) - at(0, 0, 0))
                    quad("deck.concrete", at(p, o(p) + f * .16, y[0]), at(q, o(q) + f * .16, y[1]), at(q, o(q) + f * .1, y[1]), at(p, o(p) + f * .1, y[0]), (0, 1, 0))
    return posts, walls


def light(rgb):
    """Colours as the points of a mesh carry them: light, and not as a screen shows it."""
    return np.where(rgb <= .04045, rgb / 12.92, ((rgb + .055) / 1.055) ** 2.4)


def build(plan, town, out):
    side, (base, kerb) = plan.get("tile", 64), ground(town)
    height = lambda x, z: float(base(x, z)) + kerb
    tiles, made = {}, {"version": 1, "made": MADE, "tile": side, "posts": [], "boxes": [], "walls": [], "lamps": []}

    def put(at, mesh):
        key = (int(np.floor(at[0] / side)), int(np.floor(at[-1] / side)))
        into = tiles.setdefault(key, Mesh())
        for finish, rows in mesh.parts.items():
            for r in rows: into.parts.setdefault(finish, []).append(r)

    def stand(x, z, thick, high=None):
        y = height(x, z)
        made["posts"].append([x, z, thick] if high is None else [x, z, thick, y + high, y - 1])

    seats = []
    for p in plan.get("poles", []):
        m, (x, z) = Mesh(), p["at"]
        seats.append(things.pole(m, x, height(x, z), z, p["high"], p["along"], p["arms"], k=8))
        put(p["at"], m)
        stand(x, z, .36)
    for a, b in plan.get("wires", []):
        m = Mesh()
        spans(m, seats, a, b)
        put((np.array(plan["poles"][a]["at"]) + plan["poles"][b]["at"]) / 2, m)
    for p in plan.get("lamps", []):
        m, (x, z) = Mesh(), p["at"]
        made["lamps"].append([round(float(v), 2) for v in things.street_lamp(m, x, height(x, z), z, p["high"], p["to"])])
        put(p["at"], m)
        stand(x, z, .2)
    for p in plan.get("stops", []):
        m, (x, z) = Mesh(), p["at"]
        things.stop_sign(m, x, height(x, z), z, p["to"])
        if p.get("all"):
            # A plate below it, that every road stops here.
            at, face = things._facing(x, height(x, z) + 2.0, z, p["to"])
            things._board(m, "stop.red", at, face, [(-.23, -.08), (.23, -.08), (.23, .08), (-.23, .08)], .036)
        put(p["at"], m)
        stand(x, z, .08)
    for p in plan.get("buses", []):
        m, (x, z) = Mesh(), p["at"]
        for f in things.bus_stop(m, x, height(x, z), z, p["to"], p.get("canopy"), p.get("bench")): stand(*map(float, f))
        if p.get("bin"):
            at, _ = things._facing(x, height(x, z), z, p["to"])
            b = at(1.5, 0.0, -.9)
            things.bin_(m, *b)
            stand(float(b[0]), float(b[2]), .6)
        put(p["at"], m)
    for name, make, thick in (("bins", things.bin_, .6), ("hydrants", things.hydrant, .35)):
        for p in plan.get(name, []):
            m, (x, z) = Mesh(), p["at"]
            make(m, x, height(x, z), z)
            put(p["at"], m)
            stand(x, z, thick)
    for p in plan.get("decks", []):
        posts, walls = deck(put, p, lambda x, z: base(x, z))
        made["posts"] += posts
        made["walls"] += walls
    for p in plan.get("rails", []): made["walls"] += rails.rail(put, p, height)
    for p in [*plan.get("footbridges", []), *({"under": "deck.deep", "wide": 10.0, "deep": 2.0, "column": 1.8, "parapet": .9, "every": 6.0, **p} for p in plan.get("viaducts", []))]:
        posts, walls = rails.footbridge(put, p, height)
        made["posts"] += posts
        made["walls"] += walls
    colours, groups, total = {**COLOURS, **plan.get("colours", {})}, {}, 0
    for key in sorted(tiles):
        rows, m = [], tiles[key].merged()
        wires = m.pop("wire", None)
        for finish, (p, n, uv, f) in plain(m, colours).items():
            rows.append((finish, p, n, None, f, np.c_[light(uv[:, 4:7]), uv[:, 7]]) if finish == "plain" else (finish, p, n, uv, f, None))
        # They go last, alone, for a shader that keeps them from flickering.
        if wires: rows.append(("wire", wires[0], wires[1], None, wires[3], None))
        total += sum(len(r[4]) for r in rows)
        groups["t_%d_%d" % key] = rows
    made["triangles"] = total
    for key in ("posts", "walls"): made[key] = [[round(v, 3) for v in r] for r in made[key]]
    out = Path(out)
    out.mkdir(parents=True, exist_ok=True)
    size = write(out / "street.glb.bin", groups)
    (out / "street.json").write_text(json.dumps(made, separators=(",", ":")) + "\n")
    return {"triangles": total, "squares": len(groups), "bytes": size, "posts": len(made["posts"]), "walls": len(made["walls"]), "lamps": len(made["lamps"])}


if __name__ == "__main__":
    if len(sys.argv) != 4: raise SystemExit(__doc__)
    print(build(json.loads(Path(sys.argv[1]).read_text()), sys.argv[2], sys.argv[3]))
