"""Streets as a photograph has them, where a map knows a line and a name: kerbs, islands, pavements and paint, given as metres along a line and metres to its left.

`changes.json` names the file, `"traced": "traced.json"`, which lies beside the map:

  {"streets": [{
    "name":    "28th Street",
    "line":    [[lon, lat], ...]                       what everything below is measured along, from its first point on
    "instead": {"way/1": 0.4, "way/2": [[0, 3.1], [90, 3.4]], "way/3": null}
               ways of the map that this street takes the place of, with how far to the left of the line their own middle runs, which is where traffic goes. null: the way is not drawn, and stays as it is for lanes
    "kerbs":   {"left": [[0, 5.2], [40, 5.6], ...], "right": [[0, -5.0], ...]}
    "backs":   {"left": [[0, 8.0], ...], "right": ...}  where the pavement ends. Without one there is none. `null` for a place without pavement: [[0, 8.0], [90, null], [120, 8.0]] has none from 90 on
    "corner":  5                                        how round a kerb goes into a side street
    "surface": "concrete_road"                          what is driven on, where it is no asphalt. Without it: "road"
    "islands": [{"ring": [[s, left], ...], "top": "pavement"}]      raised, with any finish of the ground on top
    "paint":   [{"finish": "line_centre", "line": [[s, left], ...], "width": 0.1, "apart": 0.1, "dash": 3, "gap": 9},
                {"finish": "line_green", "ring": [[s, left], ...]},
                {"finish": "zebra", "bars": [[s, left], [s, left]], "long": 3.0, "width": 0.6, "gap": 0.9}]        bars side by side from one point to the other, each `long` metres across that way
                {"finish": "line_white", "arrow": "left right straight", "at": [s, left], "to": 1, "tall": 2.6}       with one of the three or more, for who drives along the line, or against it with -1
                {"finish": "line_white", "words": "STOP", "at": [s, left], "to": 1, "tall": 2.4, "wide": 1.8}
  }]}

Whatever comes first in `paint` lies over what comes later. Side streets keep what the map says of them, open into the kerb where they meet it, and get round corners there.
"""
import json
from pathlib import Path

import numpy as np
import shapely
from shapely.geometry import LineString, Point, Polygon
from shapely.ops import substring

STEP = 2.0          # metres between two points of a kerb that follows a bend
ASIDE = 3.0         # as far beside a traced street nothing of its own way is drawn


class Along:
    """A line, places beside it, and where along it a place lies."""

    def __init__(self, points):
        self.p = np.asarray(points, float)
        long = np.hypot(*np.diff(self.p, axis=0).T)
        if (long < 1e-6).any(): self.p, long = self.p[np.r_[True, long > 1e-6]], long[long > 1e-6]
        self.s = np.r_[0, np.cumsum(long)]
        way = np.diff(self.p, axis=0) / long[:, None]
        # At a corner of the line its two sides share one direction, so that what runs beside it does not break there.
        way = np.vstack([way[:1], way[:-1] + way[1:], way[-1:]])
        self.way = way / np.hypot(*way.T)[:, None]
        self.line = LineString(self.p)

    @property
    def length(self): return float(self.s[-1])

    def at(self, s, left):
        """Places so many metres along the line and to its left. z points south, so the left of a way (x, z) is (z, -x)."""
        s, left = np.broadcast_arrays(np.asarray(s, float), np.asarray(left, float))
        way = np.stack([np.interp(s, self.s, self.way[:, k]) for k in (0, 1)], -1)
        way /= np.hypot(way[..., 0], way[..., 1])[..., None]
        p = np.stack([np.interp(s, self.s, self.p[:, k]) for k in (0, 1)], -1)
        # Before the beginning and behind the end it goes straight on.
        p = p + way * (np.minimum(s, 0) + np.maximum(s - self.length, 0))[..., None]
        return p + np.stack([way[..., 1], -way[..., 0]], -1) * left[..., None]

    def run(self, points, step=STEP):
        """A run of [s, left] as places, with enough of them to follow the line round a bend."""
        q = np.asarray(points, float)
        out = [q[:1]]
        for a, b in zip(q, q[1:]):
            n = max(1, int(np.ceil(abs(b[0] - a[0]) / step)))
            out.append(a + (b - a) * (np.arange(1, n + 1) / n)[:, None])
        q = np.concatenate(out)
        return self.at(q[:, 0], q[:, 1])

    def ring(self, points): return Polygon(self.run([*points, points[0]])).buffer(0)

    def where(self, point):
        s = self.line.project(Point(point))
        a = self.at(s, 0.0)
        way = self.at(s, 1.0) - a
        return s, float((np.asarray(point) - a) @ way)


