"""Refine scarred stems and make small ornamental beds from an existing grove.

    python3 -m tools.planting.borders RECIPES OUT

Run after grow. Keep its scanned colour and normal maps, the far atlas and
all existing crown seeds. Only the forms in RECIPES/borders.json change.
"""
from functools import partial
import json
from pathlib import Path
import sys
from tempfile import TemporaryDirectory

import numpy as np

from . import grow
from .mesh import save


def _normal(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def _section(mesh, sides):
    """Trunk normals include the slope of the flare and of both scar lips.

    Average *unit* tangents. The small steps over a ridge and the long
    runs between ridges deserve equal weight on either side of a corner.
    """
    p = mesh.p[-1].reshape(-1, sides + 1, 3)[:, :-1]
    turn = np.roll(p, -1, axis=1) - np.roll(p, 1, axis=1)
    segments = _normal(np.diff(p, axis=0))
    length = np.concatenate([segments[:1], segments[1:] + segments[:-1], segments[-1:]])
    n = _normal(np.cross(length, turn))
    mesh.n[-1] = np.concatenate((n, n[:, :1]), axis=1).reshape(-1, 3)


def bole(plant, line, thick, *, marks):
    """Trace the scan's actual scars, in metres of arc length along the bole.

    Leave the head of the palm alone. A short buried lip sits below the
    first ring so that the high side of a leaning foot still meets the soil.
    """
    distance = np.r_[0., np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))]
    stations, radii = np.asarray(marks["flare"]).T
    if (stations[0] != 0 or stations[-1] != 1 or np.any(np.diff(stations) <= 0)
            or np.any(radii <= 0) or np.any(np.diff(distance) <= 0)):
        raise ValueError("Expected rising trunk stations with a positive radius")
    stations = np.interp(stations * line[-1, 1], line[:, 1], distance)
    # Rows in a scan, divided by its height. Row zero is its upper edge.
    period = plant.sheet["bark_scan"]["metres"]
    if marks["pixels"] <= 0:
        raise ValueError("Expected a positive scan height")
    scars = np.asarray(marks["rows"]) / marks["pixels"]
    width, rise = marks["width"], marks["rise"]
    if (width <= 0 or rise <= 0 or period <= 0 or not len(scars)
            or marks["reach"] <= 2 * width
            or scars[0] < 0 or scars[-1] >= 1
            or np.min(np.diff(np.r_[scars, scars[0]+1])) * period < 2.5 * width):
        raise ValueError("Overlapping or missing leaf scars")
    rings = (np.arange(np.ceil(distance[-1]/period))[:, None] + scars).ravel() * period
    rings = rings[(rings > width) & (rings < min(marks["reach"], distance[-1]) - width)]

    for near, sides, mesh in [(True, 14, plant.near["wood"]), (False, 7, plant.mid["wood"])]:
        plain = np.unique(np.r_[distance[::1 if near else 2], stations])
        if near:
            # A cut near a bend must not make a near-zero length strip.
            plain = plain[(np.abs(plain[:, None] - rings) > width*1.1).all(axis=1)]
            steps = np.sort(np.r_[plain, rings-width, rings, rings+width])
        else:
            steps = plain
        centre = np.column_stack([np.interp(steps, distance, col) for col in line.T])
        r = np.interp(steps, stations, radii)
        if near and len(rings):
            on_ring = np.isin(steps, rings)
            r[on_ring] += rise
        foot = centre[0] - [0, .06, 0]
        path = np.vstack((foot, centre))
        plant.stem(path, np.r_[r[0], r], mesh, sides)
        # Anchoring by the original distance prevents a change of pitch
        # at the buried lip or where a row was added to the bend.
        mesh.uv[-1][:, 1] = np.repeat(np.r_[-.06, steps], sides + 1)
        _section(mesh, sides)
    plant.wood.append((line, thick))
    if "cut" in marks:
        _stalks(plant, line, thick, marks["cut"])


def _stalks(plant, line, thick, cut):
    """The ends of pruned fronds still on the tree, in the same spiral."""
    dice = np.random.default_rng(plant.seed)
    up = np.array([0., 1., 0.])
    count = cut["count"]
    for i in range(count):
        age = (i+.5) / count
        a = i * grow.GOLDEN + dice.uniform(-.15, .15)
        out = np.array([np.cos(a), 0., np.sin(a)])
        y = line[-1, 1] - cut["depth"] * age
        foot = np.array([np.interp(y, line[:, 1], v) for v in line.T])
        foot += out * (np.interp(y, line[:, 1], thick) - .05)
        distance = cut["length"] * (1.3 - .83 * age) * dice.uniform(.88, 1.1)
        path = np.array([foot + distance * (out*t + up*t*(1.46-.54*t)) for t in (0., .3, .7, 1.)])
        for near, mesh, sides in [(True, plant.near["wood"], 6), (False, plant.mid["wood"], 3)]:
            if not near and i % 2: continue
            plant.stem(path, [.091, .08, .061, .045], mesh, sides, tone=.72)
            # A flat sawn face with a hard rim. Its centre is the last
            # point in the path. The leading end is buried in the bole.
            rim = mesh.p[-1][-sides-1:-1]
            p = np.vstack((rim, path[-1]))
            uv = mesh.uv[-1][-sides-1:-1, 0] * (2*np.pi)
            uv = .5 + .04*np.column_stack((np.cos(uv), np.sin(uv)))
            faces = [(j, (j+1) % sides, sides) for j in range(sides)]
            mesh.add(p, _normal(path[-1] - path[-2]), np.vstack((uv, [.5, .5])), plant.data(p, .93), faces)


