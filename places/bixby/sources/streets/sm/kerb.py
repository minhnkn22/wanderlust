"""How far a place is inside the asphalt of the town that is drawn, and where somebody steps back to who stands in it. The laser and the map of the kerbs differ by a metre here and there: a pole,
a mast or a trunk that was measured keeps its place, unless the drawn asphalt runs over it. Used by street.py and plants.py; WORK/lanes.npz comes from plants.py (`lanes`)."""
import json
import os
from pathlib import Path

import numpy as np
import shapely
from scipy import ndimage


def edges(file):
    with np.load(file) as d: road, at = d["road"], d["at"]
    far = np.where(road, ndimage.distance_transform_edt(road) - .5, .5 - ndimage.distance_transform_edt(~road))

    def edge(p):
        p = np.asarray(p, float)
        v = ndimage.map_coordinates(far, [np.atleast_1d(p[..., 1] - at[1]), np.atleast_1d(p[..., 0] - at[0])], order=1, mode="nearest")
        return v if p.ndim > 1 else float(v[0])
    return edge


def aside(p, edge, behind=.35, most=3.4):
    """The nearest place that far behind the kerb. Where that is further than `most`, as on an island nobody drew, the place itself."""
    p = np.asarray(p, float)
    if edge(p) <= -behind + .1: return p
    turn = np.arange(0, 2 * np.pi, np.pi / 24)
    for d in np.arange(.1, most, .1):
        ring = p + d * np.c_[np.cos(turn), np.sin(turn)]
        e = edge(ring)
        if e.min() <= -behind: return ring[e.argmin()]
    return p


