"""A street of houses in a row, each with a front of its own, from what a town knows of them: where each front begins and ends,
how high the house is and what it is used for.

    from tools.houses import row
    houses = row.plans(fronts, style, seed=7)          # one plan for terrace.py per front, with where it stands
    marks = row.build(mesh, houses)                    # all of them into one mesh; finishes are "wall@cream", "trim@cream", ...

``fronts``: [{"id", "a": [x, z], "b": [x, z], "height", "use", "ya", "yb"}]. Stand in the street and look at the house: ``a`` is
its left end and ``b`` its right one, as `fronts` in a town's buildings.json has them. ``ya`` and ``yb`` are the pavement's
heights there. ``style`` belongs to the region and says what its houses are like:

  ground     height of a ground storey, 4.0
  storey     of an upper one, 3.3; a house's own height decides how many there are
  pitch      metres of front for one bay or one window axis, 3.5
  kinds      {"bays": 3, "flat": 2, "mixed": 2}: how often a front is all bays, all plain windows, or both in turn
  ground_use {"shop": 2, "garage": 2, "window": 1}: what stands beside the door, by weight; `uses` may give other weights
             for a town's own word for a use: {"retail": {"shop": 1}}
  escape     share of houses of three upper storeys or more that have an iron fire escape, 0.5
  palettes   [name, ...]: every house gets one, and its wall, trim and bay roofs are named after it
  low        below this height a house is one storey with a shop front, 5.5
  detail     "far" unless somebody stands before these houses: see terrace.py
  out        how far the front stands before the line a-b, 0.0: 0.32 puts a skin before a town's own boxes, which then
             are the rooms' back walls, the sides and the roof

A house keeps its plan as long as its id and the seed stay: one that changes leaves its neighbours as they were.
The floor of each house lies on the pavement at its door. Where the street falls, an opening further up begins that much higher,
and a garage is only put where a car gets in level.
"""

import math
import random
import zlib

import numpy as np

from . import terrace
from ..kerbside.mesh import Mesh

STYLE = dict(ground=4.0, storey=3.3, pitch=3.5, kinds={"bays": 3, "flat": 2, "mixed": 2}, ground_use={"shop": 2, "garage": 2, "window": 1}, uses={},
             escape=0.5, palettes=["plain"], low=5.5, out=0.0, detail="far")
PAINTED = ("wall", "trim", "band", "roof.bay", "door", "shop.frame", "garage")


def pick(rng, weights):
    names = sorted(weights)
    return rng.choices(names, [weights[n] for n in names])[0]


