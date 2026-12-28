"""A bank or a bluff beside the streets of a town, finer than the town's own ground: python3 -m tools.streets.bank PLAN.json TOWN OUT

A town knows its ground every eight metres. That is enough for streets and flattens whatever climbs twenty metres in ten. This draws one such slope out of a laser survey, in the hole that `"holes"` in changes.json leaves for it
(tools/streets/build.py), and joins it to the town along the rim.

  outline   [[x, z], ...] the ring, in the town's metres, or several of them. The same as the hole
  sheer     [[[x, z], ...], ...] lines along the rim where the survey is right and the ground ends upright: against a retaining wall, or below the edge of a road on a shelf. A wall closes the gap there.
            Everywhere else the slope comes down to the town's own ground within `meets` metres (3)
  survey    an .npz beside the plan with `height` (metres, a row to the south, bare ground), `at` (x, z of the first cell's middle), `step`, `unit` if a height is counted in something else than metres, such as .01, and if there is one `colour` (0 to 255, sRGB, for the same cells)
  step      metres between points, 1.5
  tile      squares that a game draws or leaves, 64
  wall      "#rrggbb" of those walls
  tones     ["#dark", "#light"]: colours of the survey are kept between these two, since an aerial photograph smears what is steep

OUT gets bank.glb.bin, one node a square with the slope and the walls, and bank.json with bank.bin, the heights it was drawn from, for whoever plants something there: addons/anka_world/streets/bank.gd.
"""
import json
import sys
import zlib
from pathlib import Path

import numpy as np
import shapely
from scipy import ndimage
from scipy.spatial import Delaunay
from shapely.geometry import LineString, MultiLineString, Polygon

from tools.kerbside.mesh import write
from tools.kerbside.street import ground, light


def read(raster, at, step, p, order=1):
    where = [(p[:, 1] - at[1]) / step, (p[:, 0] - at[0]) / step]
    if raster.ndim == 3: return np.stack([ndimage.map_coordinates(raster[..., k], where, order=order, mode="nearest") for k in range(3)], -1)
    return ndimage.map_coordinates(raster, where, order=order, mode="nearest")


def rim(ring, step):
    """The points of a ring, none farther from the next than `step`. Corners stay."""
    p = np.asarray(ring.coords)
    out = []
    for a, b in zip(p[:-1], p[1:]):
        n = max(1, int(np.ceil(np.hypot(*(b - a)) / step)))
        out.append(a + (b - a) * (np.arange(n) / n)[:, None])
    return np.concatenate(out)