class Beside:
    """Where something solid stands in no car's way: beside what the body of a wide car sweeps on any lane or turn, on ground that nobody drives on, and on the same side of every wall as before.
    `edge` above knows the asphalt to a metre and no car; a corner is cut by half a metre more than it shows."""

    def __init__(self):
        from tools.streets import envelope, gardens
        game = Path(os.environ.get("GAME", Path(__file__).resolve().parents[3] / "game/data/story")) / "sm"
        self.way = envelope.Way(json.loads((game / "network.json").read_text())["lanes"])
        self.kinds = gardens.Kinds(game)
        self.walls = shapely.STRtree(shapely.linestrings(np.fromfile(game / "walls.bin", "<f4").reshape(-1, 5)[:, :4].astype(float).reshape(-1, 2, 2)))
        self.road = [n for n in self.kinds.names if n in ("road", "concrete_road", "zebra", "zebra_yellow", "bike_green") or n.startswith("line_")]
        self.moved, self.none = [], []

    def __call__(self, at, thick, most=3.4):
        """The place itself, or the nearest that will do, or None."""
        at = np.asarray(at, float)

        def free(p):
            out = ~np.isin(self.kinds(*p.T), [*self.road, ""])
            out[np.unique(self.walls.query(shapely.linestrings(np.stack([np.broadcast_to(at, p.shape), p], 1)), predicate="intersects")[0])] = False
            return out
        to = self.way.aside(at, thick, free, most=most)
        if to is None: self.none.append(at.round(1).tolist())
        elif to is not at: self.moved.append(float(np.hypot(*(to - at))))
        return to

    def park(self, at, yaw, wide, long, most=.7):
        """A parked car that reaches into a car's way moves over to the kerb, as far as its own asphalt goes. The laser and the drawn street differ by a hand here and there. One that stands in the lane
        for good closes it, as traffic.gd knows, and moves by a hand at the most. Whether it is out of the way now, and where it stands."""
        at, over, way = np.asarray(at, float), np.array([np.cos(yaw), -np.sin(yaw)]), np.array([-np.sin(yaw), -np.cos(yaw)])

        def box(p, a, b): return np.array([p + over * (a * i) + way * (b * j) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
        room = lambda p: self.way.tree.query_nearest(shapely.Polygon(box(p, wide / 2, long / 2)), max_distance=9.0, return_distance=True, all_matches=False)[1].min(initial=9.0)
        road = lambda p: int(np.isin(self.kinds(*box(p, wide / 2 - .15, long / 2 - .5).T), self.road).sum())
        if room(at) >= 1.0: return True, at
        best = room(at), at
        for d in np.arange(.05, most, .05):
            for side in (1, -1):
                to = at + over * d * side
                if road(to) < road(at): continue
                if room(to) >= 1.0: return True, to
                if d < .21 and room(to) > best[0]: best = room(to), to
        return False, best[1]

    def told(self): return f"{len(self.moved)} stood in the way of a car and stepped aside, by up to {max(self.moved, default=0):.1f} m; {len(self.none)} found no place" + (f": {self.none[:6]}" if self.none else "")


class Cycling:
    """The green cycle lanes of the traced streets and their kerbs: a car parked between the two keeps off the lane, as far as the kerb leaves it room."""
    GAP = .15            # metres between a tyre and the kerb

    def __init__(self, traced, plane, along):
        green, kerbs = [], []
        for one in traced["streets"]:
            line = along([plane.metres(*q) if abs(q[0]) > 90 else q for q in one["line"]])
            green += [line.ring(p["ring"]) for p in one["paint"] if p["finish"] == "bike_green" and "ring" in p]
            kerbs += [shapely.LineString(line.run([q for q in one["kerbs"][k] if q[1] is not None])) for k in ("left", "right")]
        self.green, self.kerbs = shapely.unary_union(green), shapely.unary_union(kerbs)

    def off(self, at, yaw, wide, long):
        """Where it stands then: never further out into the road, only towards the kerb that is nearer."""
        at, over, way = np.asarray(at, float), np.array([np.cos(yaw), -np.sin(yaw)]), np.array([-np.sin(yaw), -np.cos(yaw)])
        box = lambda p: shapely.Polygon([p + over * (wide / 2 * i) + way * (long / 2 * j) for i, j in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
        best = box(at).intersection(self.green).area, at
        if best[0] < .05: return at
        side = min((1, -1), key=lambda s: box(at + over * .3 * s).distance(self.kerbs))
        for d in np.arange(.05, 1.2, .05):
            to = at + over * d * side
            if box(to).distance(self.kerbs) < self.GAP: break
            on = box(to).intersection(self.green).area
            if on < best[0] - .01: best = on, to
        return best[1]


def outlines(one, more=0.0):
    """The parts of a house in houses_measured.json, each with the ring that it stands on, so many metres wider."""
    c, s = np.cos(one["yaw"]), np.sin(one["yaw"])
    for p in one["parts"]:
        a, b, e, g = np.array(p["box"]) + (-more, -more, more, more)
        yield p, [(one["at"][0] + u * c + v * s, one["at"][1] - u * s + v * c) for u, v in ((a, b), (e, b), (e, g), (a, g))]


def garden_walls(pieces):
    """The pieces of wall that bounds.py found, without those that are none. A garden wall goes along a yard: what touches no other piece, is shorter than 5 m and higher than a parapet was a van,
    a cabinet or a clipped bush on the day of the flight, and drawn it is a grey board on the pavement. street.py tells the cars, homes.py draws them and keeps the paths clear of them."""
    if not pieces: return []
    lines = shapely.linestrings([[w["from"], w["to"]] for w in pieces])
    return [w for i, w in enumerate(pieces) if w["high"] <= 1.2 or shapely.length(lines[i]) >= 5 or (np.delete(shapely.distance(lines, lines[i]), i) <= 1).any()]


def on_yards(pieces, beside, rails, stops=()):
    """The garden walls that bound a yard, for the stretches where nobody looked at each: not those less than 1 m from where cars drive (a van, a barrier) or at a bus stop (its shelter), not those off the ground
    of the town (rocks and shrubs of the bluff), and not those that are there already as a rail."""
    there = shapely.union_all([shapely.LineString(r["line"]) for r in rails]) if rails else shapely.Point(1e9, 1e9)

    stops = shapely.multipoints([s["at"] for s in stops]) if len(stops) else shapely.Point(1e9, 1e9)

    def yard(w):
        a, b = np.array(w["from"], float), np.array(w["to"], float)
        along = np.linspace(a, b, max(2, int(np.hypot(*(b - a)) / .5) + 1))
        ring = np.concatenate([along + np.array([np.cos(t), np.sin(t)]) for t in np.arange(0, 6.2, .52)])
        on = beside.kinds(*along.T)
        return "" not in on.tolist() and not np.isin([*on, *beside.kinds(*ring.T)], beside.road).any() and there.distance(line := shapely.LineString(along)) > 2 and stops.distance(line) > 5
    return [w for w in pieces if yard(w)]


def survey(file):
    """A square of 128 m of the survey's points, in metres. The later ones are kept in centimetres from the square's corner, which takes half the room."""
    with np.load(file) as d: one = {k: d[k] for k in d.files}
    if one["x"].dtype.kind == "i":
        a, b = map(int, Path(file).stem.split("_"))
        one.update(x=one["x"] / 100 + a * 128, z=one["z"] / 100 + b * 128, y=one["y"] / 100)
    return one
