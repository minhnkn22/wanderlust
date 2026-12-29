"""Whether a car gets past what stands beside the lanes: trunks, posts, hedges, walls, parked cars.

    python3 -m tools.streets.envelope TOWN SOLID.npz [BEFORE_TOWN BEFORE_SOLID.npz]     # the lanes that lost room, against what the file knows or against an earlier town

A town knows its houses, and `swept` in network.json is the room between them. What else is solid is set into the town afterwards, against the asphalt that lay there then. When a street moves, it runs into it.
So whoever sets something asks `Way` for a place beside the cars, and whoever builds a town again has it look at what stands there: `stands` in its rules names a SOLID.npz, which `save` writes.
Solid things are walls here, rows of x, z, x, z as addons/anka_world/streets/footing.gd keeps them, and `posts`, `boxes` and `ribbon` make the same walls of them as that file and its callers do.
"""
import json
import sys
from pathlib import Path

import numpy as np
import shapely

from .town import bodies

# Half of a wide car, 1.95 m without its mirrors.
HALF = 0.975
FAR = 3.0


def posts(rows):
    """Trunks, posts and columns, x, z and how thick: each a cross of two short walls."""
    x, z, r = np.asarray(rows, float).reshape(-1, 3).T * [[1], [1], [0.5]]
    return np.concatenate([np.stack([x - r, z, x + r, z], 1), np.stack([x, z - r, x, z + r], 1)])


