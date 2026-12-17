"""Build through-block connections between selected side streets.
Run from geodata. See lab/blockNetwork.md for limits and verification."""

from pathlib import Path
import argparse, json, math, subprocess
import numpy as np
import shapely as sh
from shapely.geometry import Point, LineString, box
from shapely.ops import substring
from collections import defaultdict
from get import get
import townStreets as ts
from townLots import Window

cfg = ts.read(Path("townLots.json"))
route = ts.route[:, [1, 2, 0, 3, 4]]
arms = json.loads(
    subprocess.check_output(
        [
            "node",
            "--input-type=module",
            "-e",
            """
import { length } from '../src/drivePath.js'
import { nearestPad } from '../src/lodges.js'
import { nearestVista } from '../src/stops.js'
import road from '../src/data/townStreets.json' with { type: 'json' }
// Filter the original survey before any live block length overrides.
const active = road.crossings.filter(n =>
  Math.abs(n.s - nearestPad(n.s)) > 49 && !nearestVista(n.s, 80) &&
  n.s > 550 && length - n.s > 600
)
for (const n of active) for (const a of n.arms) {
  a.dx = -Math.sin(a.angle)
  a.dz = -Math.cos(a.angle)
}
console.log(JSON.stringify(active))
""",
        ]
    )
)


def xy(g):
    return np.array(g.coords[0])


def key(p):
    return tuple(round(float(v), 2) for v in p)


def pieces(g):
    return [
        a for a in sh.get_parts(g) if a.geom_type == "LineString" and a.length > 0.01
    ]


