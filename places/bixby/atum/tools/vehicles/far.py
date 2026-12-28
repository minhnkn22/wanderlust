"""A light copy of a finished car, for traffic some way off.

    python3 -m tools.vehicles.far assets/cars/model_y [TRIANGLES]      from the root of this repository
    python3 -m tools.vehicles.far assets/bikes/vinfast_evo200 2500 --small 45 --worst 20 --paint 6 --without disc,groove,thread,screen --loose --keep bar_black,bar_gloss

Reads body.glb.bin and writes two copies beside it. plain.glb.bin has some 2000 triangles, for a car a few pixels high.
far.glb.bin has the same parts and finishes, without what nobody sees from outside, and the rest thinned until
the whole is below TRIANGLES (6000 if not said) or 15 mm off. Paint and glass are never more than 4 mm off, for a dent in them shows as far as a car does.
If it says that it has more triangles than you asked for, the car has many loose small pieces: let its recipe drop some. A car whose maker drew its own
far copy needs none of this.

A scooter is all small pieces, and there are many in a street. `--small` leaves out separate pieces that are no longer than so many millimetres, such as
bolts and letters. `--worst` and `--paint` allow more than 15 and 4 mm. `--without` names finishes to leave out. `--loose` lets shapes with holes, such as
spoked wheels, close them where that saves triangles. Paint, glass and lamps keep theirs.
`--keep` names nodes that may move by 2.5 mm at most, such as the stalks of mirrors, which would leave the mirrors in the air.
"""
import json
import struct
import sys
from pathlib import Path

import meshoptimizer as mo
import numpy as np

from .pack import glb, thin

TYPES = {5121: np.uint8, 5123: np.uint16, 5125: np.uint32, 5126: np.float32}
WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}


def rows(path):
    """(part, finish, vertices, normals, triangles, openness) for each node of a file that pack.py wrote."""
    raw = Path(path).read_bytes()
    n = struct.unpack("<I", raw[12:16])[0]
    plan, data = json.loads(raw[20:20 + n]), raw[28 + n:]

    def read(i):
        a = plan["accessors"][i]
        view = plan["bufferViews"][a["bufferView"]]
        kind = np.dtype(TYPES[a["componentType"]])
        out = np.frombuffer(data, kind, a["count"] * WIDE[a["type"]], view.get("byteOffset", 0) + a.get("byteOffset", 0))
        return out.reshape(a["count"], -1) if WIDE[a["type"]] > 1 else out

    for node in plan["nodes"]:
        if "mesh" not in node: continue
        part, finish = node["name"].split("_")[:2]
        one = plan["meshes"][node["mesh"]]["primitives"][0]
        at = one["attributes"]
        seen = read(at["COLOR_0"])[:, 0] / 255 if "COLOR_0" in at else np.ones(len(read(at["POSITION"])))
        yield part, finish, read(at["POSITION"]), read(at["NORMAL"]), read(one["indices"]).reshape(-1, 3).astype(np.uint32), seen.astype(np.float32)