def plan(front, style, seed=0):
    """One house: (plan for terrace.build, at, along, palette)."""
    st = dict(STYLE, **style)
    rng = random.Random(zlib.crc32(f"{seed}:{front['id']}".encode()))
    a, b = np.asarray(front["a"], float), np.asarray(front["b"], float)
    wide = float(np.linalg.norm(b - a))
    along = (b - a) / wide
    ya, yb = front.get("ya", 0.0), front.get("yb", 0.0)
    high = max(front.get("height", st["ground"] + st["storey"]), 3.0)
    slots = max(1, int((wide - 0.4) / st["pitch"]))
    pitch = wide / slots
    # The door: an end slot of a narrow house, any slot of a wide one. The floor lies on the pavement there.
    door = rng.choice([0, slots - 1]) if slots <= 3 else rng.randrange(slots)
    centre = lambda i: pitch * (i + 0.5)
    floor = ya + (yb - ya) * centre(door) / wide
    lift = lambda u: ya + (yb - ya) * u / wide - floor          # the pavement at u, over the floor
    weights = st["uses"].get(front.get("use"), st["ground_use"])
    ground = []
    if high < st["low"]:
        floors = [high]
        head = min(high - 0.7, 3.2)
    else:
        upper = max(1, round((high - st["ground"]) / st["storey"]))
        floors = [st["ground"]] + [(high - st["ground"]) / upper] * upper
        if floors[1] < 2.6: floors = [st["ground"]] + [(high - st["ground"]) / max(1, upper - 1)] * max(1, upper - 1)
        head = st["ground"] - 1.0
    for i in range(slots):
        u, up = centre(i), max(lift(centre(i) - pitch / 2), lift(centre(i) + pitch / 2), 0.0)
        if i == door:
            ground.append(dict(kind="door", at=u, wide=min(1.2, pitch - 0.8), high=min(2.7, head)))
            continue
        kind = pick(rng, weights)
        if kind == "garage" and (up > 0.12 or min(lift(u - pitch / 2), lift(u + pitch / 2)) < -0.25 or pitch < 3.0): kind = "window"
        if kind == "shop": ground.append(dict(kind="shop", at=u, wide=pitch - 0.5, low=up + 0.45, high=head))
        elif kind == "garage": ground.append(dict(kind="garage", at=u, wide=min(2.7, pitch - 0.6), high=min(2.4, head)))
        else: ground.append(dict(kind="window", at=u, wide=min(2.0, pitch - 1.2), low=up + 0.8, high=head, panes=rng.choice([1, 2, 3]), transom=rng.choice([0.0, 0.45])))
    one = dict(width=wide, depth=0.0, detail=st["detail"], floors=floors, ground=ground, seed=rng.randrange(1 << 30), foot=max(0.3, -min(lift(0.0), lift(wide)) + 0.3),
               band=dict(high=0.3, out=rng.choice([0.15, 0.25, 0.3])), cornice=dict(high=rng.choice([0.35, 0.5, 0.7]), out=rng.choice([0.3, 0.45, 0.6])))
    storeys = len(floors) - 1
    if storeys:
        kind = pick(rng, st["kinds"])
        roof = rng.choice(["flat", "flat", "cone"])
        bays, windows, free = [], [], []
        for i in range(slots):
            bay = kind == "bays" or (kind == "mixed" and (i + door) % 2 == 0)
            if bay and pitch >= 2.9:
                bays.append(dict(at=centre(i), wide=min(2.8, pitch - 0.7), face=min(1.5, pitch * 0.42), deep=0.6, **{"from": 1, "to": storeys}, roof=roof, rise=1.1))
            else:
                free.append(i)
                each = 2 if pitch > 3.2 else 1
                for k in range(each): windows.append(dict(at=centre(i) + (k - (each - 1) / 2) * 1.3, wide=0.95, floors=list(range(1, storeys + 1))))
        if storeys >= 3 and free and rng.random() < st["escape"]:
            i = rng.choice(free)
            one["escape"] = dict(at=centre(i), wide=min(2.6, pitch - 0.4), deep=0.9, floors=list(range(1, storeys + 1)), drop=True)
        if bays: one["bays"] = bays
        if windows: one["windows"] = windows
        if rng.random() < 0.4: one["parapet"] = [[0, 0.5], [1, 0.5]]
    out = st["out"]
    normal = np.array([-along[1], along[0]])            # towards the street: terrace.Face has n = cross(along, up)
    at = a + normal * out
    return one, (float(at[0]), float(floor), float(at[1])), (float(along[0]), float(along[1])), rng.choice(st["palettes"])


def plans(fronts, style, seed=0):
    return [dict(id=f["id"], **dict(zip(("plan", "at", "along", "palette"), plan(f, style, seed)))) for f in fronts if math.dist(f["a"], f["b"]) >= 2.4]


def build(mesh, houses, palettes=None):
    """Every house of `plans` into `mesh`. What takes paint is named after the house's palette: "wall@cream". With `palettes`, a list of
    their names, all of it is one finish instead, "paint", whose texture coordinates point into a picture of len(PAINTED) by len(palettes)
    points: across by the part (PAINTED), down by the palette. A street of nine palettes is then one draw and not sixty.
    Returns {id: marks of terrace.build}."""
    marks = {}
    for h in houses:
        own = Mesh()
        if h["plan"].get("detail") == "far": own.step = 1e6          # no baked shade falls on these: a wall is one piece between its openings
        marks[h["id"]] = terrace.build(own, h["plan"], at=h["at"], along=h["along"])
        marks[h["id"]]["palette"] = h["palette"]
        for finish, (p, n, uv, f) in own.merged().items():
            if finish not in PAINTED: mesh.add(finish, p, n, uv, f)
            elif palettes is None: mesh.add(f"{finish}@{h['palette']}", p, n, uv, f)
            else: mesh.add("paint", p, n, np.tile([(PAINTED.index(finish) + 0.5) / len(PAINTED), (palettes.index(h["palette"]) + 0.5) / len(palettes)], (len(p), 1)), f)
    return marks