def value(row, s):
    row = [[0.0, float(row)]] if isinstance(row, (int, float)) else row
    return np.interp(s, [p[0] for p in row], [p[1] for p in row])


def stretches(row):
    """The parts of a list that has places without a number."""
    part = []
    for s, v in row:
        if v is not None:
            part.append([s, v])
            continue
        if part: yield part + [[s, part[-1][1]]]
        part = []
    if len(part) > 1: yield part


def read(folder, changes):
    name = (changes or {}).get("traced")
    if not name: return []
    rows = json.loads((Path(folder) / name).read_text())["streets"]
    for one in rows:
        for need in ("name", "line", "kerbs"):
            if need not in one: raise SystemExit(f"A traced street lacks its {need}: {one.get('name', one)}")
        for side in ("left", "right"):
            if any(b[0] <= a[0] for a, b in zip(one["kerbs"][side], one["kerbs"][side][1:])): raise SystemExit(f"{one['name']}: the {side} kerb does not run along the line")
    return rows


def settle(rows, plane, nodes, ways):
    """Puts the ways that a traced street stands for where their traffic runs. `nodes` are places in degrees, `ways` the numbers of their nodes. Both are changed, and new nodes come in where the street bends."""
    last, where, both = max(map(int, [*nodes, *(n for run in ways.values() for n in run)]), default=0), {}, []
    for one in rows:
        along = Along([plane.metres(*p) for p in one["line"]])
        for name, middle in one.get("instead", {}).items():
            if name not in ways: raise SystemExit("The map has no " + name)
            if middle is None: continue
            spots = []
            for n in ways[name]:
                s = along.where(plane.metres(*nodes[n]))[0] if n in nodes else None
                # What goes on beyond either end of the line stays where it is.
                inside = s is not None and 0.05 < s < along.length - 0.05
                spots.append(s if inside else None)
                if inside: where.setdefault(n, []).append(along.at(s, value(middle, s)))
            both.append((along, name, middle, spots))
    back = lambda p: (plane.lon + p[0] / plane.east, plane.lat - p[1] / plane.north)
    for n, spots in where.items(): nodes[n] = back(np.mean(spots, 0))
    for along, name, middle, spots in both:
        new = [ways[name][0]]
        for n, a, b in zip(ways[name][1:], spots, spots[1:]):
            if a is not None and b is not None and abs(b - a) > STEP:
                s = np.linspace(a, b, int(np.ceil(abs(b - a) / STEP)) + 1)
                line = LineString(along.at(s, value(middle, s))).simplify(0.04)
                for p in list(line.coords)[1:-1]:
                    last += 1
                    nodes[str(last)] = back(p)
                    new.append(str(last))
            new.append(n)
        ways[name] = new


