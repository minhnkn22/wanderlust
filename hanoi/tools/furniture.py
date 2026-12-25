"""Sets the street furniture of Ocean Park from its map and the rules in game/data/furniture.json: python tools/furniture.py

With --check it only looks whether what lies there is right: python tools/furniture.py --check

Reads what tools/green.py has planted and keeps clear of it. Writes game/data/ground/set.json (rows of x, y, z, turn for every kind,
signs with their place in the picture, courts and playgrounds as outlines), signs.bin, and game/data/furniture_solids.json: what a body
can run into, as {"boxes": [[x, z, half along x, half along z, turn, height]], "rounds": [[x, z, radius, height]]}.
"""
import json
import math
import re
import subprocess
import sys

import cv2
import numpy as np
import shapely
import shapely.ops
from shapely.geometry import LineString, Point, Polygon

import furniture_signs as draw_signs
from green import FINE, OUT, ROW, Green, away, lots
from green_town import CODE, HERE, polygons
from tools.planting import draw

BOOK = json.loads((HERE / "game/data/furniture.json").read_text())
R = BOOK["rules"]
# Half sizes of what stands in the way, or a radius: metres.
BODY = {"lamp": 0.12, "lamp_double": 0.12, "signal": 0.13, "post": 0.05, "bollard": 0.09, "hoop": (0.45, 0.7), "bin": (0.48, 0.2), "bench": (0.75, 0.3), "charger": (0.36, 0.3), "booth": (0.8, 0.8),
        "gate": (0.18, 0.17), "planter": (0.7, 0.35), "cable_pole": 0.2, "shelter": (1.8, 0.35), "parasol": 0.05, "lounger": (0.32, 0.95), "play_tower": (0.75, 0.75), "swings": (1.8, 0.2), "scooter_box": (0.6, 0.35),
        "hoarding": (3.0, 0.08), "depot_fence": (1.5, 0.1), "cabin": (3.05, 1.25), "kerb_high": (0.5, 0.1), "stakes": 0.6}
# Low plants that a post may stand among.
HEDGES = ("hedge", "hedge_low", "bed", "bloom", "bloom_white")
PEOPLE = [row["at"] for row in json.loads((HERE / "game/data/people.json").read_text())["rows"]]
TALL = {"bench": 0.85, "bin": 1.0, "bollard": 0.75, "planter": 0.6, "lounger": 0.6, "kerb_high": 0.3, "stakes": 1.7}


def facing(way): return math.atan2(way[0], way[1])