class District(Window):
    def __init__(self, row, half=cfg["halfLength"], radius=340):
        super().__init__(row, route, half, radius)
        self.stubs = [
            (q, i, a)
            for q in arms
            if abs(q["s"] - self.center) <= half
            for i, a in enumerate(q["arms"])
        ]
        self.playable = substring(
            self.line,
            np.interp(self.center - half, self.rows[:, 2], self.dist),
            np.interp(self.center + half, self.rows[:, 2], self.dist),
        )
        self.tiles = set()
        for s in range(self.center - half, self.center + half + 40, 40):
            x, z = ts.point(s)
            pad = (radius + 40) / ts.merc_scale(z)
            for i in [-pad, pad]:
                for j in [-pad, pad]:
                    self.tiles.add((int((x + i) // 4096), int((z + j) // 4096)))
        self.frame = LineString(self.rows[:, :2])
        self.metrics = np.r_[
            0, np.cumsum(np.linalg.norm(np.diff(self.rows[:, :2], axis=0), axis=1))
        ]

    def world(self, p):
        d = self.line.project(Point(p))
        anchor = self.line.interpolate(d)
        return (
            np.array([np.interp(d, self.dist, c) for c in self.rows[:, :2].T])
            + p
            - xy(anchor)
        )

    def survey(self, p):
        # Inverse of world() for the footprint of a proposed pavement.
        t = self.frame.project(Point(p))
        d = np.interp(t, self.metrics, self.dist)
        return xy(self.line.interpolate(d)) + p - xy(self.frame.interpolate(t))

    def station(self, p):
        return float(
            np.interp(self.frame.project(Point(p)), self.metrics, self.rows[:, 2])
        )

    def merc(self, coord):
        u, v = np.array(coord).T
        lon = u * 360 / 2**26 - 180
        lat = np.degrees(np.arctan(np.sinh(math.pi * (1 - 2 * v / 2**26))))
        return np.array([(lon - self.lon) * self.scale, (self.lat - lat) * 110980]).T

    def roads(self):
        labels = []
        tags = []
        roads = []
        water = []
        for i, j in sorted(self.tiles):
            f = get(i, j)
            bounds = box(4096 * i, 4096 * j, 4096 * (i + 1), 4096 * (j + 1))
            for g, attrs in ts.lines(f.get("transportation_name", {}), i, j):
                name = attrs.get("name_en") or attrs.get("name")
                if not name:
                    continue
                tags.append((name, attrs["class"]))
                labels.append(LineString(self.merc(g.coords)))
            for g, attrs in ts.lines(f.get("transportation", {}), i, j):
                if (
                    attrs.get("brunnel")
                    or attrs.get("ramp")
                    or attrs.get("layer")
                    or attrs.get("access") in ("no", "private")
                    or attrs.get("expressway")
                ):
                    continue
                for part in pieces(g.intersection(bounds)):
                    roads.append(LineString(self.merc(part.coords)))
            for element in f.get("water", {}).get("features", []):
                g = sh.geometry.shape(element["geometry"])
                if element["properties"].get("class") not in (
                    "ocean",
                    "river",
                    "lake",
                    "sea",
                    "reservoir",
                ):
                    continue
                for p in sh.get_parts(g):
                    if p.geom_type != "Polygon":
                        continue
                    water.append(
                        sh.Polygon(
                            self.merc(
                                np.array(p.exterior.coords)
                                + np.array([i * 4096, j * 4096])
                            )
                        ).buffer(0)
                    )
        self.tags = tags
        self.index = sh.STRtree(labels)
        self.water = sh.union_all(water)
        area = (
            self.playable.buffer(self.radius, cap_style="flat")
            .difference(self.line.buffer(18))
            .difference(self.water.buffer(8))
        )
        raw = sh.union_all(roads).intersection(area)
        self.net = pieces(sh.line_merge(raw))

    def street(self, g):
        l = g.length
        a, b, c = [g.interpolate(t, normalized=True) for t in [0.25, 0.5, 0.75]]
        matches = [
            (obj.distance(a) + obj.distance(b) * 2 + obj.distance(c), self.tags[j])
            for j in self.index.query(b, predicate="dwithin", distance=4)
            for obj in [self.index.geometries[j]]
        ]
        return min(matches)[1] if matches else ("", "minor")

    def endpoints(self):
        for q, i, a in self.stubs:
            base = np.array([q["x"], q["z"]])
            v = np.array([a["dx"], a["dz"]])
            best = None
            for k, g in enumerate(self.net):
                for reverse in (False, True):
                    point = self.world(np.array(g.coords[-1 if reverse else 0]))
                    u = point - base
                    t = u @ v
                    lateral = np.linalg.norm(u - v * t)
                    if t < 8 or t > 40 or lateral > 15:
                        continue
                    line = sh.reverse(g) if reverse else g
                    test = xy(line.interpolate(min(30, g.length))) - xy(line)
                    dir = ts.unit(test) @ v
                    if dir < 0.65:
                        continue
                    score = abs(t - 18) + lateral + 30 * (1 - dir)
                    if best is None or best[0] > score:
                        best = score, k, line, reverse
            if not best:
                continue
            _, k, line, reverse = best
            original = a["length"]
            dest = self.world(np.array(line.coords[-1]))
            d = float((dest - base) @ v)
            trim = original
            if line.length < original + 2 and d < original + 14:
                if d < 23 or np.linalg.norm(dest - base - d * v) > 10:
                    continue
                trim = min(original, round(d, 2))
                stop = line.length
            else:
                # Keep the rendered arm exactly. Snap the beginning of the continuation
                # onto the arm and let it reach the surveyed curb at the next bend.
                local = xy(line) + base + v * trim - self.world(xy(line))
                stop = line.project(Point(local))
                if line.length - stop < 12 or line.distance(Point(local)) > 16:
                    continue
            tip = base + v * trim
            record = dict(crossing=q["id"], arm=i)
            if trim < original:
                record["length"] = trim
            yield k, reverse, stop, tip, record

    def segments(self):
        split = defaultdict(dict)
        tips = {}
        shift = {}
        for k, reverse, stop, tip, record in self.endpoints():
            split[k][reverse] = (stop, tip)
            tips[key(tip)] = record
            if stop == self.net[k].length:
                end = self.net[k].coords[0 if reverse else -1]
                shift[key(end)] = key(tip)
        G = {}
        for k, g in enumerate(self.net):
            a, b = split[k].get(False, (0, None)), split[k].get(True, (0, None))
            if g.length - a[0] - b[0] < 1:
                continue
            center = substring(g, a[0], g.length - b[0])
            path = list(center.simplify(2.1).coords)
            xyw = [shift.get(key(p)) or key(self.world(np.array(p))) for p in path]
            if a[1] is not None:
                xyw[0] = key(a[1])
            if b[1] is not None:
                xyw[-1] = key(b[1])
            for v, w, p, q in zip(xyw, xyw[1:], path, path[1:]):
                if v == w:
                    continue
                meta = self.street(LineString([p, q]))
                G[tuple(sorted([v, w]))] = meta
        return G, tips


def neighbors(G):
    adj = defaultdict(set)
    for a, b in G:
        adj[a].add(b)
        adj[b].add(a)
    return adj


def collapse(G, tips):
    # Merge closely spaced nodes of split carriageways and clipped tile seams.
    while True:
        adj = neighbors(G)
        choices = [
            (math.dist(a, b), a, b)
            for a in adj
            for b in adj
            if a < b and math.dist(a, b) < 19 and not (a in tips and b in tips)
        ]
        if not choices:
            break
        _, a, b = min(choices)
        if b in tips or (a not in tips and len(adj[b]) > len(adj[a])):
            a, b = b, a
        for t in adj[b]:
            k = tuple(sorted((b, t)))
            meta = G.pop(k)
            if t != a:
                G.setdefault(tuple(sorted((a, t))), meta)
    return G


def prune(G, tips):
    # Remove every dead end and each isolated island. The corridor always
    # has at least two distinct ways back to the highway per component.
    while True:
        adj = neighbors(G)
        dead = {n for n, e in adj.items() if len(e) < 2 and n not in tips}
        if not dead:
            break
        G = {k: v for k, v in G.items() if not dead.intersection(k)}
    keep = set()
    components = []
    seen = set()
    for start in adj:
        if start in seen:
            continue
        group = {start}
        stack = [start]
        while stack:
            n = stack.pop()
            for m in adj[n] - group:
                group.add(m)
                stack.append(m)
        seen.update(group)
        if len(group.intersection(tips)) >= 2:
            keep.update(group)
            components.append(len(group.intersection(tips)))
    return {k: v for k, v in G.items() if k[0] in keep}, components


def scene(w):
    w.roads()
    G, tips = w.segments()
    G = collapse(G, tips)
    G = {k: v for k, v in G.items() if v[0] and LineString(k).distance(w.frame) > 20}
    # An acute connector at the edge of a window reads as a fork into itself.
    adj = neighbors(G)
    for a in sorted(adj):
        if len(adj[a]) == 2 and a not in tips:
            b, c = sorted(adj[a])
            if np.dot(ts.unit(np.subtract(b, a)), ts.unit(np.subtract(c, a))) > 0.76:
                G.pop(tuple(sorted([a, b])), None)
                G.pop(tuple(sorted([a, c])), None)
    G, components = prune(G, tips)
    adj = neighbors(G)
    ordered = sorted(adj)
    ids = {p: f"{w.id}-{i}" for i, p in enumerate(ordered)}
    nodes = [
        dict(id=ids[p], x=p[0], z=p[1], s=round(w.station(p), 2), **tips.get(p, {}))
        for p in ordered
    ]
    links = []
    for (a, b), (name, cls) in sorted(G.items()):
        # The tile clip precedes simplification and node merges. Check the
        # final street surface again, including its full estimated width.
        mapped = LineString([w.survey(a), w.survey(b)])
        if not w.water.is_empty and mapped.distance(w.water) < ts.widths[cls] / 2:
            raise ValueError(f"Street crosses mapped water near {ids[a]} on {name}")
        links.append(
            dict(
                id=ids[a] + "~" + ids[b],
                **{"from": ids[a]},
                to=ids[b],
                name=name,
                width=ts.widths[cls],
            )
        )
    print(
        w.id,
        "nodes",
        len(ordered),
        "edges",
        len(G),
        "attachments",
        sum(components),
        "components",
        components,
        "m",
        round(sum(math.dist(*e) for e in G)),
        "unnamed",
        len([z for z in G.values() if not z[0]]),
    )
    print(
        "  trimmed",
        [(n["crossing"], n["arm"], n["length"]) for n in nodes if "length" in n],
    )
    return nodes, links


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--check",
        action="store_true",
        help="Fail if the packaged district data has changed.",
    )
    args = parser.parse_args()
    nodes = []
    edges = []
    tiles = set()
    for region in cfg["regions"]:
        w = District(region)
        n, e = scene(w)
        tiles.update(w.tiles)
        nodes.extend(n)
        edges.extend(e)
    path = ts.data / "blockNetwork.json"
    text = (
        json.dumps(
            dict(version=1, nodes=nodes, edges=edges),
            separators=(",", ":"),
            allow_nan=False,
        )
        + "\n"
    )
    print(f"{len(tiles)} tiles, {len(nodes)} nodes, {len(edges)} segments")
    if args.check:
        if path.read_text() != text:
            raise SystemExit(
                f"Stale {path}, rerun blockNetwork.py and verify the diff."
            )
    else:
        path.write_text(text)