def seen_outside(all_, sheet, cell=0.012, count=3_000_000):
    """Only the triangles that show from one of 25 sides, with dark glass and without the clear covers of lamps, as distant.gd draws it."""
    looks = sheet["finishes"]
    clear = [looks[r[1]]["kind"] == "glass" and (looks[r[1]].get("lamp") or looks[r[1]].get("passes", 0) > 0.8) for r in all_]
    corners = np.concatenate([r[2][r[4]] for r, off in zip(all_, clear) if not off])
    size = np.linalg.norm(np.cross(corners[:, 1] - corners[:, 0], corners[:, 2] - corners[:, 0]), axis=1)
    dice = np.random.default_rng(1)
    of = np.concatenate([np.arange(len(corners)), dice.choice(len(corners), count, p=size / size.sum())])
    a, b = dice.random((2, len(of)))
    a, b = np.where(a + b > 1, 1 - a, a), np.where(a + b > 1, 1 - b, b)
    points = corners[of, 0] + (corners[of, 1] - corners[of, 0]) * a[:, None] + (corners[of, 2] - corners[of, 0]) * b[:, None]
    shows = np.zeros(len(corners), bool)
    for turn, up in [(t, u) for u in (3, 25, 55) for t in range(0, 360, 45)] + [(0, 90)]:
        t, u = np.radians(turn), np.radians(up)
        way = np.array([np.sin(t) * np.cos(u), np.sin(u), np.cos(t) * np.cos(u)])
        x = np.array([np.cos(t), 0, -np.sin(t)])
        y = np.cross(way, x)
        at = np.c_[points @ x, points @ y] / cell
        at = (at - at.min(0)).astype(int)
        key = at[:, 0] * (at[:, 1].max() + 1) + at[:, 1]
        near = points @ way
        top = np.full(key.max() + 1, -np.inf)
        np.maximum.at(top, key, near)
        shows[of[near > top[key] - cell * 1.5]] = True
    out, first = [], 0
    for r, off in zip(all_, clear):
        if off: continue
        keep = shows[first:first + len(r[4])]
        first += len(r[4])
        if keep.any(): out.append((*r[:4], r[4][keep], r[5]))
    return out


def large(all_, small):
    """Without separate pieces shorter than `small`. Lamps stay: they are what is seen of a bike at night."""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components

    out = []
    for part, finish, v, n, f, seen in all_:
        _, at = np.unique(np.round(v / 1e-4), axis=0, return_inverse=True)
        t = at.ravel()[f]
        i = np.r_[t[:, 0], t[:, 1]]
        _, piece = connected_components(coo_matrix((np.ones(len(i)), (i, np.r_[t[:, 1], t[:, 2]])), shape=(at.max() + 1,) * 2), directed=False)
        of = piece[t[:, 0]]
        low, high = np.full((of.max() + 1, 3), np.inf), np.full((of.max() + 1, 3), -np.inf)
        for k in range(3):
            np.minimum.at(low, of, v[f[:, k]])
            np.maximum.at(high, of, v[f[:, k]])
        keep = (np.linalg.norm(high - low, axis=1) > small)[of]
        if keep.any() or finish.startswith(("turn", "tail", "beam", "drl", "brake")): out.append((part, finish, v, n, f[keep] if keep.any() else f, seen))
    return out