def shapes(rows, plane):
    """What is asphalt, pavement, island and paint, in metres: one dict for each street."""
    out = []
    for one in rows:
        along = Along([plane.metres(*p) for p in one["line"]])
        left, right = one["kerbs"]["left"], one["kerbs"]["right"]
        asphalt = Polygon(np.concatenate([along.run(left), along.run(right)[::-1]])).buffer(0)
        walks, zone = [], [asphalt.buffer(ASIDE, cap_style="flat", join_style="mitre")]
        for side, sign in (("left", 1), ("right", -1)):
            for part in stretches(one.get("backs", {}).get(side) or []):
                # A hand's breadth over the kerb line: what is asphalt is taken away again.
                s = np.unique(np.r_[[p[0] for p in part], np.arange(part[0][0], part[-1][0], STEP)])
                kerb, back = value(one["kerbs"][side], s), value(part, s)
                walks.append(Polygon(np.concatenate([along.at(s, kerb - sign * 0.1), along.at(s, back)[::-1]])).buffer(0))
                zone.append(Polygon(np.concatenate([along.at(s, kerb), along.at(s, back + sign * ASIDE)[::-1]])).buffer(0))
        # Its own way is drawn again beyond the ends, and only there.
        first, end = (f(p[0] for p in (*left, *right)) for f in (min, max))
        ends = Polygon(np.concatenate([along.run([[first, 60], [end, 60]]), along.run([[first, -60], [end, -60]])[::-1]])).buffer(0)
        islands = [(along.ring(i["ring"]), i.get("top", "pavement")) for i in one.get("islands", [])]
        out.append(dict(name=one["name"], ways=set(one.get("instead", {})), asphalt=asphalt, walks=walks, zone=shapely.union_all(zone).intersection(ends), islands=islands, surface=one.get("surface", "road"), corner=one.get("corner", 5.0), paint=[(p["finish"], painted(along, p)) for p in one.get("paint", [])]))
    return out


# Letters as painters lay them down: strokes on a field one wide and one high, as far as streets need them.
LETTERS = {
    "A": [[(0, 0), (0.5, 1), (1, 0)], [(0.2, 0.36), (0.8, 0.36)]], "B": [[(0, 0), (0, 1), (0.7, 1), (0.9, 0.86), (0.9, 0.66), (0.7, 0.53), (0, 0.53)], [(0.7, 0.53), (1, 0.38), (1, 0.14), (0.75, 0), (0, 0)]],
    "C": [[(1, 0.8), (0.8, 1), (0.2, 1), (0, 0.8), (0, 0.2), (0.2, 0), (0.8, 0), (1, 0.2)]], "D": [[(0, 0), (0, 1), (0.65, 1), (1, 0.75), (1, 0.25), (0.65, 0), (0, 0)]], "E": [[(1, 1), (0, 1), (0, 0), (1, 0)], [(0, 0.52), (0.8, 0.52)]],
    "H": [[(0, 0), (0, 1)], [(1, 0), (1, 1)], [(0, 0.52), (1, 0.52)]], "K": [[(0, 0), (0, 1)], [(1, 1), (0, 0.42)], [(0.3, 0.6), (1, 0)]], "L": [[(0, 1), (0, 0), (1, 0)]], "M": [[(0, 0), (0, 1), (0.5, 0.4), (1, 1), (1, 0)]],
    "N": [[(0, 0), (0, 1), (1, 0), (1, 1)]], "O": [[(0.2, 0), (0, 0.2), (0, 0.8), (0.2, 1), (0.8, 1), (1, 0.8), (1, 0.2), (0.8, 0), (0.2, 0)]], "P": [[(0, 0), (0, 1), (0.75, 1), (1, 0.88), (1, 0.6), (0.75, 0.47), (0, 0.47)]],
    "R": [[(0, 0), (0, 1), (0.75, 1), (1, 0.88), (1, 0.62), (0.75, 0.5), (0, 0.5)], [(0.55, 0.5), (1, 0)]], "S": [[(1, 0.82), (0.8, 1), (0.2, 1), (0, 0.84), (0, 0.66), (1, 0.34), (1, 0.16), (0.8, 0), (0.2, 0), (0, 0.18)]],
    "T": [[(0, 1), (1, 1)], [(0.5, 1), (0.5, 0)]], "U": [[(0, 1), (0, 0.2), (0.2, 0), (0.8, 0), (1, 0.2), (1, 1)]], "W": [[(0, 1), (0.25, 0), (0.5, 0.7), (0.75, 0), (1, 1)]], "X": [[(0, 0), (1, 1)], [(0, 1), (1, 0)]], "Y": [[(0, 1), (0.5, 0.5), (1, 1)], [(0.5, 0.5), (0.5, 0)]],
}
# An arrow one long: its shaft, and for each way a branch with a head. Ahead is up.
SHAFT = [(-0.03, 0), (0.03, 0), (0.03, 0.55), (-0.03, 0.55)]
HEADS = {"straight": [[(-0.03, 0.5), (0.03, 0.5), (0.03, 0.66), (0.11, 0.66), (0, 1), (-0.11, 0.66), (-0.03, 0.66)]],
         "left": [[(-0.03, 0.36), (0.03, 0.36), (0.03, 0.52), (-0.14, 0.72), (-0.17, 0.66)], [(-0.12, 0.52), (-0.30, 0.71), (-0.09, 0.84)]]}