class Furniture(Green):
    def __init__(self):
        super().__init__()
        self.grounds()
        self.set, self.signs = {}, []
        self.sheet = draw_signs.signs()
        index = json.loads((OUT / "plants.json").read_text())["kinds"]
        rows = np.fromfile(OUT / "plants.bin", "<f4").reshape(-1, 5)
        for kind, (first, count) in index.items():
            # Lamps and signs stand among low leaves, and those stop no foot.
            if kind == "ground_cover": continue
            for x, _, z, _, _ in rows[first:first + count]: self.taken.setdefault((math.floor(x / 8), math.floor(z / 8)), []).append((x, z, kind))
        self.trunks = {k: rows[a:a + n] for k, (a, n) in index.items() if k != "ground_cover"}
        self.lines = [(lane, LineString(np.array(lane["points"]).reshape(-1, 3)[:, [0, 2]])) for lane in self.land.network["lanes"] if "junction" not in lane]
        from shapely.strtree import STRtree
        self.tree = STRtree([l for _, l in self.lines])

    def what(self, x, z):
        i, j, ok = self.land.index(x, z)
        return self.land.what[j, i] if ok else 0

    def y(self, x, z):
        i, j, _ = self.land.index(x, z)
        return self.land.plan["kerb"] if self.land.raised[j, i] else 0.0

    def clear(self, x, z, gap, among=()):
        """Whether nothing stands within `gap` metres. Low plants whose kind is in `among` may."""
        i, j = math.floor(x / 8), math.floor(z / 8)
        if any((p[0] - x) ** 2 + (p[1] - z) ** 2 < max(gap, 0) ** 2 for a in (-1, 0, 1) for b in (-1, 0, 1) for p in self.taken.get((i + a, j + b), []) if len(p) < 3 or p[2] not in among): return False
        self.taken.setdefault((i, j), []).append((x, z))
        return True

    def put(self, kind, x, z, turn, gap=1.0, room=0.5, on=("pavement", "path", "ground", "grass", "kerb", "sand"), among=()):
        i, j, ok = self.land.index(x, z)
        if not ok or self.off_house[j, i] < room or self.what(x, z) not in [CODE[n] for n in on] or self.off_water[j, i] < 0.4 or not self.clear(x, z, gap, among): return False
        self.set.setdefault(kind, []).append([round(x, 2), self.y(x, z), round(z, 2), round(turn, 3)])
        return True

    def lane(self, x, z, far=25, k=None):
        """The nearest lane, its direction there, and the distance along it. Or lane number `k`."""
        if k is None:
            k = self.tree.query_nearest(Point(x, z), max_distance=far)
            if not len(k): return None
            k = int(k[0])
        lane, line = self.lines[k]
        s = line.project(Point(x, z))
        a, b = line.interpolate(max(s - 0.5, 0)), line.interpolate(min(s + 0.5, line.length))
        d = math.hypot(b.x - a.x, b.y - a.y)
        return (lane, line, s, np.array([b.x - a.x, b.y - a.y]) / d) if d > 0.01 else None

    def side(self, lane, line, s, off, left=False):
        """A spot `off` metres outside the kerb beside a lane, the lane's direction, and whether it lies on a raised strip there."""
        a, b = line.interpolate(max(s - 0.5, 0)), line.interpolate(min(s + 0.5, line.length))
        way = np.array([b.x - a.x, b.y - a.y])
        n = np.linalg.norm(way)
        if n < 0.01: return None
        way, p = way / n, line.interpolate(s)
        right = np.array([-way[1], way[0]]) * (-1 if left else 1)
        for o in np.arange(lane["width"] / 2 - 0.5, lane["width"] / 2 + 2.6, 0.2):
            q = np.array([p.x, p.y]) + right * o
            i, j, ok = self.land.index(*q)
            if not ok: return None
            if not self.road[j, i]: return q + right * (off - 0.1), way, right
        return None

    # What stands along streets.

    def lamps(self):
        for lane, line in self.lines:
            rule = R["lamps"].get(lane["kind"])
            if not rule or line.length < 12: continue
            mid = line.interpolate(0.5, normalized=True)
            if not self.estate.contains(mid): continue
            # One side only in narrow streets: the side of the lane that goes north or east.
            first = np.array(line.coords[0])
            last = np.array(line.coords[-1])
            if rule["sides"] == 1 and (last - first) @ [0.7, -0.71] < 0: continue
            for s in np.arange(rule["every"] * 0.35, line.length - 4, rule["every"]):
                for shift in (0, 2.2, -2.2, 4.0):
                    spot = self.side(lane, line, min(max(s + shift, 1), line.length - 1), 0.55)
                    if spot is None: continue
                    q, way, right = spot
                    if self.put(rule["kind"], *q, facing(-right), 1.7): break

    def lamp_rows(self):
        """Lamps along a line of their own, where a photograph shows them and no lane runs beside. They light the side to the right of the line."""
        for row in R["lamps"].get("rows", []):
            line = LineString(row["line"])
            for s in np.arange(row["every"] / 2, line.length, row["every"]):
                p, q = line.interpolate(s), line.interpolate(s + 0.1)
                way = np.array([q.x - p.x, q.y - p.y]) / 0.1
                for shift in (0, 1.5, -1.5, 3.0):
                    if self.put(row["kind"], *(np.array([p.x, p.y]) + way * shift), facing(np.array([-way[1], way[0]])), 1.2): break

    def median_at(self, lane, line, s):
        """The middle of the green strip beside a lane, where there is one, the lane's direction and the way over to the strip."""
        a, b = line.interpolate(s), line.interpolate(s + 0.5)
        way = np.array([b.x - a.x, b.y - a.y]) * 2
        left = np.array([way[1], -way[0]])
        at = lambda o: np.array([a.x, a.y]) + left * o
        kinds = [(o, self.what(*at(o))) for o in np.arange(lane["width"] / 2, 26, 0.5)]
        free = [o for o, k in kinds if k != CODE["road"]]
        if not free: return None
        start = free[0]
        stop = next((o for o, k in kinds if o > start and k == CODE["road"]), None)
        # Only next to the strip itself, and nothing but green in it.
        if start > lane["width"] / 2 + 1.5 or stop is None or stop - start < 1.5 or any(k in (CODE["house"], CODE["pavement"], CODE["water"]) for o, k in kinds if start <= o < stop): return None
        return at((start + stop) / 2), way, left

    def dark(self, most=1.7):
        """Stretches of a strip between two carriageways longer than `most` times what the rule asks for and without a lamp: street, metres, x, z of the middle."""
        out = []
        for lane, line in self.lines:
            rule = R["lamps"].get(lane["kind"], {}).get("median")
            if not rule or line.length < 12 or not self.estate.contains(line.interpolate(0.5, normalized=True)): continue
            lamps = np.array([[r[0], r[2]] for r in self.set.get(rule["kind"], [])]).reshape(-1, 2)
            begin = last = None
            def end():
                if begin is not None and last - begin > rule["every"] * most: out.append((lane.get("name") or "no name", round(last - begin), *np.round(line.interpolate((begin + last) / 2).coords[0]).astype(int).tolist()))
            for s in np.arange(1.0, line.length - 1, 1.0):
                got = self.median_at(lane, line, s)
                if got and not (len(lamps) and np.hypot(*(lamps - got[0]).T).min() < 1.5):
                    begin, last = (s if begin is None else begin), s
                    continue
                end()
                begin = None
            end()
        return out

    def median_lamps(self):
        """Lamps with two arms down the strip between two carriageways."""
        for lane, line in self.lines:
            rule = R["lamps"].get(lane["kind"], {}).get("median")
            if not rule or line.length < 12 or not self.estate.contains(line.interpolate(0.5, normalized=True)): continue
            for s in np.arange(rule["every"] * 0.5, line.length - 4, rule["every"]):
                got = self.median_at(lane, line, s)
                if not got: continue
                q, way, left = got
                # Both carriageways pass here, and each sees the same strip. Trees stand close by.
                if any(math.hypot(r[0] - q[0], r[2] - q[1]) < rule["every"] * 0.6 for r in self.set.get(rule["kind"], [])): continue
                # A post stands in the hedge if it has to, and beside a palm without a stem before it stands nowhere.
                if not any(self.put(rule["kind"], *(q + way * shift), facing(left), 1.4, among=low) for low in (HEDGES, (*HEDGES, "fan_low")) for shift in (0, 1.5, -1.5, 3.0)): continue

    def crossings(self, known):
        """Signs where people cross, lights where the map has them."""
        for _, tags, x, z in known.get("traffic_signals", []) + [c for c in known.get("crossing", []) if c[1].get("crossing") == "traffic_signals"]:
            for q, way, right in self.both(x, z): self.put("signal", *q, facing(-way), 4.0, 0.3)
        for _, tags, x, z in known.get("crossing", []):
            if tags.get("crossing") == "traffic_signals" or not self.estate.contains(Point(x, z)): continue
            near = self.lane(x, z, 6)
            if not near or near[0]["kind"] not in ("primary", "secondary", "tertiary"): continue
            for q, way, right in self.both(x, z, 1.8): self.sign(["crossing"], *q, facing(-way))

    def patches(self):
        """Mended squares of asphalt, manholes and drains, all in line with their lane: x, z, turn, length, width. And covers for the kit."""
        out = []
        for lane, line in self.lines:
            if line.length < 25: continue
            dice = lots(*line.coords[0], "road " + (lane.get("name") or ""))
            for s in np.arange(dice.uniform(5, 60), line.length - 8, R["mended_every"]):
                p, q = line.interpolate(s), line.interpolate(s + 0.5)
                way = np.array([q.x - p.x, q.y - p.y]) * 2
                side = np.array([-way[1], way[0]])
                long, wide = dice.uniform(1.0, 7.0), dice.uniform(0.7, 2.2)
                m = np.array([p.x, p.y]) + side * dice.uniform(-0.8, 0.8)
                corners = [m + way * a * long / 2 + side * b * wide / 2 for a in (-1, 1) for b in (-1, 1)]
                if all(self.what(*c) == CODE["road"] for c in corners): out.append([round(m[0], 2), round(m[1], 2), round(-math.atan2(way[1], way[0]), 4), round(long, 2), round(wide, 2)])
            if not self.estate.contains(line.interpolate(0.5, normalized=True)): continue
            for s in np.arange(dice.uniform(3, 30), line.length - 3, R["manhole_every"]):
                p = line.interpolate(s)
                i, j, ok = self.land.index(p.x, p.y)
                if ok and self.road[j, i] and self.off_house[j, i] > 1: self.set.setdefault("manhole", []).append([round(p.x, 2), 0.0, round(p.y, 2), round(dice.uniform(0, 6.28), 2)])
            for s in np.arange(dice.uniform(3, 20), line.length - 3, R["drain_every"]):
                got = self.side(lane, line, s, -0.5)
                if got and self.what(*got[0]) == CODE["road"]: self.set.setdefault("drain", []).append([round(got[0][0], 2), 0.0, round(got[0][1], 2), round(facing(-got[2]), 3)])
        return out

    def zebras(self, known):
        """Where stripes lie: the middle, the way of the traffic, and how wide the road is there."""
        out = []
        for _, tags, x, z in known.get("crossing", []):
            if tags.get("crossing") == "unmarked" or tags.get("crossing:markings") == "no" or not self.land.index(x, z)[2]: continue
            near = self.lane(x, z, 9)
            if not near or near[0]["kind"] == "service": continue
            lane, line, s, way = near
            p = np.array(line.interpolate(s).coords[0])
            side = np.array([-way[1], way[0]])
            reach = []
            for f in (1, -1):
                o = 0.0
                while o < 16 and self.what(*(p + side * f * (o + 0.25))) == CODE["road"]: o += 0.25
                reach.append(o)
            wide = sum(reach)
            m = p + side * (reach[0] - reach[1]) / 2
            if not 4 < wide < 22 or any(math.dist(m, q[:2]) < 5 for q in out): continue
            out.append([round(m[0], 2), round(m[1], 2), round(-math.atan2(way[1], way[0]), 4), round(wide, 2)])
        return out

    def both(self, x, z, before=2.5):
        """The spots beside the road for whoever comes from either side."""
        out, seen = [], []
        for k in self.tree.query(Point(x, z).buffer(9)):
            lane, line = self.lines[int(k)]
            s = line.project(Point(x, z))
            if line.distance(Point(x, z)) > 9 or line.length < 5: continue
            got = self.side(lane, line, min(max(s - before, 0.6), line.length - 0.6), 0.45)
            if got is None or any(way @ got[1] > 0.7 and np.linalg.norm(q - got[0]) < 6 for q, way, _ in seen): continue
            seen.append(got)
            if self.what(*got[0]) in (CODE["pavement"], CODE["ground"], CODE["grass"], CODE["kerb"]): out.append(got)
        return out

    def sign(self, plates, x, z, turn, high=2.75, gap=0.9, post="post"):
        if post and not self.put(post, x, z, turn, gap, 0.3): return False
        ahead = np.array([math.sin(turn), math.cos(turn)]) * 0.05
        for k, plate in enumerate(plates):
            wide = 0.7
            self.signs.append([plate, round(x + ahead[0], 3), round(self.y(x, z) + high - 0.36 - 0.74 * k, 3), round(z + ahead[1], 3), round(turn, 3), wide, 0.7])
        return True

    def orders(self):
        """Speed limits where a street of the estate begins, no entry at the end of one-way lanes, names at corners."""
        seen = set()
        limits = {t.get("name", ""): t["maxspeed"] for n, t in self.land.map.tags.items() if t.get("highway") and t.get("maxspeed", "").isdigit()}
        ends = {}
        for lane, line in self.lines:
            if not self.estate.contains(line.interpolate(0.5, normalized=True)) or line.length < 20: continue
            speed = limits.get(lane["name"])
            if speed in ("20", "30", "40", "50") and (lane["name"], round(line.coords[0][0] / 160), round(line.coords[0][1] / 160)) not in seen:
                seen.add((lane["name"], round(line.coords[0][0] / 160), round(line.coords[0][1] / 160)))
                got = self.side(lane, line, 9.0, 0.45)
                if got: self.sign([f"limit_{speed}"] + (["no_parking"] if lane["kind"] == "secondary" else []), *got[0], facing(-got[1]))
            if lane["name"]: ends.setdefault(lane["name"], []).append((lane, line))
        for name, lanes in ends.items():
            draw_signs.name_plate(self.sheet, name)
            spots = []
            for lane, line in lanes:
                for s in (3.0, line.length - 3.0):
                    p = line.interpolate(s)
                    if any(math.hypot(p.x - a, p.y - b) < 90 for a, b in spots): continue
                    got = self.side(lane, line, s, 0.5)
                    if not got or not self.put("post", *got[0], 0, 0.9, 0.3): continue
                    spots.append((p.x, p.y))
                    q, way, right = got
                    # The plate runs along its street and is read from both sides.
                    for back in (0, 1):
                        turn = facing(-right) + math.pi * back
                        self.signs.append(["name " + name, round(q[0] + 0.045 * math.sin(turn), 3), round(self.y(*q) + 2.52, 3), round(q[1] + 0.045 * math.cos(turn), 3), round(turn, 3), 0.75, 0.234])

    def stops(self, places):
        done = 0
        for name, tags, x, z in places:
            if self.land.index(x, z)[2] == False: continue
            near = self.lane(x, z, 30)
            if not near: continue
            lane, line, s, way = near
            # The stop lies on the kerb side of the lane that passes it, which the nearest line need not be.
            best = None
            for k in self.tree.query(Point(x, z).buffer(16)):
                l, g = self.lines[int(k)]
                got = self.side(l, g, min(max(g.project(Point(x, z)), 1), g.length - 1), 1.9) if g.length > 6 else None
                if got and (best is None or np.linalg.norm(got[0] - [x, z]) < np.linalg.norm(best[0] - [x, z])): best = got
            if best is None: continue
            q, way, right = best
            turn = facing(-right)
            roofed = tags.get("shelter") == "yes" or tags.get("bench") == "yes"
            sheltered = roofed and self.put("shelter", *q, turn, 1.4, 1.0)
            at = q + way * 2.7 - right * 1.2
            label = name or "Vinhomes Ocean Park"
            routes = "OCP 1 · OCP 2" if self.estate.contains(Point(x, z)) else "E01 · E02"
            if "stop " + label not in [c[0] for c in self.sheet.cells]: draw_signs.stop_plate(self.sheet, label, routes)
            if self.put("post", *at, facing(-way), 0.8, 0.3):
                y = self.y(*at)
                for back in (0, 1):
                    t = facing(-way) + math.pi * back
                    f = np.array([math.sin(t), math.cos(t)]) * 0.045
                    self.signs.append(["bus", round(at[0] + f[0], 3), round(y + 2.42, 3), round(at[1] + f[1], 3), round(t, 3), 0.55, 0.55])
                    self.signs.append(["stop " + label, round(at[0] + f[0], 3), round(y + 1.93, 3), round(at[1] + f[1], 3), round(t, 3), 0.62, 0.31])
                done += 1
            if tags.get("bin") == "yes" or sheltered: self.put("bin", *(q - way * 2.6), turn, 0.7)
        return done

    def seats(self, points):
        for x, z in points.get("bench", []):
            near = self.lane(x, z, 40)
            self.put("bench", x, z, facing(-near[3]) if near else 0, 0.6)
        for x, z in points.get("waste_basket", []): self.put("bin", x, z, 0, 0.6)
        # Along the paths of parks and shores a bench every so often, a bin beside every second one.
        for name, t in self.land.map.tags.items():
            if t.get("highway") not in ("footway", "pedestrian", "path") or t.get("footway") in ("sidewalk", "crossing") or t.get("area") == "yes" or not name.startswith("way/"): continue
            p = self.land.map.line(name)
            if len(p) < 2: continue
            line = LineString(p)
            # Each path counts for itself: with one count for the town a bench less had put all after it on the other side of their paths.
            n = int(lots(*p[0], "bench").integers(0, 2))
            for s in np.arange(R["bench_every"] * 0.6, line.length, R["bench_every"]):
                a, b = line.interpolate(s), line.interpolate(min(s + 0.5, line.length))
                way = np.array([b.x - a.x, b.y - a.y])
                if np.linalg.norm(way) < 0.01 or not self.estate.contains(a): continue
                way /= np.linalg.norm(way)
                side = np.array([-way[1], way[0]]) * (1 if n % 2 else -1)
                q = np.array([a.x, a.y]) + side * 1.75
                if self.what(*q) not in (CODE["grass"], CODE["ground"], CODE["sand"]) or self.what(a.x, a.y) not in (CODE["path"], CODE["pavement"], CODE["ground"]): continue
                if self.put("bench", *q, facing(-side), 1.4):
                    n += 1
                    if n % 2: self.put("bin", *(q + way * 1.6), facing(-side), 0.6)

    def path_lamps(self):
        """Lamps along the paths of parks and lakes, and along the back of every beach."""
        lines = []
        for name, t in self.land.map.tags.items():
            if t.get("highway") not in ("footway", "pedestrian", "path") or t.get("footway") in ("sidewalk", "crossing") or t.get("area") == "yes" or not name.startswith("way/"): continue
            p = self.land.map.line(name)
            if len(p) > 1: lines.append((LineString(p), 1.4))
        sand = (self.land.what == CODE["sand"]).astype(np.uint8)
        for ring in cv2.findContours(sand, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)[0]:
            if len(ring) < 200: continue
            lines.append((LineString((ring[:, 0].astype(float) + 0.5) * FINE + self.land.box[:2]).simplify(0.5), 0.8))
        every = R["path_lamps"]["every"]
        for line, off in lines:
            for k, s in enumerate(np.arange(every * 0.4, line.length, every)):
                a, b = line.interpolate(s), line.interpolate(min(s + 0.5, line.length))
                way = np.array([b.x - a.x, b.y - a.y])
                if np.linalg.norm(way) < 0.01 or not self.estate.contains(a): continue
                side = np.array([-way[1], way[0]]) / np.linalg.norm(way)
                for o in (off, -off, off * 2, -off * 2):
                    q = np.array([a.x, a.y]) + side * o
                    i, j, ok = self.land.index(*q)
                    # Not at the water's edge, where the sand is wet.
                    if not ok or self.off_water[j, i] < 5 and off < 1: continue
                    if any(math.hypot(r[0] - q[0], r[2] - q[1]) < every * 0.6 for r in self.set.get("lamp_park", [])): break
                    if self.put("lamp_park", *q, facing(-side), 0.9): break

    def sites(self):
        """Building sites with their hoardings, cabins and cranes, and the bus depot with its open roofs, fence and buses: sources/ocean-park/sites.json."""
        said, rule = json.loads((HERE / "sources/ocean-park/sites.json").read_text()), R["sites"]
        self.roofs, self.buses, self.pillars = [], [], []
        plots = {t.get("name"): s for _, t, s in self.land.map.areas(["landuse"])}

        def ring(shape, long, kind, gap, inset):
            """Panels along the edge of a plot, facing out, but for a gate and wherever a house, a road or water is in the way."""
            edge = LineString(shape.buffer(-inset).simplify(0.6).exterior.coords)
            edge = edge if shapely.is_ccw(edge) else LineString(list(edge.coords)[::-1])
            for s in np.arange(long / 2, edge.length, long):
                a, m, b = edge.interpolate(max(s - long / 2, 0)), edge.interpolate(s), edge.interpolate(min(s + long / 2, edge.length))
                if gap and math.hypot(m.x - gap[0], m.y - gap[1]) < gap[2]: continue
                i, j, ok = self.land.index(m.x, m.y)
                way = np.array([b.x - a.x, b.y - a.y])
                if not ok or np.hypot(*way) < long * 0.8 or self.off_house[j, i] < 0.7 or self.off_road[j, i] < 0.6 or self.off_water[j, i] < 1: continue
                out = np.array([way[1], -way[0]])
                if shape.contains(Point(m.x + out[0] / long * 3, m.y + out[1] / long * 3)): out = -out
                self.set.setdefault(kind, []).append([round(m.x, 2), self.y(m.x, m.y), round(m.y, 2), round(facing(out), 3)])
                for t in (-0.33, 0, 0.33): self.clear(m.x + way[0] * t, m.y + way[1] * t, 0)

        for name in said["states"]:
            plot = plots[name]
            plot = max(getattr(plot, "geoms", [plot]), key=lambda g: g.area)
            near = self.lane(*plot.centroid.coords[0], 400)
            gate = shapely.ops.nearest_points(plot.exterior, near[1])[0]
            ring(plot, 6.0, "hoarding", (gate.x, gate.y, 8.0), 1.5)
            towers = [t for t in said["towers"] if t["site"] == name]
            if not towers: continue
            into = np.array([plot.centroid.x - gate.x, plot.centroid.y - gate.y])
            into /= np.hypot(*into)
            for k in range(rule["cabins"]):
                q = np.array([gate.x, gate.y]) + into * 14 + np.array([-into[1], into[0]]) * (k * 6.6 - 13)
                if plot.buffer(-4).contains(Point(q)): self.put("cabin", *q, facing(-into), 3.0, 4.0)
            for t in towers[:rule["cranes"].get(name, 0)]:
                shape = shapely.Polygon(t["ring"])
                spot = min((shape.buffer(5.5).exterior.interpolate(s) for s in np.arange(0, shape.length, 2.0)), key=lambda p: p.distance(shape.centroid))
                self.set.setdefault("crane %d" % (round(t["height"] / 5) * 5 + 15), []).append([round(spot.x, 2), self.y(spot.x, spot.y), round(spot.y, 2), round(float(lots(spot.x, spot.y, "crane").uniform(0, 6.28)), 2)])
        yard = plots["VinBus Depot"].buffer(-1.5)
        for k, roof in enumerate(said["open_roofs"]["rows"]):
            c, s = math.cos(roof["turn"]), math.sin(roof["turn"])
            put = lambda u, v: (roof["at"][0] + u * c + v * s, roof["at"][1] - u * s + v * c)
            self.roofs.append(dict(roof, high=rule["roof_high"]))
            many = max(1, round(roof["long"] / 8.0))
            for i in range(many + 1):
                for z in (-1, 1): self.pillars.append(put((i / many - 0.5) * (roof["long"] - 0.6), z * roof["deep"] * 0.28))
            for u in np.arange(-roof["long"] / 2 + 3, roof["long"] / 2 - 2, 4.0):
                # Between two posts, never in one.
                if min(abs(u - (i / many - 0.5) * (roof["long"] - 0.6)) for i in range(many + 1)) < 1.55 or lots(*put(u, 0), "bus").random() > rule["buses"]: continue
                # A bus of ten and a half metres is longer than some roofs are deep: it stands so that nose and tail stay a metre and a half off the fence.
                x, z = put(u, next((v for v in sorted(np.arange(-3, 3.1, 0.25), key=abs) if yard.covers(shapely.LineString([put(u, v - 5.3), put(u, v + 5.3)]))), 0.0))
                self.buses.append([round(x, 2), round(z, 2), round(roof["turn"] + (math.pi if k % 2 else 0), 3)])
        ring(plots["VinBus Depot"], 3.0, "depot_fence", (1037.0, 408.5, 6.0), 0.6)

    def chargers(self, places):
        made = 0
        for name, tags, x, z in places:
            if not self.land.index(x, z)[2]: continue
            moped = tags.get("moped") == "yes" or "xe máy" in (name or "")
            many = min(int(re.sub(r"\D", "", tags.get("socket:type2_combo", tags.get("capacity", "4"))) or 4) // 2, 6)
            # The nearest open spot where a row of them fits in front of a kerb or a wall.
            best = None
            for r in np.arange(0, 26, 1.5):
                for a in np.arange(0, 2 * math.pi, 0.5):
                    q = np.array([x + r * math.cos(a), z + r * math.sin(a)])
                    i, j, ok = self.land.index(*q)
                    if ok and (self.what(*q) == CODE["pavement"] or self.what(*q) == CODE["ground"] and self.kind[j, i] == ROW["yard"]) and self.off_house[j, i] > 0.8 and 0.4 < self.off_road[j, i] < 6 and self.clear_only(*q, 1.2):
                        best = q
                        break
                if best is not None: break
            if best is None: continue
            near = self.lane(*best, 30)
            way = near[3] if near else np.array([1.0, 0.0])
            to = np.array(near[1].interpolate(near[2]).coords[0]) - best if near else np.array([0.0, 1.0])
            for k in range(max(many, 2) if not moped else 2):
                made += self.put("scooter_box" if moped else "charger", *(best + way * (k * (1.6 if moped else 2.7))), facing(to), 1.0, 0.5)
        return made

    def clear_only(self, x, z, gap):
        i, j = math.floor(x / 8), math.floor(z / 8)
        return not any((p[0] - x) ** 2 + (p[1] - z) ** 2 < gap * gap for a in (-1, 0, 1) for b in (-1, 0, 1) for p in self.taken.get((i + a, j + b), []))

    # Gates, squares, water's edge, poles.

    def gates(self, points):
        for x, z in points.get("gate", []) + points.get("lift_gate", []):
            if not self.estate.contains(Point(x, z)): continue
            # At the kerb of the nearest lane, or of the one that comes towards it if a house stands there.
            for k in sorted(self.tree.query(Point(x, z), "dwithin", 5), key=lambda k: (round(self.lines[k][1].distance(Point(x, z)), 3), k)):
                near = self.lane(x, z, k=int(k))
                if not near: continue
                lane, line, s, way = near
                got = self.side(lane, line, min(max(s, 1), line.length - 1), 0.35)
                if not got: continue
                q, way, right = got
                if not self.put("gate", *q, facing(-way), 0.7, 0.3): continue
                self.put("booth", *(q + right * 1.6 + way * 0.6), facing(-right), 1.5, 0.9)
                break

    def rails(self):
        """A railing where a pavement, path or street runs along water without a beach."""
        L = self.land
        wet = (L.what == CODE["water"]).astype(np.uint8)
        hard = away(np.isin(L.what, [CODE["pavement"], CODE["road"], CODE["path"], CODE["kerb"]]), FINE)
        for ring in cv2.findContours(wet, cv2.RETR_CCOMP, cv2.CHAIN_APPROX_NONE)[0]:
            if len(ring) < 60: continue
            p = (ring[:, 0].astype(float) + 0.5) * FINE + L.box[:2]
            line = LineString([*p, p[0]]).simplify(0.5)
            out = line.buffer(0.45)
            for s in np.arange(1.0, line.length - 1, 2.0):
                a, m, b = line.interpolate(s - 1), line.interpolate(s), line.interpolate(s + 1)
                way = np.array([b.x - a.x, b.y - a.y]) / 2
                i, j, ok = L.index(m.x, m.y)
                if not ok or hard[j, i] > 1.3 or i < 3 or j < 3 or i > L.wide - 4 or j > L.deep - 4: continue
                side = np.array([-way[1], way[0]])
                for f in (1, -1):
                    q = np.array([m.x, m.y]) + side * f * 0.55
                    if self.what(*q) not in (CODE["water"], 0, CODE["road"]) and self.off_house[self.land.index(*q)[1], self.land.index(*q)[0]] > 0.5:
                        self.set.setdefault("railing", []).append([round(q[0], 2), self.y(*q), round(q[1], 2), round(-math.atan2(way[1], way[0]), 3)])
                        break

    def squares(self):
        for name, t, s in self.land.map.areas(["place=square"]):
            ring = s.exterior
            for d in np.arange(0, ring.length, 1.5):
                p = ring.interpolate(d)
                i, j, ok = self.land.index(p.x, p.y)
                if ok and self.off_road[j, i] < 6: self.put("bollard", p.x, p.y, 0, 0.7, 0.4)
        # Tubs before the towers' doors.
        good = np.argwhere((self.kind == ROW["yard"]) & (self.land.what == CODE["ground"]) & self.inside & (self.off_house > 1.3) & (self.off_house < 1.9) & (self.off_road > 3))
        for j, i in self.mixed(good, "planter")[0][:R["planters"] * 3]:
            if len(self.set.get("planter", [])) >= R["planters"]: break
            x, z = self.land.box[0] + (i + 0.5) * FINE, self.land.box[1] + (j + 0.5) * FINE
            near = self.lane(x, z, 60)
            self.put("planter", x, z, facing(near[3]) + math.pi / 2 if near else 0, 9.0, 0.9)

    def beaches(self):
        """Parasols with two loungers each, in rows along the salt lake, and loose groups on the sand of the others."""
        L = self.land
        sand = L.what == CODE["sand"]
        lakes = {k: p for p in L.water for k in ["x"] if p.area > 10000}
        for p in L.water:
            if p.area < 10000: continue
            tags = max(((s, t) for _, t, s in L.map.areas(["natural=water"]) if s.intersects(p)), key=lambda n: n[0].intersection(p).area)[1]
            salt = tags.get("salt") == "yes"
            rows = R["parasols"]["salt" if salt else "fresh"]
            for off in rows["rows"]:
                line = p.buffer(off).exterior
                for s in np.arange(0, line.length, rows["every"]):
                    a, b = line.interpolate(s), line.interpolate(s + 0.5)
                    if self.what(a.x, a.y) != CODE["sand"] or lots(a.x, a.y, "parasol").random() > rows["share"]: continue
                    i, j, _ = L.index(a.x, a.y)
                    if away_from_edge(sand, j, i): continue
                    way = np.array([b.x - a.x, b.y - a.y]) * 2
                    q = np.array([a.x, a.y])
                    near = np.array(p.exterior.interpolate(p.exterior.project(a)).coords[0]) - q
                    near /= max(np.linalg.norm(near), 1e-6)
                    if not self.put(rows["kind"], *q, 0, 1.6, 1.0, ("sand",)): continue
                    for f in (-1, 1):
                        c = q + way * f * 0.75
                        turn = round(facing(near) + lots(*c, "lounger").normal(0, 0.05), 3)
                        # Not where somebody stands (data/people.json).
                        if min(math.dist(c, one) for one in PEOPLE) > 1.35: self.set.setdefault("lounger", []).append([round(c[0], 2), self.y(*q), round(c[1], 2), turn])

    def poles(self, points):
        """Concrete poles of the villages, joined where the next one is near."""
        made = []
        for x, z in points.get("power_pole", []) + points.get("utility_pole", []):
            near = self.lane(x, z, 20)
            if self.put("cable_pole", x, z, facing(near[3]) if near else 0, 0.6, 0.25): made.append((x, z))
        spans, used = [], {}
        order = sorted((math.dist(a, b), i, j) for i, a in enumerate(made) for j, b in enumerate(made) if i < j and math.dist(a, b) < 55)
        for d, i, j in order:
            if used.get(i, 0) < 2 and used.get(j, 0) < 2:
                used[i], used[j] = used.get(i, 0) + 1, used.get(j, 0) + 1
                spans.append([*made[i], *made[j]])
        return spans

    # Courts.

    def courts(self):
        out = []
        for name, t, s in self.land.map.areas(["leisure=pitch", "leisure=playground"]):
            c = s.centroid
            if not self.land.index(c.x, c.y)[2]: continue
            sport = t.get("sport", "playground" if t.get("leisure") == "playground" else "").split(";")[0]
            box = s.minimum_rotated_rectangle
            p = np.array(box.exterior.coords)[:4]
            a, b = p[1] - p[0], p[2] - p[1]
            if np.linalg.norm(a) < np.linalg.norm(b): a, b = b, a
            long, wide = np.linalg.norm(a), np.linalg.norm(b)
            i, j, _ = self.land.index(c.x, c.y)
            if self.off_house[j, i] < 1 or self.off_road[j, i] < 1: continue
            m = np.array(box.centroid.coords[0])
            shape = s.simplify(0.05)
            row = {"id": name, "sport": sport, "at": [round(m[0], 2), self.y(*m), round(m[1], 2)], "turn": round(-math.atan2(a[1], a[0]), 4), "size": [round(float(long), 2), round(float(wide), 2)], "inside": bool(self.estate.contains(c)), "name": t.get("name", "")}
            if sport == "playground": row["ring"] = [[round(x, 2), round(z, 2)] for x, z in list(shape.exterior.coords)[:-1]]
            out.append(row)
        # Fields side by side on painted ground that the map does not have: sources/ocean-park/sites.json.
        for place in json.loads((HERE / "sources/ocean-park/sites.json").read_text()).get("courts", []):
            ring, (long, wide) = shapely.Polygon(place["ring"]), place.get("each", [15.5, 8.5])
            u, v = np.array([math.cos(place["turn"]), -math.sin(place["turn"])]), np.array([math.sin(place["turn"]), math.cos(place["turn"])])
            m, many = np.array(ring.centroid.coords[0]), int(120 / wide)
            for i in range(-many, many + 1):
                for k in range(-many, many + 1):
                    c = m + u * i * long + v * k * wide
                    corner = shapely.Polygon([c + u * a * long / 2 + v * b * wide / 2 for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
                    if not ring.covers(corner): continue
                    out.append({"id": f"{place['id']} {i} {k}", "sport": place["sport"], "at": [round(c[0], 2), self.y(*c), round(c[1], 2)], "turn": place["turn"], "size": [long, wide], "inside": True, "name": "", "look": place["look"]})
        return out


def away_from_edge(sand, j, i, by=6):
    return not sand[max(j - by, 0):j + by + 1, max(i - by, 0):i + by + 1].mean() > 0.9


def points(world, plane):
    """What the first map edition had as points and map.osm leaves out: written down by class in sources/ocean-park/points.json."""
    rows = json.loads((HERE / "sources/ocean-park/points.json").read_text())["points"]
    out = {}
    for r in rows: out.setdefault(r["class"], []).append((r.get("name"), dict(r.get("tags", [])), *plane.metres(*r["at"])))
    return out


def look_again(f, before, now):
    """Whether what was set still makes the place it should: says which kinds are fewer than in the last commit, and stops the build where a strip lies dark."""
    for kind, rows in sorted(before.items()):
        if len(now.get(kind, [])) < len(rows) * 0.97: print(f"FEWER: {kind}, {len(now.get(kind, []))} where the last commit has {len(rows)}")
    dark = f.dark()
    for name, long, x, z in dark: print(f"DARK: {name}, {long} m of its middle strip without a lamp around {x}, {z}")
    if dark: raise SystemExit(f"{len(dark)} stretches without a lamp")


def last_commit():
    """What the last commit has set, or nothing outside of Git."""
    said = subprocess.run(["git", "-C", str(HERE), "show", "HEAD:./game/data/ground/set.json"], capture_output=True)
    return json.loads(said.stdout)["set"] if said.returncode == 0 else {}


def main():
    f = Furniture()
    if sys.argv[1:] == ["--check"]:
        f.set = json.loads((OUT / "set.json").read_text())["set"]
        return look_again(f, last_commit(), f.set)
    known = points(f.land.map, f.land.map.plane)
    bare = {k: [(x, z) for _, _, x, z in v] for k, v in known.items()}
    report = {}
    f.sites()
    f.crossings(known)
    report["bus stops"] = f.stops(known.get("bus_stop", []))
    report["chargers"] = f.chargers(known.get("charging_station", []))
    f.gates(bare)
    f.orders()
    f.median_lamps()
    f.lamps()
    f.lamp_rows()
    # What tools/green.py has worked out: they belong to plants, so nothing is asked whether there is room.
    grown = json.loads((OUT / "strips.json").read_text())
    kerb = f.land.plan["kerb"]
    for x, z, turn in grown["kerb_high"]: f.set.setdefault("kerb_high", []).append([x, 0.0, z, turn])
    for x, z, turn in grown["pits"]:
        for kind in ("pit_street", "stakes"): f.set.setdefault(kind, []).append([x, kerb, z, turn])
    f.seats(bare)
    f.path_lamps()
    f.squares()
    f.beaches()
    f.rails()
    spans = f.poles(bare)
    courts = f.courts()
    zebras, mended = f.zebras(known), f.patches()
    picture, cells = f.sheet.picture()
    draw.write(OUT / "signs.bin", picture, 101)
    report.update({k: len(v) for k, v in f.set.items()}, signs=len(f.signs), courts=len(courts), zebras=len(zebras), mended=len(mended), spans=len(spans), picture=picture.shape[:2])
    names = {n: i for i, n in enumerate(cells)}
    (OUT / "set.json").write_text(json.dumps({"about": "Written by tools/furniture.py. Do not edit.", "set": f.set, "cells": [[round(v, 6) for v in cells[n]] for n in cells], "names": list(cells),
                                              "signs": [[names[s[0]], *s[1:]] for s in f.signs], "courts": courts, "zebras": zebras, "mended": mended, "roofs": f.roofs, "buses": f.buses, "cables": [[round(v, 2) for v in s] for s in spans], "report": report}, ensure_ascii=False, separators=(",", ":")) + "\n")
    boxes, rounds = [], []
    for kind, rows in f.set.items():
        body = BODY.get(kind)
        for x, y, z, turn in rows:
            if kind == "railing": boxes.append([x, z, 1.0, 0.05, turn, 1.05])
            elif isinstance(body, tuple): boxes.append([x, z, *body, turn, TALL.get(kind, 2.4)])
            elif kind.startswith("crane"): boxes.append([x, z, 2.5, 2.5, turn, 1.3])
            elif body: rounds.append([x, z, body, TALL.get(kind, 2.5)])
    for x, z in f.pillars: rounds.append([round(x, 2), round(z, 2), 0.2, 5.4])
    stems = json.loads((HERE / "game/data/green.json").read_text())["plants"]
    for kind, rows in f.trunks.items():
        sheet = stems[kind]
        if sheet["form"] == "hedge":
            for x, y, z, turn, size in rows: boxes.append([round(float(x), 2), round(float(z), 2), 0.5, round(sheet["reach"] * float(size), 2), round(float(turn), 3), sheet["height"]])
            continue
        r = sheet.get("bole") or sheet["stem"][2][1]
        for x, y, z, turn, size in rows: rounds.append([round(float(x), 2), round(float(z), 2), round(r * float(size) if sheet["form"] != "bush" else sheet["reach"] * 0.8 * float(size), 3), sheet["height"]])
    (HERE / "game/data/furniture_solids.json").write_text(json.dumps({"about": "Written by tools/furniture.py. Metres. boxes: x, z, half along the thing's x, half along its z, turn about y, height. rounds: x, z, radius, height.", "boxes": boxes, "rounds": rounds}, separators=(",", ":")) + "\n")
    report["solids"] = [len(boxes), len(rounds)]
    print(json.dumps(report, ensure_ascii=False))
    look_again(f, last_commit(), f.set)


if __name__ == "__main__": main()