def blade(plant, root, turn, long, wide, angle, curl, trace, phase):
    """A folded leaf. Each station gives x, midrib y and the two margins
    on a scanned leaf. Follow its rib through the fold, including the bend
    of the rib in the scan. The distant blade shares the same outline.
    """
    x, rib, low, high = trace.T
    if len(x) < 4 or np.any(np.diff(x) <= 0) or np.any((low >= rib) | (high <= rib)):
        raise ValueError("Expected a midrib between two leaf edges")
    t = (x - x[0]) / (x[-1] - x[0])
    out = np.array([np.cos(turn), 0., np.sin(turn)])
    side = np.array([-out[2], 0., out[0]])
    # Inclination falls along the blade. The top leaves still point up.
    rise = angle - curl * (t[1:] + t[:-1]) * .5
    along = np.cos(rise)[:, None] * out + np.sin(rise)[:, None] * [0., 1., 0.]
    spine = root + np.vstack((np.zeros(3), np.cumsum(along * np.diff(t)[:, None] * long, axis=0)))
    up = _normal(np.cross(side, np.gradient(spine, axis=0)))
    y = np.stack((low, rib, high), axis=1)
    w = (y - rib[:, None]) * (wide / (high-low).max())
    p = spine[:, None] + w[..., None] * side
    p += up[:, None] * (abs(w) * (.46 - .24*t[:, None]))[..., None]
    uv = np.stack((np.broadcast_to(x[:, None], y.shape), y), axis=2)
    for near, mesh in [(True, plant.near["leaf"]), (False, plant.mid["leaf"])]:
        rows = np.arange(len(x)) if near else np.rint(np.linspace(0, len(x)-1, 4)).astype(int)
        cols = 3 if near else 2
        corners = p[rows, ::1 if near else 2]
        layout = uv[rows, ::1 if near else 2]
        normals = np.cross(np.gradient(corners, axis=1), np.gradient(corners, axis=0))
        base = (np.arange(len(rows)-1)[:, None] * cols + np.arange(cols-1)).ravel()
        faces = np.stack((base, base + 1, base + cols + 1, base, base + cols + 1, base + cols), axis=1)
        colours = plant.data(corners.reshape(-1, 3), .82, phase=phase)
        colours[:, 3] = np.repeat(t[rows] * .45, cols)
        mesh.add(corners, _normal(normals).reshape(-1, 3), layout, colours, faces)


def shoots(sheet, seed, traces):
    """A clump on a short rhizome. The oldest leaves turn out furthest."""
    plant = grow.Plant(sheet, seed)
    dice, h = plant.dice, sheet["height"]
    up = np.array([0., 1., 0.])
    for k in range(sheet["stems"]):
        turn = k * grow.GOLDEN + dice.uniform(-.3, .3)
        away = np.array([np.cos(turn), 0., np.sin(turn)])
        radius = sheet["spread"] * np.sqrt(k / sheet["stems"])
        foot = radius * away
        size = dice.uniform(.83, 1.0)
        high = size * h * .71
        lean = dice.uniform(.04, .15)
        flower = k == 0 and seed in sheet.get("flowering", [])
        line = np.linspace(0, 1.27 if flower else 1., 6)
        stalk = foot + high * (line[:, None] * up + (lean * line**2)[:, None] * away)
        for mesh, sides in [(plant.near["leaf"], 5), (plant.mid["leaf"], 3)]:
            plant.stem(stalk, np.linspace(.014, .004, 6), mesh, sides, tone=.71)
            # The writer orients wood. This shoot uses the thin leaf
            # surface, so do the same turn here.
            mesh.t[-1] = mesh.t[-1][:, [0, 2, 1]]
            # One strip of the scanned petiole also covers the shoot.
            uv = mesh.uv[-1]
            uv[:] = np.asarray(sheet["stalk_uv"]) + uv * [.003, .001]
        axis = dice.uniform(0, 2*np.pi)
        for j, step in enumerate(np.linspace(dice.uniform(.13, .27), 1., sheet["leaves"])):
            root = np.array([np.interp(step, line, col) for col in stalk.T])
            theta = axis + np.pi*j + dice.uniform(-.34, .34)
            long, wide = np.array(sheet["blade"]) * size * dice.uniform(.86, 1.10)
            trace = traces[dice.integers(len(traces))]
            blade(plant, root, theta, long, wide, .51 + step*.89, 1.10 - .71*step, trace, dice.random())
        if flower:
            # The solid bracts take the opaque surface. They rise in pairs
            # on the upper part of the same stalk and taper to a point.
            for j in range(4):
                foot = stalk[-1] - (3-j)*.013*up
                a = axis + np.pi*j
                d = np.array([np.cos(a), 0., np.sin(a)])
                tip = up * (.047 + j*.009) + d * (.043 - j*.009)
                length = np.array([0., .28, .71, 1.])
                path = foot + length[:, None]*tip + (length*(1.-length))[:, None]*d*.037
                for part, sides in [(plant.near, 5), (plant.mid, 3)]:
                    plant.stem(path, [.002, .010, .007, .0002], part["wood"], sides, tone=1.)
    return plant