HEADS["right"] = [[(-x, y) for x, y in ring] for ring in HEADS["left"]]


def painted(along, how):
    if "arrow" in how or "words" in how:
        # Across from the left of whoever reads it, and ahead of them.
        to, tall, (s, left) = how.get("to", 1), how.get("tall", 2.5), how["at"]
        lay = lambda p: along.at(s + to * (p[1] - 0.5) * tall, left - to * p[0])
        if "arrow" in how: return [Polygon([lay((x * tall, y)) for x, y in ring]).buffer(0) for ring in (SHAFT, *(r for way in how["arrow"].split() for r in HEADS[way]))]
        text, wide = how["words"], how.get("wide", 1.8)
        each = wide / (len(text) + 0.4 * (len(text) - 1))
        return [LineString([lay((-wide / 2 + (1.4 * k + x) * each, y)) for x, y in stroke]).buffer(how.get("width", 0.09) / 2, cap_style="square", join_style="mitre", mitre_limit=1.5)
                for k, letter in enumerate(text) for stroke in LETTERS.get(letter, [])]
    if "ring" in how: return [along.ring(how["ring"])]
    if "bars" in how:
        a, b = (along.at(*p) for p in how["bars"])
        long, step = np.hypot(*(b - a)), how["width"] + how["gap"]
        to, count = (b - a) / max(long, 1e-6), max(1, int((long + how["gap"]) / step))
        side, half = np.array([-to[1], to[0]]) * how["long"] / 2, to * how["width"] / 2
        # `lean`: the bars stand along the street although the crossing runs over it on the slant.
        if "lean" in how:
            way = along.at(how["bars"][0][0] + 0.5, 0.0) - along.at(how["bars"][0][0] - 0.5, 0.0)
            side = way / np.hypot(*way) * how["long"] / 2
        middles = [(a + b) / 2 + to * (k - (count - 1) / 2) * step for k in range(count)]
        return [Polygon([c - half - side, c + half - side, c + half + side, c - half + side]).buffer(0) for c in middles]
    line = LineString(along.run(how["line"], 1.0))
    wide = how.get("width", 0.1)
    lines = [line] if "apart" not in how else [line.offset_curve(by * (how["apart"] + wide) / 2) for by in (-1, 1)]
    if not how.get("dash"): return [l.buffer(wide / 2, cap_style="flat") for l in lines]
    step = how["dash"] + how["gap"]
    return [substring(l, s, min(s + how["dash"], l.length)).buffer(wide / 2, cap_style="flat") for l in lines for s in np.arange(how.get("from", 0.0), l.length - how["dash"] / 4, step)]


def mouth(asphalt, strip, r):
    """The round corners where a side street comes in."""
    spot = strip.intersection(asphalt.boundary)
    if spot.is_empty: return Polygon()
    near = spot.buffer(2.2 * r)
    both = shapely.union_all([asphalt, strip]).intersection(near.buffer(2 * r))
    return both.buffer(r).buffer(-r).intersection(near)