def boxes(rows):
    """Parked cars and benches: x, z, how wide, how long, and how far they are turned to the left."""
    out = []
    for x, z, wide, long, turn in rows:
        c, s = np.cos(turn), np.sin(turn)
        ring = [(x + a * wide / 2 * c + b * long / 2 * s, z - a * wide / 2 * s + b * long / 2 * c) for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        out += [[*ring[i], *ring[i - 3]] for i in range(4)]
    return np.array(out, float).reshape(-1, 4)


def ribbon(line, wide, part=0.42):
    """A hedge: a wall round it, that far to both sides of its line."""
    p = np.asarray(line, float)
    way = np.array([p[min(i + 1, len(p) - 1)] - p[max(i - 1, 0)] for i in range(len(p))])
    side = np.stack([way[:, 1], -way[:, 0]], 1) / np.maximum(np.hypot(*way.T), 1e-9)[:, None] * np.asarray(wide, float)[:, None] * part
    ring = np.concatenate([p + side, (p - side)[::-1]])
    return np.concatenate([ring, np.roll(ring, -1, 0)], 1)


def flat(rows):
    """The points of lanes from above, whether they come out of network.json or are still being made."""
    return [np.asarray(r["points"], float).reshape(-1, 3)[:, [0, 2]] if np.ndim(r["points"]) == 1 else np.asarray(r["points"], float) for r in rows]


def along(rows):
    """The middle lines of a car on all lanes and turns, and whose each of them is. Round a turn the car comes out of the lane before it."""
    lines, none, out, of = flat(rows), np.zeros((0, 2)), [], []
    for k, r in enumerate(rows):
        if np.ptp(lines[k], 0).max() < 1e-6: continue
        some = bodies(lines[r["from"]], lines[k], lines[r["next"][0]]) if "junction" in r else bodies(none, lines[k], none)
        out.append(some)
        of.append(np.full(len(some), k))
    return np.concatenate(out), np.concatenate(of)


def rooms(rows, walls):
    """For each lane how far the middle line of a car stays from anything solid, 3 m at the most, and which wall it is, -1 for none."""
    out, which = np.full(len(rows), FAR), np.full(len(rows), -1)
    if not len(walls): return out, which
    lines, of = along(rows)
    (k, wall), far = shapely.STRtree(shapely.linestrings(np.asarray(walls, float)[:, :4].reshape(-1, 2, 2))).query_nearest(lines, max_distance=FAR, return_distance=True, all_matches=False)
    order = np.argsort(-far, kind="stable")
    out[of[k[order]]], which[of[k[order]]] = far[order], wall[order]
    return out, which


def marks(rows):
    """Where a lane lies and which way it goes, for numbers change with every build and places hardly do."""
    lines = flat(rows)
    a, b = np.array([l[0] for l in lines]), np.array([l[-1] for l in lines])
    way = (b - a) / np.maximum(np.hypot(*(b - a).T), 1e-6)[:, None]
    return np.column_stack([(a + b) / 2, way * 3, np.array(["junction" in r for r in rows]) * 50.0])


def twins(now, then, far=4.0):
    """Which of the marks of another town each of these is, -1 for none."""
    out = np.full(len(now), -1)
    if not len(now) or not len(then): return out
    k, at = shapely.STRtree(shapely.points(then[:, :2])).query(shapely.points(now[:, :2]), predicate="dwithin", distance=far)
    off = np.linalg.norm(now[k] - then[at], axis=1)
    for i in np.argsort(-off, kind="stable"):
        if off[i] < far: out[k[i]] = at[i]
    return out


def name(row): return f"{row['name'] or 'unnamed'} (lane {row['id']}{', a turn' if 'junction' in row else ''})"


def tight(rows, walls, half=HALF):
    """The lanes on which a car touches something: their marks, and the room that is left. `known` for a later look."""
    far, _ = rooms(rows, walls)
    return np.column_stack([marks(rows), far])[far < half]


def _limits(rows, known, half, least):
    was = np.full(len(rows), half)
    if known is not None and len(known):
        at = twins(marks(rows), known[:, :5])
        was[at >= 0] = known[at[at >= 0], 5]
    return was, np.where(was < half, was - least, half)


def blocked(rows, walls, known=None, half=HALF, least=0.02):
    """Lanes on which a car touches something that stands there, the worst first: number, room, the room that it had, and which wall. Those that were `known` before count only if they have less now:
    a car parked in a lane closes it (traffic.gd, `stand`), and a gate that nobody drew is a wall."""
    far, which = rooms(rows, walls)
    was, limits = _limits(rows, known, half, least)
    return [(int(k), float(far[k]), float(was[k]), int(which[k])) for k in np.argsort(far, kind="stable") if far[k] < limits[k]]


def sentences(rows, walls, kinds, found, half=HALF):
    return [f"{name(rows[k])} has {far:.2f} m beside the middle of a car, which needs {half}" + (f" and had {was:.2f}" if was < half else "") + f": {kinds[w]} at {np.round((walls[w][:2] + walls[w][2:4]) / 2, 1).tolist()}" for k, far, was, w in found]


class Way:
    """Where cars drive, for whoever sets something solid."""

    def __init__(self, rows):
        self.rows = rows
        self.lines, self.lanes = along(rows)
        self.tree = shapely.STRtree(self.lines)

    def obstructions(self, walls, known=None, half=HALF, least=0.02):
        """Indices of all walls that take space from passing cars, including several on one lane.

        Reuse the swept paths when placing each group of props. Each side of a
        box from boxes() is a wall. Use index // 4 to recover the box number.
        """
        if not len(walls): return np.empty(0, dtype=int)
        segments = shapely.linestrings(np.asarray(walls, float)[:, :4].reshape(-1, 2, 2))
        wall, step = self.tree.query(segments, predicate="dwithin", distance=half)
        if not len(wall): return wall
        _, limits = _limits(self.rows, known, half, least)
        distance = shapely.distance(segments[wall], self.lines[step])
        return np.unique(wall[distance < limits[self.lanes[step]]])

    def far(self, at):
        """How far places are from the middle line of the nearest car, 9 m at the most."""
        at, out = np.asarray(at, float).reshape(-1, 2), np.full(np.size(at) // 2, 9.0)
        (k, _), far = self.tree.query_nearest(shapely.points(at), max_distance=9.0, return_distance=True, all_matches=False)
        out[k] = far
        return out

    def aside(self, at, thick, free=None, spare=0.1, most=3.4, half=HALF):
        """The nearest place where a post so thick stands beside the cars, the place itself if it does, None if there is none within `most`. `free` says of places whether something may stand there."""
        at, need = np.asarray(at, float), half + thick / 2 + spare
        if self.far(at)[0] >= need: return at
        turn = np.arange(0, 2 * np.pi, np.pi / 24)
        ring = np.concatenate([at + d * np.c_[np.cos(turn), np.sin(turn)] for d in np.arange(0.1, most + 0.05, 0.1)])
        ok = np.ones(len(ring), bool) if free is None else np.asarray(free(ring), bool)
        ok[ok] = self.far(ring[ok]) >= need
        return ring[ok.argmax()] if ok.any() else None


def save(file, parts, known=None):
    """What stands in a town: walls by what they are, to a sixty-fourth of a metre, for `stands` in the rules of its build. `known` as `tight` has them."""
    names = [n for n, w in parts.items() if len(w)]
    walls = np.concatenate([np.asarray(parts[n], float)[:, :4] for n in names] or [np.zeros((0, 4))])
    np.savez_compressed(file, walls=(np.round(walls * 64) / 64).astype("<f4"), names=np.array(names or [""]), kind=np.repeat(np.arange(len(names)), [len(parts[n]) for n in names]).astype("u1"),
                        known=np.zeros((0, 6), "<f4") if known is None else np.asarray(known, "<f4"))


def read(file):
    """Walls, what each of them is, and the lanes that were known to be tight."""
    with np.load(file) as d: return d["walls"].astype(float), d["names"][d["kind"]], d["known"].astype(float)


if __name__ == "__main__":
    lanes = lambda town: json.loads((Path(town) / "network.json").read_text())["lanes"]
    rows, (walls_, kinds_, known_) = lanes(sys.argv[1]), read(sys.argv[2])
    if len(sys.argv) > 4: known_ = tight(lanes(sys.argv[3]), read(sys.argv[4])[0])
    bad = blocked(rows, walls_, known_)
    print(f"{len(rows)} lanes and turns, {len(walls_)} walls, {len(known_)} lanes known to be tight, {len(bad)} worse", *sentences(rows, walls_, kinds_, bad), sep="\n  ")
    sys.exit(len(bad) > 0)