def slope(shape, step, edges):
    """Triangles between the rim and a net of points inside it."""
    x0, z0, x1, z1 = shape.bounds
    gx, gz = np.meshgrid(np.arange(x0, x1, step), np.arange(z0, z1, step * .866))
    gx[1::2] += step / 2
    net = np.c_[gx.ravel(), gz.ravel()]
    inner = shape.buffer(-.55 * step)
    shapely.prepare(inner)
    net = net[shapely.contains_xy(inner, net[:, 0], net[:, 1])]
    p = np.concatenate([edges, net])
    f = Delaunay(p).simplices
    mid = p[f].mean(1)
    a, b, c = (p[f[:, k]] for k in range(3))
    twice = (b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (b[:, 1] - a[:, 1]) * (c[:, 0] - a[:, 0])
    f = np.where((twice > 0)[:, None], f[:, [0, 2, 1]], f)
    return p, f[shapely.contains_xy(shape.buffer(.01), mid[:, 0], mid[:, 1]) & (abs(twice) > 1e-3)]


def build(plan, town, out, beside=Path(".")):
    base, kerb = ground(town)
    top = lambda p: np.asarray(base(p[:, 0], p[:, 1]), float) + kerb
    with np.load(Path(beside) / plan["survey"]) as d: got = {k: d[k] for k in d.files}
    raster, at, cell = got["height"] * float(got.get("unit", 1)), got["at"], float(got["step"])
    if np.isnan(raster).any(): raise SystemExit("the survey has holes")
    step, side, meets = plan.get("step", 1.5), plan.get("tile", 64), plan.get("meets", 3.0)
    rings = plan["outline"] if isinstance(plan["outline"][0][0], (list, tuple)) else [plan["outline"]]
    sheer = MultiLineString([LineString(l) for l in plan["sheer"]]) if plan.get("sheer") else MultiLineString()
    dark, bright = (light(np.array([int(t[k:k + 2], 16) for k in (1, 3, 5)]) / 255) for t in plan.get("tones", ["#4d4a35", "#b59f7c"]))
    stone = light(np.array([int(plan.get("wall", "#a8a297")[k:k + 2], 16) for k in (1, 3, 5)]) / 255)
    groups, kept, walls, count, worst = {}, np.full(raster.shape, np.nan), [], 0, 0.0
    gx, gz = np.meshgrid(at[0] + np.arange(raster.shape[1]) * cell, at[1] + np.arange(raster.shape[0]) * cell)
    cells = np.c_[gx.ravel(), gz.ravel()]

    def heights(shape, p):
        """The survey's, and near a rim that is not sheer more and more the town's."""
        loose = shapely.difference(shape.exterior, sheer.buffer(.05)) if not sheer.is_empty else shape.exterior
        far = shapely.distance(loose, shapely.points(p))
        w = np.clip(1 - far / meets, 0, 1)
        w = w * w * (3 - 2 * w)
        return read(raster, at, cell, p) * (1 - w) + top(p) * w

    for ring in rings:
        shape = Polygon(ring)
        if not shape.is_valid: raise SystemExit("the outline crosses itself")
        edges = rim(shape.exterior, step)
        p, f = slope(shape, step, edges)
        y = heights(shape, p)
        v = np.c_[p[:, 0], y, p[:, 1]]
        n = np.zeros_like(v)
        face = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
        for k in range(3): np.add.at(n, f[:, k], face)
        n /= np.maximum(np.linalg.norm(n, axis=1), 1e-9)[:, None]
        if (n[:, 1] < 0).mean() > .5: raise SystemExit("the slope lies on its face")
        tone = np.tile((dark + bright) / 2, (len(p), 1))
        if "colour" in got: tone = np.clip(light(np.clip(read(got["colour"].astype(float), at, cell, p) / 255, 0, 1)), dark, bright)
        shapely.prepare(shape)
        inside = shapely.contains_xy(shape, cells[:, 0], cells[:, 1])
        kept.ravel()[inside] = heights(shape, cells[inside])
        key = np.floor(p[f].mean(1) / side).astype(int)
        for k in np.unique(key, axis=0):
            mine = f[(key == k).all(1)]
            used, turn = np.unique(mine, return_inverse=True)
            groups.setdefault("t_%d_%d" % tuple(k), []).append(("bank", v[used], n[used], None, turn.reshape(-1, 3), np.c_[tone[used], np.ones(len(used))]))
            count += len(mine)
        # Upright walls between the town and a rim that keeps its own height.
        ends = np.roll(edges, -1, 0)
        level, own = top(edges), y[:len(edges)]
        is_sheer = shapely.distance(sheer, shapely.points((edges + ends) / 2)) < .1 if not sheer.is_empty else np.zeros(len(edges), bool)
        worst = max(worst, float(abs(level - own)[~(is_sheer | np.roll(is_sheer, 1))].max(initial=0)))
        cut = {}
        for i in np.flatnonzero(is_sheer):
            j = (i + 1) % len(edges)
            low, high = np.minimum(level[[i, j]], own[[i, j]]) - .15, np.maximum(level[[i, j]], own[[i, j]])
            if (high - low).max() < .2: continue
            a, b = edges[i], edges[j]
            q = np.array([[a[0], low[0], a[1]], [b[0], low[1], b[1]], [b[0], high[1], b[1]], [a[0], high[0], a[1]]])
            out_ = np.array([b[1] - a[1], 0, a[0] - b[0]]) / max(np.hypot(*(b - a)), 1e-9)
            # It is seen from the lower side.
            if shape.contains(shapely.Point((a + b) / 2 + out_[[0, 2]] * .2)) == (own[i] + own[j] > level[i] + level[j]): out_ = -out_
            f_ = np.array([[0, 1, 2], [0, 2, 3]])
            if np.dot(np.cross(q[1] - q[0], q[2] - q[0]), out_) < 0: f_ = f_[:, ::-1]
            cut.setdefault("t_%d_%d" % tuple(np.floor((a + b) / 2 / side).astype(int)), []).append((q, np.tile(out_, (4, 1)), f_))
            walls.append([*a, *b, float(high.max()), float(low.min())])
        for name, rows in cut.items():
            many = np.concatenate([r[0] for r in rows])
            groups.setdefault(name, []).append(("bank.wall", many, np.concatenate([r[1] for r in rows]), None, np.concatenate([r[2] + 4 * k for k, r in enumerate(rows)]), np.c_[np.tile(stone, (len(many), 1)), np.ones(len(many))]))
    # Two rings may share a square: one surface for each finish.
    for name, rows in groups.items():
        joined = {}
        for finish, *row in rows: joined.setdefault(finish, []).append(row)
        groups[name] = [(finish, np.concatenate([r[0] for r in some]), np.concatenate([r[1] for r in some]), None,
                         np.concatenate([r[3] + o for r, o in zip(some, np.r_[0, np.cumsum([len(r[0]) for r in some])[:-1]].astype(int))]), np.concatenate([r[4] for r in some])) for finish, some in joined.items()]
    out = Path(out)
    out.mkdir(parents=True, exist_ok=True)
    size = write(out / "bank.glb.bin", groups)
    low = float(np.nanmin(kept)) - .01
    raw = np.where(np.isnan(kept), 0, np.rint((kept - low) * 100)).astype("<u2").tobytes()
    (out / "bank.bin").write_bytes(zlib.compress(raw, 9))
    (out / "bank.json").write_text(json.dumps({"version": 1, "made": "atum-world tools/streets/bank", "at": [round(float(v), 3) for v in at], "step": cell, "columns": kept.shape[1], "rows": kept.shape[0], "low": round(low, 3),
                                               "bytes": len(raw), "walls": [[round(float(v), 2) for v in w] for w in walls]}, separators=(",", ":")) + "\n")
    return {"triangles": count, "squares": len(groups), "walls": len(walls), "bytes": size, "rim_off": round(worst, 3)}


if __name__ == "__main__":
    if len(sys.argv) != 4: raise SystemExit(__doc__)
    print(build(json.loads(Path(sys.argv[1]).read_text()), sys.argv[2], sys.argv[3], Path(sys.argv[1]).parent))