def make(folder, book, recipes, details):
    """Write only new meshes. Stage their table with them before installation."""
    rows = book["plants"]
    for name, spec in details["plants"].items():
        if Path(name).name != name or not name or name in (".", ".."):
            raise ValueError("Invalid plant name")
        source = spec["source"]
        old = rows[source]
        moving = source == name
        if spec["form"] == "palm":
            # The original seeds give byte-identical fronds on an existing
            # palm. A shorter variety has its own seeds and proportions.
            sheet = {**recipes["plants"][source], **spec.get("size", {})}
            sheet["fronds"] = {**sheet["fronds"], **spec.get("fronds", {})}
            marks = {**details["barks"][sheet["bark"]], **spec["scars"]}
            sheet["stem"] = marks["flare"]
            create = partial(grow.palm, sheet, bole=partial(bole, marks=marks))
            seeds = sheet.get("seeds", [1, 2])
            row = {**old, "variants": []}
        elif spec["form"] == "shoots" and not moving:
            if spec["pixels"] <= 0 or not spec["stems"] or not spec["leaves"]:
                raise ValueError("Expected an atlas, stems and leaves")
            traces = [np.asarray(v, float) / spec["pixels"] for v in spec["blades"]]
            if not traces or any(np.any((v < 0) | (v > 1)) for v in traces):
                raise ValueError("A leaf falls outside the atlas")
            create = partial(shoots, spec, traces=traces)
            seeds = spec["seeds"]
            row = {k: old[k] for k in ("leaf", "leaf_n") if k in old}
            row.update(form="shoots", bark=None, bark_tone=spec["bloom"], variants=[])
        else:
            raise ValueError("Unknown plant form or missing source")
        if not seeds or moving and len(seeds) != len(old["variants"]):
            raise ValueError("The variants must still match the far atlas")
        for k, seed in enumerate(seeds):
            plant = create(seed)
            file = f"{name}_{k}.glb.bin"
            # Keep the shipped grove’s full precision and 32-bit indices, including the original crown.
            save(folder / file, {"near": plant.near, "mid": plant.mid}, compact=False)
            top = max(float(m.arrays()[0][:, 1].max()) for m in plant.near.values() if m.count)
            if moving:
                entry = dict(old["variants"][k])
                if entry["mesh"] != file or abs(entry["height"] - top) > .006:
                    raise ValueError(f"Unmatched crown for {name}. Rebuild the grove first.")
            else:
                entry = dict(mesh=file, far=-1, side=round(max(2*plant.reach, top)*1.04, 3),
                             height=round(top, 2), reach=round(float(plant.reach), 3))
                if spec["form"] == "palm":
                    entry["trunk_vertices"] = [len(m["wood"].p[0]) for m in (plant.near, plant.mid)]
            entry["triangles"] = [sum(m.triangles for m in part.values()) for part in (plant.near, plant.mid)]
            row["variants"].append(entry)
        rows[name] = row


def install(recipes, out):
    recipes, out = Path(recipes), Path(out)
    book = json.loads((out / "planting.json").read_text())
    details = json.loads((recipes / "borders.json").read_text())
    original = json.loads((recipes / "plants.json").read_text())
    with TemporaryDirectory(dir=out) as scratch:
        stage = Path(scratch)
        make(stage, book, original, details)
        for name in details["plants"]:
            row = book["plants"][name]
            for k in ("leaf", "leaf_n"):
                if k in row and not (out / row[k]).is_file():
                    raise ValueError("Missing leaf atlas for " + name)
            if "bark_scan" in row and not (out / row["bark_scan"][0]).is_file():
                raise ValueError("Missing bark scan for " + name)
            print(name, [v["triangles"] for v in row["variants"]])
        for mesh in stage.glob("*.glb.bin"):
            mesh.replace(out / mesh.name)
        table = stage / "planting.json"
        table.write_text(json.dumps(book, indent=1) + "\n")
        table.replace(out / table.name)


if __name__ == "__main__":
    if len(sys.argv) != 3: raise SystemExit(__doc__)
    install(*sys.argv[1:])