def sloppy(v, i, error):
    """Thinning that does not mind holes: spokes grow together where nobody could tell them apart."""
    size = float(np.ptp(v, axis=0).max())
    out = np.zeros(len(i), np.uint32)
    n = mo.simplify_sloppy(out, i, v.astype(np.float32), target_index_count=max(36, len(i) // 12 * 3), target_error=error / size)
    return out[:n]


def directions(all_, count=600_000):
    """Points all over each part and finish with the way the whole car faces there, and how open it is: {(part, finish): (tree, normals, openness)}, for `facing`."""
    from scipy.spatial import cKDTree

    dice = np.random.default_rng(2)
    corners = {}
    for part, finish, v, n, f, seen in all_: corners.setdefault((part, finish), []).append((v[f], n[f], seen[f]))
    corners = {name: [np.concatenate(some) for some in zip(*lot)] for name, lot in corners.items()}
    sizes = {name: np.linalg.norm(np.cross(v[:, 1] - v[:, 0], v[:, 2] - v[:, 0]), axis=1) for name, (v, _, _) in corners.items()}
    total = sum(size.sum() for size in sizes.values())
    out = {}
    for name, (v, n, seen) in corners.items():
        size = sizes[name]
        if size.sum() <= 0: continue
        of = dice.choice(len(v), max(200, int(count * size.sum() / total)), p=size / size.sum())
        a, b = dice.random((2, len(of), 1))
        a, b = np.where(a + b > 1, 1 - a, a), np.where(a + b > 1, 1 - b, b)
        way = n[of, 0] * (1 - a - b) + n[of, 1] * a + n[of, 2] * b
        out[name] = cKDTree(v[of, 0] * (1 - a - b) + v[of, 1] * a + v[of, 2] * b), way / np.maximum(np.linalg.norm(way, axis=1, keepdims=True), 1e-9), \
            seen[of, 0] * (1 - a - b)[:, 0] + seen[of, 1] * a[:, 0] + seen[of, 2] * b[:, 0]
    return out


def facing(at, face, tree, ways, open_, plain=False, near=24):
    """The direction at each corner (triangles, 3, 3) and its openness (triangles, 3): those of the whole car's surface close by, of those places only that face as the triangle does.

    A thinned corner lies in a gap between two panels as often as not, or on the rounded edge of one, and the one normal it kept may be the gap's, and so may the
    shade: then a door looks dented and dark at its edge from ten metres. So the car is asked a little inside the triangle, and the triangles around a corner then agree on one direction.
    """
    inside = at.mean(1, keepdims=True) - at
    long = np.linalg.norm(inside, axis=2, keepdims=True)
    ask = at + inside * np.minimum(0.3, 0.05 / np.maximum(long, 1e-9))
    far, which = tree.query(ask.reshape(-1, 3), near, distance_upper_bound=0.2 if plain else 0.04)
    there = np.isfinite(far)
    some = ways[np.where(there, which, 0)]
    out = np.repeat(face, 3, axis=0)
    for least in (0.4, 0.8) if plain else (0.7, 0.9):
        like = there & (np.einsum("ijk,ik->ij", some, out) > least)
        sum_ = (some * like[..., None]).sum(1)
        long = np.linalg.norm(sum_, axis=1, keepdims=True)
        out = np.where(long > 0.5, sum_ / np.maximum(long, 1e-9), out)
    light = (open_[np.where(there, which, 0)] * like).sum(1) / np.maximum(like.sum(1), 1)
    light = np.where(like.any(1), light, 1.0)
    size = np.repeat(np.linalg.norm(np.cross(at[:, 1] - at[:, 0], at[:, 2] - at[:, 0]), axis=1), 3)
    _, place = np.unique(np.round(at.reshape(-1, 3) / 1e-4), axis=0, return_inverse=True)
    order = np.argsort(place.ravel(), kind="stable")
    agreed, lit = out.copy(), light.copy()
    for some in np.split(order, np.flatnonzero(np.diff(place.ravel()[order])) + 1):
        like = out[some] @ out[some].T > (0.6 if plain else 0.85)
        much = like * size[some] + np.eye(len(some)) * 1e-12
        agreed[some] = much @ out[some]
        lit[some] = much @ light[some] / much.sum(1)
    return (agreed / np.maximum(np.linalg.norm(agreed, axis=1, keepdims=True), 1e-20)).reshape(-1, 3, 3), lit.reshape(-1, 3).astype(np.float32)


def joined(all_):
    """All doors in one, all wheels in one: from so far off nothing opens and nothing turns."""
    lots = {}
    for part, finish, v, n, f, seen in all_: lots.setdefault((part.split("-")[0], finish), []).append((v, n, f, seen))
    out = []
    for (part, finish), lot in lots.items():
        first = np.cumsum([0] + [len(q[0]) for q in lot])
        f = np.concatenate([q[2] + k for q, k in zip(lot, first)]).astype(np.uint32)
        out.append((part, finish, np.concatenate([q[0] for q in lot]), np.concatenate([q[1] for q in lot]), f, np.concatenate([q[3] for q in lot])))
    return out


def slim(all_, error, fine=(), paint=0.004, loose=(), lamps=(), keep=(), ways=None, plain=False):
    out = []
    for part, finish, v, n, f, seen in all_:
        off = min(error, paint) if finish in fine or finish in lamps else error
        if part + "_" + finish in keep: off = min(off, 0.0025)
        # Corners of one place are one, or every seam between two directions stays as it is.
        _, first, back = np.unique(np.round(v / 1e-4), axis=0, return_index=True, return_inverse=True)
        i = thin(v[first].copy(), n[first].copy(), back.ravel()[f].astype(np.uint32).copy(), seen[first].copy(), off, 0.02 * min(1.0, off / 0.01), 0.0, 0 if finish in lamps else mo.SIMPLIFY_PRUNE)
        if loose and finish not in loose and part + "_" + finish not in keep and len(i) > 180: i = sloppy(v[first].copy(), i.copy(), off)
        i = i.reshape(-1, 3)
        i = i[(i[:, 0] != i[:, 1]) & (i[:, 1] != i[:, 2]) & (i[:, 0] != i[:, 2])]
        if not len(i): continue
        v_, n_, s_ = v[first][i], n[first][i], seen[first][i]
        # Large triangles show their own direction where a corner's is far off it.
        face = np.cross(v_[:, 1] - v_[:, 0], v_[:, 2] - v_[:, 0])
        face /= np.maximum(np.linalg.norm(face, axis=1, keepdims=True), 1e-12)
        # The order of its corners says where a triangle faces. The normals that its corners kept may be those of a gap and say otherwise.
        if ways and (part, finish) in ways: n_, s_ = facing(v_, face, *ways[part, finish], plain)
        else:
            face *= np.where((n_ * face[:, None]).sum((1, 2)) < 0, -1, 1)[:, None]
            n_ = np.where(((n_ * face[:, None]).sum(2) < 0.6)[..., None], face[:, None], n_)
        v_, n_, s_ = v_.reshape(-1, 3), n_.reshape(-1, 3), s_.ravel()
        _, one, again = np.unique(np.c_[np.round(v_, 4), np.round(n_, 2)], axis=0, return_index=True, return_inverse=True)
        out.append((part, finish, v_[one], n_[one], again.reshape(-1, 3), None, s_[one], None))
    return out


def main(folder, most=6000, small=0.0, worst=0.015, paint=0.004, without=(), loose=False, keep=()):
    whole = list(rows(Path(folder) / "body.glb.bin"))
    sheet = json.loads((Path(folder) / "sheet.json").read_text())
    outside = seen_outside(whole, sheet)
    if small: outside = large(outside, small)
    outside = [r for r in outside if r[1] not in without]
    fine = {name for name, row in sheet["finishes"].items() if row["kind"] in ("paint", "glass")}
    lamps = {name for name, row in sheet["finishes"].items() if row["kind"] == "lamp"} if small else set()
    whole_ones = fine | lamps if loose else ()
    low, high = 0.0005, worst
    for _ in range(8):
        middle = (low * high) ** 0.5
        if sum(len(r[4]) for r in slim(outside, middle, fine, paint, whole_ones, lamps, keep)) > most: low = middle
        else: high = middle
    made = slim(outside, high, fine, paint, whole_ones, lamps, keep, directions(outside))
    size = glb(made, str(Path(folder) / "far.glb.bin"))
    # For a car a few pixels high. An engine that thins the copy itself takes the wheels first.
    few = joined(large(outside, 0.2))
    plain = slim(few, 0.08, fine, 0.03, fine | lamps, (), (), directions(few), True)
    glb(plain, str(Path(folder) / "plain.glb.bin"))
    print(f"{folder}: {sum(len(r[4]) for r in whole)} triangles, {sum(len(r[4]) for r in outside)} of them outside, to {sum(len(r[4]) for r in made)}, {high * 1000:.1f} mm off, {size // 1024} KB; {sum(len(r[4]) for r in plain)} in the plain one")


if __name__ == "__main__":
    import argparse
    a = argparse.ArgumentParser()
    a.add_argument("folder")
    a.add_argument("most", type=int, nargs="?", default=6000)
    a.add_argument("--small", type=float, default=0.0)
    a.add_argument("--worst", type=float, default=15.0)
    a.add_argument("--paint", type=float, default=4.0)
    a.add_argument("--without", type=lambda q: q.split(","), default=[])
    a.add_argument("--loose", action="store_true")
    a.add_argument("--keep", type=lambda q: q.split(","), default=[])
    a = a.parse_args()
    main(a.folder, a.most, a.small / 1000, a.worst / 1000, a.paint / 1000, a.without, a.loose, a.keep)
