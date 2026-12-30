"""What lies and grows in Ocean Park, from its map and the rules in game/data/green.json: python tools/green.py

Writes game/data/ground/: land.bin (kind of plain ground and bearing of the nearest street, every 2 m), near.bin (metres to lane,
kerb and wall, every metre), lawn.bin (metres into the lawn), shores.glb.bin (lakes with their shores), plants.bin and plants.json.
Needs the town built by tools/town.sh. Takes about a minute.
"""
import json
import math
import zlib

import cv2
import numpy as np
import shapely
from scipy.spatial import cKDTree
from shapely.geometry import LineString, Point, Polygon

import beach_garden
import fronts
import green_town
import grounds_here
from green_town import CODE, HERE, polygons
from tools.lagoon import shores
from tools.planting import draw

OUT = HERE / "game/data/ground"
SURFACES = json.loads((HERE / "game/data/surfaces.json").read_text())
BAYS = json.loads((HERE / "game/data/bays.json").read_text())["bays"]
OPEN_SAND = [Polygon(bay["open"]) for bay in BAYS]
RULES = json.loads((HERE / "game/data/green.json").read_text())["rules"]
ROW = {name: i for i, name in enumerate(SURFACES["rows"])}
FINE = 0.5
SPLIT = SURFACES["split"]["metres"]


def away(mask, cell):
    """Metres from every square to the nearest one where `mask` holds."""
    return cv2.distanceTransform((~mask).astype(np.uint8), cv2.DIST_L2, 5) * cell


def lots(x, z, what=""):
    """Dice that belong to a place: the same at every visit, whatever has been set anywhere else. One pair of dice for the whole town had moved every bush when one street changed."""
    return np.random.default_rng([int(round(float(x) * 2)) & 0xffffffff, int(round(float(z) * 2)) & 0xffffffff, zlib.crc32(what.encode())])


def small(array, how=cv2.INTER_AREA, by=2):
    return cv2.resize(array, (array.shape[1] // by, array.shape[0] // by), interpolation=how)


class Green:
    def __init__(self):
        self.land = green_town.load(FINE)
        self.rows = {}
        self.taken = {}
        L = self.land
        self.road = np.isin(L.what, [CODE["road"]])
        self.house = L.what == CODE["house"]
        self.off_road, self.off_house = away(self.road, FINE), away(self.house, FINE)
        chosen, _ = fronts.choose()
        style = lambda h: (lambda c: c if isinstance(c, str) else c["style"])(chosen.get(h["id"], ""))
        shops = np.zeros(L.what.shape, np.uint8)
        for h in json.loads((green_town.TOWN / "buildings.json").read_text()):
            if style(h).startswith(tuple(RULES["shops"]["styles"])):
                for f in h["fronts"]: cv2.line(shops, *[tuple(np.round((np.array(q) - L.box[:2]) / FINE - 0.5).astype(int).tolist()) for q in (f[:2], f[2:4])], 1, 1)
        self.off_shops = away(shops == 1, FINE)
        self.off_water = away(L.what == CODE["water"], FINE)
        self.estate = next(s for n, t, s in L.map.areas(["landuse=residential"]) if t.get("name") == "Vinhomes Ocean Park")

    # What the plain ground is.

    def grounds(self):
        L = self.land
        kind = np.full(L.what.shape, ROW["rough"], np.uint8)
        inside = np.zeros_like(kind)
        L.paint(self.estate, 1, inside)
        area = lambda *w, **k: [s for _, t, s in L.map.areas(list(w)) if all(t.get(a) == b for a, b in k.items())]
        # Outside the estate: villages are concrete round their houses, the rest is fields.
        kind[(inside == 0) & (self.off_house < 7)] = ROW["concrete"]
        # In the estate, houses stand on paving and towers on paving with lawn between them.
        tall = np.zeros_like(kind)
        for h in json.loads((green_town.TOWN / "buildings.json").read_text()):
            if h["height"] > 40 and L.at(*h["middle"]) >= 0:
                i, j, ok = L.index(*h["middle"])
                if ok: tall[j, i] = 1
        towers = away(tall == 1, FINE) < 75
        plot = (inside == 1) & (towers | (self.off_house < 14) | (self.off_road < 12)) & (L.what == CODE["ground"])
        kind[plot] = ROW["lawn"]
        kind[plot & ((self.off_house < SPLIT[1]) | (self.off_road < SPLIT[0]))] = ROW["yard"]
        for s in area("landuse=construction"): L.paint(s, ROW["soil"], kind)
        said = json.loads((HERE / "sources/ocean-park/sites.json").read_text())
        for t in said["towers"]:
            # What is finished on a plot that the map still calls a building site.
            if t["site"] in said["earth"]["finished"]: L.paint(Polygon(t["ring"]).buffer(22), ROW["yard"], kind)
        for ring in said["earth"]["rings"]: L.paint(Polygon(ring), ROW["soil"], kind)
        for c in said.get("courts", []): L.paint(Polygon(c["ring"]).buffer(3), ROW["yard"], kind)
        for s in area("landuse=landfill"): L.paint(s, ROW["soil"], kind)
        for s in area("landuse=farmland", "landuse=orchard", "landuse=plant_nursery"): L.paint(s, ROW["crops"], kind)
        for s in area("landuse=farmland", crop="rice"): L.paint(s, ROW["paddy"], kind)
        for s in area("landuse=industrial", "landuse=military", "landuse=religious", "amenity=school", "amenity=kindergarten"):
            mask = np.zeros_like(kind)
            L.paint(s, 1, mask)
            kind[(mask == 1) & (self.off_house < 9)] = ROW["concrete"]
            kind[(mask == 1) & (self.off_house >= 9)] = ROW["lawn"]
        # A narrow strip between two carriageways is planted.
        self.median = np.isin(L.what, [CODE["ground"], CODE["grass"]]) & (self.off_road < 10.5) & self.between()
        kind[self.median] = ROW["lawn"]
        # Too narrow for grass: stone from kerb to kerb.
        deep = cv2.dilate((self.off_road * self.median > 0.8).astype(np.uint8), np.ones((3, 3)), iterations=4) == 1
        slit = self.median & ~deep & (L.what == CODE["ground"])
        # A little over its edge, because the shader looks up to two metres aside for natural borders.
        wide = cv2.dilate(slit.astype(np.uint8), np.ones((9, 9))) == 1
        kind[slit | wide & (L.what == CODE["ground"]) & (self.off_road < 0.8)] = ROW["yard"]
        self.median &= ~slit
        kind[L.what == CODE["grass"]] = ROW["lawn"]
        kind[L.what == CODE["wood"]] = ROW["wood"]
        # Nothing grows on courts and turned earth.
        self.bare_ = shapely.union_all([Polygon(r) for r in said["earth"]["rings"]] + [Polygon(c["ring"]).buffer(2) for c in said.get("courts", [])] + [Polygon(t["ring"]).buffer(4) for t in said["towers"]] + [grounds_here.taken()])
        shapely.prepare(self.bare_)
        self.kind, self.inside, self.laid = kind, inside == 1, []
        # Strips planted in layers from kerb to kerb, without lawn.
        self.strip = np.zeros_like(self.median)
        rule = RULES.get("strips")
        if rule:
            lines = [LineString(np.array(l["points"]).reshape(-1, 3)[:, [0, 2]]) for l in L.network["lanes"] if l.get("name") in rule["streets"] and "junction" not in l]
            mask = np.zeros_like(kind)
            for part in getattr(shapely.union_all([l.buffer(13.0) for l in lines]), "geoms", [shapely.union_all([l.buffer(13.0) for l in lines])]): L.paint(part, 1, mask)
            j, i = np.nonzero(mask == 1)
            x, z = L.box[0] + (i + 0.5) * FINE, L.box[1] + (j + 0.5) * FINE
            lawn = np.zeros(len(j), bool)
            for a, b, r in rule["lawn"]["spots"]: lawn |= (x - a) ** 2 + (z - b) ** 2 < r * r
            self.strip[j[~lawn], i[~lawn]] = True
            self.strip &= self.median
            # A little over its edge too, or the stone beside it shows between kerb and hedge.
            kind[cv2.dilate(self.strip.astype(np.uint8), np.ones((9, 9))) == 1] = ROW["soil"]
        # Before shops the ground is paved from the wall to the kerb.
        kind[plot & (self.off_shops < RULES["shops"]["metres"]) & ~self.median] = ROW["yard"]
        plot &= self.off_shops >= RULES["shops"]["metres"]
        # Forecourts that a photograph shows paved from wall to kerb.
        rule = RULES.get("paved")
        if rule:
            for _, t, s in L.map.areas(["building"]):
                if t.get("name") in rule["names"]:
                    mask = np.zeros_like(kind)
                    L.paint(s.buffer(rule["metres"][rule["names"].index(t["name"])]), 1, mask)
                    here = (mask == 1) & np.isin(L.what, [CODE["ground"], CODE["house"]]) & ~self.median
                    kind[here] = ROW["yard"]
                    plot[here] = False
            # Slabs of their own, laid along a wall and not along the street.
            for row in rule.get("laid", []):
                mask = np.zeros_like(kind)
                L.paint(Polygon(row["ring"]), 1, mask)
                kind[(mask == 1) & (L.what != CODE["road"])] = ROW[row["row"]]
                plot[mask == 1] = self.median[mask == 1] = False
                self.laid.append((mask == 1, row["along"]))
            for s in (s for _, t, s in L.map.areas(["landuse"]) if t.get("name") in rule["areas"]):
                mask = np.zeros_like(kind)
                L.paint(s, 1, mask)
                kind[(mask == 1) & (L.what == CODE["ground"])] = ROW["road"]
        # The shader draws the edge between lawn and paving there by itself, sharp and parallel to walls and kerbs.
        self.split = plot & np.isin(kind, [ROW["lawn"], ROW["yard"]]) & ~self.median
        self.lawn = np.isin(L.what, [CODE["grass"], CODE["ground"]]) & (kind == ROW["lawn"])
        lawn = self.lawn.astype(np.uint8)
        for s in grounds_here.hard(): L.paint(s, 0, lawn)
        self.lawn = lawn == 1
        self.weeds = (L.what == CODE["ground"]) & np.isin(kind, [ROW["rough"], ROW["crops"], ROW["paddy"]])
        return kind

    def between(self):
        """Ground with road on both sides of it within 20 m, and no house or pavement."""
        free = (~self.road & ~np.isin(self.land.what, [CODE["pavement"], CODE["house"]])).astype(np.uint8)
        n = int(20 / FINE)
        shut = cv2.morphologyEx(self.road.astype(np.uint8), cv2.MORPH_CLOSE, cv2.getStructuringElement(cv2.MORPH_ELLIPSE, (n, n)))
        return (shut == 1) & (free == 1) & (away(self.land.what == CODE["pavement"], FINE) > 1.0)

    def maps(self):
        L = self.land
        kind = self.kind
        coarse = np.where(self.split, 255, kind).astype(np.uint8)[2::4, 2::4]
        # The shader lets the border between two kinds wander by two metres, so it also looks under walls and kerbs. What lies there must be what lies beside them.
        plain = (L.what == CODE["ground"])[2::4, 2::4]
        _, near = cv2.distanceTransformWithLabels((~plain).astype(np.uint8), cv2.DIST_L2, 5, labelType=cv2.DIST_LABEL_PIXEL)
        kinds = np.zeros(near.max() + 1, np.uint8)
        kinds[near[plain]] = coarse[plain]
        coarse = np.where(plain, coarse, kinds[near])
        # Bearing of the nearest lane, for pavers that follow their street.
        lines, label = np.ones((coarse.shape[0], coarse.shape[1]), np.uint8), np.zeros(coarse.shape, np.uint8)
        off = np.full((L.deep // 2, L.wide // 2), 255, np.uint8)
        spots_ = []
        for lane in L.network["lanes"]:
            p = np.array(lane["points"]).reshape(-1, 3)[:, [0, 2]]
            for a, b in zip(p, p[1:]):
                turn = math.atan2(b[1] - a[1], b[0] - a[0]) % math.pi
                q = [tuple(np.round((v - L.box[:2]) / (4 * FINE) - 0.5).astype(int).tolist()) for v in (a, b)]
                cv2.line(label, *q, int(round(turn / math.pi * 255)), 1)
                cv2.line(lines, *q, 0, 1)
            if "junction" not in lane:
                line = LineString(p)
                spots_.append(np.array([line.interpolate(s).coords[0] for s in np.arange(0, line.length, 0.4)]))
        _, index = cv2.distanceTransformWithLabels(lines, cv2.DIST_L2, 5, labelType=cv2.DIST_LABEL_PIXEL)
        spots = np.zeros(index.max() + 1, np.uint8)
        spots[index[lines == 0]] = label[lines == 0]
        bearing = spots[index]
        for mask, along in self.laid: bearing[mask[2::4, 2::4][:bearing.shape[0], :bearing.shape[1]]] = int(round(along % 180 / 180 * 255))
        write = lambda name, *layers: draw.write(OUT / name, np.dstack([*layers, *[np.zeros_like(layers[0])] * (3 - len(layers))]) / 255.0, 101)
        write("land.bin", coarse, bearing, L.what[2::4, 2::4][:coarse.shape[0], :coarse.shape[1]])
        # Measured to the lanes themselves. Counted in squares it would show as rings on the road.
        lane_off = np.full(off.shape, 2.55, np.float32)
        j, i = np.nonzero(cv2.dilate(small(self.road * np.uint8(255)), np.ones((3, 3))))
        lane_off[j, i] = cKDTree(np.concatenate(spots_)).query(np.column_stack([L.box[0] + i + 0.5, L.box[1] + j + 0.5]), distance_upper_bound=2.55)[0].clip(0, 2.55)
        in_road = away(~self.road, FINE)
        write("near.bin", np.clip(lane_off * 100, 0, 255).round().astype(np.uint8), np.clip(small(np.where(self.road, in_road, self.off_road).astype(np.float32)) * 40, 0, 255).round().astype(np.uint8),
              np.clip(small(self.off_house.astype(np.float32)) * 32, 0, 255).round().astype(np.uint8))
        # A lawn runs out thin into the sand of a beach, in no straight line: here half a metre, there one and a half.
        rule = RULES["sand_edge"]
        wave = cv2.GaussianBlur(np.random.default_rng(7).normal(size=self.lawn.shape).astype(np.float32), (0, 0), rule["wave"] / FINE)
        wave = np.clip(0.5 + 0.25 * wave / wave.std(), 0, 1)
        self.fringe = (L.what == CODE["sand"]) & (away(self.lawn, FINE) < rule["reach"][0] + wave * (rule["reach"][1] - rule["reach"][0]))
        into = small(away(~(self.lawn | self.weeds | self.fringe), FINE).astype(np.float32))
        # Stretches of colour some metres wide are right on a meadow. On a lawn that has room for two or three they are stains. How wide a piece is says its deepest spot.
        deep = away(~(self.lawn | self.weeds), FINE).astype(np.float32)
        count, piece = cv2.connectedComponents((deep > 1.0).astype(np.uint8))
        widest = np.zeros(count, np.float32)
        np.maximum.at(widest, piece.ravel(), deep.ravel())
        widest[0] = 0
        low, high = SURFACES["drifts"]["half_width"]
        share = cv2.dilate((np.clip((widest[piece] - low) / (high - low), 0, 1) * 255).astype(np.uint8), np.ones((9, 9)))
        write("drifts.bin", share[2::4, 2::4][:coarse.shape[0], :coarse.shape[1]])
        write("lawn.bin", np.clip(into * 100, 0, 255).round().astype(np.uint8), small(L.raised * np.uint8(255), cv2.INTER_NEAREST), small(self.weeds * np.uint8(255), cv2.INTER_NEAREST))
        return {"land": [L.box[0], L.box[1], coarse.shape[1] * 2.0, coarse.shape[0] * 2.0], "near": [L.box[0], L.box[1], off.shape[1] * 1.0, off.shape[0] * 1.0]}

    # Lakes.

    def lakes(self):
        L = self.land
        named = [(s, t) for _, t, s in L.map.areas(["natural=water"])]
        rows = []
        lift = cv2.dilate(np.where(L.what == CODE["water"], 0, np.maximum(L.raised, self.house)).astype(np.uint8), np.ones((5, 5)))

        def land(x, z):
            i, j, _ = L.index(x, z)
            return np.where(lift[j, i] > 0, self.land.plan["kerb"], 0.0)

        for p in L.water:
            tags = max(named, key=lambda n: n[0].intersection(p).area if n[0].intersects(p) else 0)[1]
            kind = "lagoon" if tags.get("salt") == "yes" else "canal" if "river" in tags.get("water", "") or tags.get("water") == "wastewater" else "pearl" if "Ngọc Trai" in tags.get("name", "") else "lake"
            if p.area < 9: continue
            rows.append((p, kind, land))
        for _, t, s in L.map.areas(["leisure=swimming_pool"]):
            if L.box[0] < s.centroid.x < L.box[2] and L.box[1] < s.centroid.y < L.box[3]: rows.append((s, "pool", lambda x, z: np.full(len(np.atleast_1d(x)), 0.17)))
        # Where small waves run up the sand, for the ear: x, z, metres of shore, and all of it open to them.
        lines = [p.exterior for p, kind, _ in rows if kind == "lagoon"]
        pieces = [[*[round(c, 1) for c in line.interpolate(s + 12).coords[0]], 24, 1] for line in lines for s in np.arange(0, line.length - 12, 24)]
        (OUT / "shore.json").write_text(json.dumps({"about": "Written by tools/green.py for audio/coast_sound.gd: the edge of the salt lagoon", "level": SURFACES["water"]["lagoon"]["level"], "shore": pieces}) + "\n")
        return shores(OUT / "shores.glb.bin", rows, SURFACES["water"]), {k: sum(r[1] == k for r in rows) for k in SURFACES["water"]}

    # Lamps, before anything is planted by rule: trees and bushes give way to them, so that they keep their even distance.

    def what(self, x, z):
        i, j, ok = self.land.index(x, z)
        return self.land.what[j, i] if ok else 0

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

    def lamps_first(self):
        """Where the lamps of the strips and of the paths stand: kind, x, z, turn, whether in a strip. Only what a photograph or the map has set is there before them."""
        lamps, rows = json.loads((HERE / "game/data/furniture.json").read_text())["rules"], []
        self.standing = {}
        def keep(kind, q, way, every, gap, strip):
            # Two carriageways pass one strip, and paths meet.
            if any(math.hypot(r[1] - q[0], r[2] - q[1]) < every * 0.6 for r in rows if r[0] == kind): return True
            i, j, ok = self.land.index(*q)
            if not ok or self.off_house[j, i] < 0.5 or self.off_water[j, i] < 0.4 or self.land.what[j, i] in (CODE["road"], CODE["house"], CODE["water"]): return False
            if not grounds_here.free(*q) or any((p[0] - q[0]) ** 2 + (p[1] - q[1]) ** 2 < gap * gap for p in self.near(self.taken, *q)): return False
            rows.append([kind, round(float(q[0]), 2), round(float(q[1]), 2), round(math.atan2(way[0], way[1]), 3), strip])
            self.standing.setdefault((math.floor(q[0] / 8), math.floor(q[1] / 8)), []).append((q[0], q[1]))
            return True
        for lane in self.land.network["lanes"]:
            rule = lamps["lamps"].get(lane["kind"], {}).get("median")
            line = LineString(np.array(lane["points"]).reshape(-1, 3)[:, [0, 2]])
            if not rule or "junction" in lane or line.length < 12 or not self.estate.contains(line.interpolate(0.5, normalized=True)): continue
            for s in np.arange(rule["every"] * 0.5, line.length - 4, rule["every"]):
                got = self.median_at(lane, line, s)
                if got: any(keep(rule["kind"], got[0] + got[1] * shift, got[2], rule["every"], 1.4, 1) for shift in (0, 1.5, -1.5, 3.0))
        lines = []
        for name, t in self.land.map.tags.items():
            if t.get("highway") not in ("footway", "pedestrian", "path") or t.get("footway") in ("sidewalk", "crossing") or t.get("area") == "yes" or not name.startswith("way/"): continue
            p = self.land.map.line(name)
            if len(p) > 1: lines.append((LineString(p), 1.4))
        # Along the back of every beach as well, not at the water's edge, where the sand is wet.
        for ring in cv2.findContours((self.land.what == CODE["sand"]).astype(np.uint8), cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_NONE)[0]:
            if len(ring) >= 200: lines.append((LineString((ring[:, 0].astype(float) + 0.5) * FINE + self.land.box[:2]).simplify(0.5), 0.8))
        every = lamps["path_lamps"]["every"]
        for line, off in lines:
            for s in np.arange(every * 0.4, line.length, every):
                a, b = line.interpolate(s), line.interpolate(min(s + 0.5, line.length))
                way = np.array([b.x - a.x, b.y - a.y])
                if np.linalg.norm(way) < 0.01 or not self.estate.contains(a): continue
                side = np.array([-way[1], way[0]]) / np.linalg.norm(way)
                for o in (off, -off, off * 2, -off * 2):
                    q = np.array([a.x, a.y]) + side * o
                    i, j, ok = self.land.index(*q)
                    if ok and not (off < 1 and self.off_water[j, i] < 5) and keep("lamp_park", q, -side, every, 0.9, 0): break
        return rows

    @staticmethod
    def near(what, x, z):
        i, j = math.floor(x / 8), math.floor(z / 8)
        return [p for a in (-1, 0, 1) for b in (-1, 0, 1) for p in what.get((i + a, j + b), [])]

    def lit(self, x, z, gap=1.8):
        """Whether a lamp stands within `gap` metres."""
        return any((p[0] - x) ** 2 + (p[1] - z) ** 2 < gap * gap for p in self.near(getattr(self, "standing", {}), x, z))

    # Plants.

    def clear(self, x, z, gap):
        """Whether nothing that is already planted stands within `gap` metres."""
        key = lambda a, b: (math.floor(a / 8), math.floor(b / 8))
        i, j = key(x, z)
        for a in range(i - 2, i + 3):
            for b in range(j - 2, j + 3):
                if any((p[0] - x) ** 2 + (p[1] - z) ** 2 < max(gap, 0) ** 2 for p in self.taken.get((a, b), [])): return False
        self.taken.setdefault((i, j), []).append((x, z))
        return True

    def add(self, kind, x, z, gap=2.5, size=None, turn=None):
        i, j, ok = self.land.index(x, z)
        if any((x - a) ** 2 + (z - b) ** 2 < r * r for a, b, r in RULES.get("bare", {}).get("spots", [])): return False
        if self.bare_.covers(Point(x, z)) or self.lit(x, z): return False
        small = RULES.get("small", {})
        # The road between them keeps the big trees of the other side.
        if kind in ("shade", "broadleaf", "mantaly") and any((x - a) ** 2 + (z - b) ** 2 < r * r for a, b, r in small.get("spots", [])) and self.far_side(x, z):
            kind, gap, size = small["kind"], max(gap, small["gap"]), lots(x, z, "small").uniform(*small["size"])
        if not ok or not self.clear(x, z, gap): return False
        L = self.land
        y = L.plan["kerb"] if L.raised[j, i] else 0.0
        spread = RULES["size"].get(kind, [0.85, 1.12])
        turns, sizes = lots(x, z, kind).uniform([0, spread[0]], [2 * math.pi, spread[1]])
        self.rows.setdefault(kind, []).append((x, y, z, turns if turn is None else turn, sizes if size is None else size))
        return True

    def far_side(self, x, z):
        """Whether a spot lies on TechnoPark's own side of the avenue."""
        if not hasattr(self, "_axis"):
            name = next(s for n, t, s in self.land.map.areas(["building"]) if t.get("name") == "Techno Park Tower")
            self._axis = name.buffer(30)
        return self._axis.covers(Point(x, z))

    def mapped(self):
        L, count = self.land, 0
        for name, t in L.map.tags.items():
            if name.startswith("node/") and t.get("natural") == "tree":
                x, z = L.map.at[name[5:]]
                i, j, ok = L.index(x, z)
                if not ok or L.what[j, i] in (CODE["road"], CODE["house"], CODE["water"]) or self.off_house[j, i] < 0.7: continue
                campus = x > -900
                kind = "royal" if "palm" in t.get("leaf_type", "") else self.pick(RULES["campus"] if campus else RULES["old"], x, z)
                count += self.add(kind, x, z, 1.2)
        for _, t in ((n, t) for n, t in L.map.tags.items() if t.get("natural") == "tree_row"):
            line = LineString(L.map.line(_))
            for s in np.arange(3, line.length, 6.5):
                p = line.interpolate(s)
                if L.at(p.x, p.y) not in (CODE["road"], CODE["house"], CODE["water"]): self.add("broadleaf", p.x, p.y, 3)
        return count

    def mixed(self, spots, what):
        """Squares in an order by lot in which each has its own number, so that a new one here changes nothing there."""
        j, i = (spots + np.round(np.array(self.land.box)[[1, 0]] / FINE).astype(int)).T.astype(np.uint64)
        h = (i * np.uint64(0x9E3779B97F4A7C15)) ^ (j * np.uint64(0xC2B2AE3D27D4EB4F)) ^ np.uint64(zlib.crc32(what.encode()))
        for shift, by in ((30, 0xBF58476D1CE4E5B9), (27, 0x94D049BB133111EB)): h = (h ^ (h >> np.uint64(shift))) * np.uint64(by)
        h ^= h >> np.uint64(31)
        order = np.argsort(h, kind="stable")
        return spots[order], h[order] / 2.0 ** 64

    def pick(self, shares, x, z):
        return lots(x, z, "kind").choice(list(shares), p=np.array(list(shares.values())) / sum(shares.values()))

    def streets(self):
        """Rows between kerb and path, and down the middle of double streets. One street, one kind of tree."""
        L, rules = self.land, RULES["streets"]
        self.pits = []
        for lane in L.network["lanes"]:
            if "junction" in lane or lane["kind"] not in rules["kinds"]: continue
            p = np.array(lane["points"]).reshape(-1, 3)[:, [0, 2]]
            line = LineString(p)
            if line.length < 14 or not self.estate.contains(line.interpolate(0.5, normalized=True)): continue
            own = rules["named"].get(lane["name"]) or rules.get("by_kind", {}).get(lane["kind"], {})
            who = own.get("tree") or rules["trees"][sum(map(ord, lane["name"] or lane["kind"])) % len(rules["trees"])]
            phase = 4.0
            for s in np.arange(7 + phase % 3, line.length - 6, own.get("every", rules["every"])):
                a, b = line.interpolate(s), line.interpolate(s + 0.5)
                way = np.array([b.x - a.x, b.y - a.y]) / 0.5
                right = np.array([-way[1], way[0]])
                for o in np.arange(lane["width"] / 2, lane["width"] / 2 + 3.2, 0.25):
                    q = np.array([a.x, a.y]) + right * (o + rules["kerb"])
                    i, j, ok = L.index(*q)
                    if not ok or self.off_house[j, i] < 2.2: break
                    if self.off_road[j, i] < rules["kerb"] - 0.3: continue
                    if L.what[j, i] in (CODE["pavement"], CODE["grass"], CODE["ground"]) and self.off_road[j, i] < rules["kerb"] + 0.6 and self.wide(j, i):
                        # Behind the bed where there is one.
                        small = RULES.get("small", {})
                        if any((q[0] - x) ** 2 + (q[1] - z) ** 2 < r * r for x, z, r in small.get("spots", [])) and self.far_side(*q): q = q + right * (small["kerb"] - rules["kerb"])
                        set_ = self.add(who if isinstance(who, str) else who[int(lots(*q, "row").integers(len(who)))], *q, own.get("every", rules["every"]) * 0.62)
                        if set_ and own.get("pits"): self.pits.append([round(float(q[0]), 2), round(float(q[1]), 2), round(-math.atan2(way[1], way[0]), 3)])
                    break
                # The other way: the middle of the strip, where there is a road again beyond it.
                best = None
                for o in np.arange(lane["width"] / 2 + 0.5, lane["width"] / 2 + 14, 0.5):
                    q = np.array([a.x, a.y]) - right * o
                    i, j, ok = L.index(*q)
                    if not ok or L.what[j, i] in (CODE["house"], CODE["pavement"], CODE["water"]): break
                    if best and self.off_road[j, i] < best[0] - 0.6:
                        wide = own.get("apart", 0) / 2
                        for side in (-wide, wide) if own.get("rows", 1) == 2 and best[0] > wide + 1.5 else (0,):
                            # A step along the row where a lamp stands.
                            spot = next((q for q in (best[1] + right * side + way * step for step in (0, 1.9, -1.9)) if not self.lit(*q)), best[1])
                            if best[0] > 0.7: self.add(own.get("median", rules["median"][""]), *spot, min(own.get("every", rules["every"]) * 0.62, own.get("apart", 99) * 0.9))
                        break
                    if self.median[j, i] and (not best or self.off_road[j, i] > best[0]): best = (self.off_road[j, i], q)

    def wide(self, j, i):
        """Room for people beside a tree."""
        n = 6
        around = self.land.what[max(j - n, 0):j + n + 1, max(i - n, 0):i + n + 1]
        return (np.isin(around, [CODE["road"], CODE["house"], CODE["water"]])).mean() < 0.42

    def rings(self, mask, step=1.0):
        """Points every `step` metres round every piece of a mask, with the way along: x, z, turn."""
        L = self.land
        for ring in cv2.findContours(mask.astype(np.uint8), cv2.RETR_CCOMP, cv2.CHAIN_APPROX_NONE)[0]:
            if len(ring) < 24: continue
            p = (ring[:, 0].astype(float) + 0.5) * FINE + L.box[:2]
            line = LineString([*p, p[0]]).simplify(0.3)
            for s in np.arange(step / 2, line.length - step / 2, step):
                a, m, b = line.interpolate(s - 0.4), line.interpolate(s), line.interpolate(s + 0.4)
                yield m.x, m.y, -math.atan2(b.y - a.y, b.x - a.x)

    def beside_walls(self, a, reach):
        """Trees whose crown would grow into a house are smaller, as somebody cuts them, and gone where less than 0.6 of a tree would be left."""
        i, j, _ = self.land.index(a[:, 0], a[:, 2])
        fits = (self.off_house[j, i] + 0.15) / reach
        a[:, 4] = np.minimum(a[:, 4], fits)
        return a[fits > 0.6]

    def strips(self):
        """Strips in layers, from the road inwards: a high kerb, a low hedge on it, ground cover over all the soil, palms without a stem in the middle."""
        rule, L, y = RULES.get("strips"), self.land, self.land.plan["kerb"]
        self.edges = []
        if not rule: return
        self.edges = [[round(x, 2), round(z, 2), round(t, 3)] for x, z, t in self.rings(self.strip & (self.off_road > rule["kerb"]["inside"]))]
        for x, z, t in self.rings(self.strip & (self.off_road > rule["hedge"]["inside"])): self.rows.setdefault("hedge_low", []).append((x, y, z, t, lots(x, z, "hedge").uniform(0.95, 1.05)))
        low = rule["low"]
        good = np.argwhere(self.strip & (self.off_road > low["inside"]))
        spots, lot = self.mixed(good, "fan_low")
        for j, i in spots[lot < FINE * FINE / low["every"]]:
            self.add("fan_low", L.box[0] + (i + 0.5) * FINE, L.box[1] + (j + 0.5) * FINE, low["every"])
        cover = rule["cover"]
        step = max(round(cover["every"] / FINE), 1)
        for j, i in np.argwhere(self.strip & (self.off_road > cover["inside"])):
            if j % step or (i + (j // step % 2) * step // 2) % step: continue
            x, z = L.box[0] + (i + 0.5) * FINE, L.box[1] + (j + 0.5) * FINE
            dx, dz, turn, size = lots(x, z, "cover").uniform([-0.35 * cover["every"]] * 2 + [0, rule["size"][0]], [0.35 * cover["every"]] * 2 + [6.28, rule["size"][1]])
            self.rows.setdefault("ground_cover", []).append((x + dx, y, z + dz, turn, size))

    def beaches(self):
        """Coconut palms on the sand and behind it."""
        L, rules = self.land, RULES["beach"]
        sand = L.what == CODE["sand"]
        count, label, info, _ = cv2.connectedComponentsWithStats(sand.astype(np.uint8))
        inland = away(~sand, FINE)
        for i in range(1, count):
            if info[i, 4] < 400: continue
            mine = np.argwhere((label == i))
            spots, lot = self.mixed(mine, "beach")
            for j, i_ in spots[lot < FINE * FINE / 5]:
                w, e = self.off_water[j, i_], inland[j, i_]
                # Two loose rows: one along the back edge of the sand, one nearer to the water.
                front, back = rules["front"][0] < w < rules["front"][1], rules["back"][0] < e < rules["back"][1] and w > rules["front"][1]
                x, z = L.box[0] + (i_ + 0.5) * FINE, L.box[1] + (j + 0.5) * FINE
                if not (front and lots(x, z, "front").random() < rules["front_share"] or back): continue
                if any(p.covers(Point(x, z)) for p in OPEN_SAND): continue
                self.add("coconut", x, z, rules["every"] * (1.25 if front else 0.95))

    def clumps(self):
        """Where bushes stand in groups: patches some metres wide over part of the ground."""
        wide, share = RULES["bushes"]["clump"]
        cell = int(wide / 2 / FINE)
        noise = np.random.default_rng(31).random((self.kind.shape[0] // cell + 3, self.kind.shape[1] // cell + 3)).astype(np.float32)
        noise = cv2.resize(noise, None, fx=cell, fy=cell, interpolation=cv2.INTER_CUBIC)[:self.kind.shape[0], :self.kind.shape[1]]
        return noise > np.quantile(noise[::16, ::16], share)

    def scatter(self, what, mask, shares, gap, share=1.0, margin=1.5, size=None):
        L = self.land
        good = away(~mask, FINE) > margin
        spots, lot = self.mixed(np.argwhere(good), what)
        for j, i in spots[lot < FINE * FINE / (gap * gap) * 1.6 * share]:
            x, z = L.box[0] + (i + 0.5) * FINE, L.box[1] + (j + 0.5) * FINE
            dx, dz = lots(x, z, what).uniform(-0.5, 0.5, 2) * FINE
            self.add(self.pick(shares, x, z), x + dx, z + dz, gap, size and lots(x, z, "size").uniform(*size))

    def parks(self):
        L, R = self.land, RULES
        park = np.zeros(L.what.shape, np.uint8)
        for _, t, s in L.map.areas(["leisure=park", "leisure=garden", "leisure=playground"]): L.paint(s, 1, park)
        green = np.isin(L.what, [CODE["grass"], CODE["ground"]]) & (self.off_road > 2.2) & (self.off_water > 2.0) & (self.off_house > 2.5)
        pitch = np.zeros(L.what.shape, np.uint8)
        for _, t, s in L.map.areas(["leisure=pitch", "leisure=track", "leisure=swimming_pool", "leisure=playground"]): L.paint(s.buffer(2.0), 1, pitch)
        green &= pitch == 0
        self.scatter("park", green & (park == 1) & self.inside, R["park"], 6.5)
        self.scatter("yard", green & (self.kind == ROW["lawn"]) & (park == 0) & self.inside & ~self.median, R["yard"], 8.5)
        self.scatter("wood", (L.what == CODE["wood"]), R["wood"], 5.0)
        self.scatter("old", green & ~self.inside & (L.what == CODE["grass"]), R["old"], 9.0)
        # Gardens and lanes of the villages, and the banks of the fields.
        self.scatter("village", green & ~self.inside & (self.kind == ROW["concrete"]) & (self.off_road > 1.6), R["village"], 8.0, 0.8)
        self.scatter("bank", green & ~self.inside & (self.kind == ROW["rough"]), R["village"], 24.0, 0.5)
        self.scatter("rough", green & self.inside & (self.kind == ROW["rough"]), R["village"], 30.0, 0.3)
        orchard = np.zeros(L.what.shape, np.uint8)
        for _, t, s in L.map.areas(["landuse=orchard", "landuse=plant_nursery"]): L.paint(s, 1, orchard)
        self.scatter("orchard", green & (orchard == 1), {"broadleaf": 1}, 5.5)
        self.scatter("bushes", green & (park == 1) & self.inside & self.clumps(), R["bushes"]["park"], 1.5, 0.34, 0.8)

    def beds(self):
        """Rows of hedge and flowers along the kerb where a photograph shows them, as pieces one metre long."""
        L = self.land
        for place in RULES.get("beds", {}).get("places", []):
            zone = next(s for _, t, s in L.map.areas(["building"]) if t.get("name") == place["beside"]).buffer(place["within"])
            for lane in L.network["lanes"]:
                if "junction" in lane or lane["kind"] != place["along"]: continue
                line = LineString(np.array(lane["points"]).reshape(-1, 3)[:, [0, 2]])
                if not line.intersects(zone): continue
                # Two pieces to the metre, so that colours lie mixed and not in blocks.
                for s in np.arange(8.5, line.length - 8, 0.5):
                    a, b = line.interpolate(s - 0.25), line.interpolate(s + 0.25)
                    way = np.array([b.x - a.x, b.y - a.y]) / 0.5
                    right = np.array([-way[1], way[0]])
                    m = np.array(line.interpolate(s).coords[0])
                    edge = m + right * lane["width"] / 2
                    # Only from the outermost lane, on the side of the place, and not across a turning.
                    if not zone.covers(Point(m)) or L.at(*(edge + right * 0.8)) != CODE["pavement"]: continue
                    if (zone.centroid.x - m[0]) * right[0] + (zone.centroid.y - m[1]) * right[1] < 0: continue
                    for row in place["rows"]:
                        q = edge + right * row["off"]
                        dice = lots(*q, "bed")
                        kind = str(dice.choice(row["plants"]))
                        self.rows.setdefault(kind, []).append((*q[:1], L.plan["kerb"], q[1], -math.atan2(way[1], way[0]), dice.uniform(0.62, 0.95)))

    def hedges(self):
        """Clipped hedges along both edges of the strips between carriageways, as pieces one metre long, and round shrubs between the palms."""
        L, rows, rule = self.land, [], RULES["hedges"]
        # Only strips wide enough for two hedges and something between them.
        core = cv2.dilate((self.median & (self.off_road > rule["least"] / 2)).astype(np.uint8), np.ones((3, 3)), iterations=int(rule["least"] / 2 / FINE) + 2)
        mask = (self.median & ~self.strip & (core == 1) & (self.off_road > rule["inside"])).astype(np.uint8)
        for ring in cv2.findContours(mask, cv2.RETR_CCOMP, cv2.CHAIN_APPROX_NONE)[0]:
            if len(ring) < 24: continue
            p = (ring[:, 0].astype(float) + 0.5) * FINE + L.box[:2]
            line = LineString([*p, p[0]]).simplify(0.3)
            for s in np.arange(0.5, line.length - 0.5, 1.0):
                a, m, b = line.interpolate(s - 0.4), line.interpolate(s), line.interpolate(s + 0.4)
                i, j, ok = L.index(m.x, m.y)
                # Open where the strip ends: cars turn and people cross there.
                if ok and self.off_road[j, i] < rule["inside"] + 0.6 and self.estate.contains(Point(m.x, m.y)) and s % rule["every"] < rule["run"]:
                    rows.append((m.x, L.plan["kerb"] if L.raised[j, i] else 0.0, m.y, -math.atan2(b.y - a.y, b.x - a.x), lots(m.x, m.y, "hedge").uniform(0.94, 1.06)))
        # None in a yard that is paved whole, or where a photograph shows open grass.
        rows = [r for r in rows if all(math.hypot(r[0] - x, r[2] - z) > far for x, z, far in rule["none"]["spots"])]
        yards = [s for _, t, s in L.map.areas(["landuse"]) if t.get("name") in RULES["paved"]["areas"]]
        rows = [r for r in rows if not any(y.covers(Point(r[0], r[2])) for y in yards)]
        self.rows.setdefault("hedge", []).extend(rows)
        # A clipped round bush at each end, not a cut face, which lies in its own shade and looks like a hole.
        at = np.array([[r[0], r[2]] for r in rows])
        tree = cKDTree(at)
        for r, p in zip(rows, at):
            near = [k for k in tree.query_ball_point(p, 1.45) if np.hypot(*(at[k] - p)) > 0.3]
            way = np.array([math.cos(r[3]), -math.sin(r[3])])
            for side in (-1, 1):
                if not any((at[k] - p) @ way * side > 0.35 for k in near):
                    q = p + way * side * 0.42
                    self.rows.setdefault("ball", []).append((q[0], r[1], q[1], lots(*q, "end").uniform(0, 6.28), rule["end"]))
        strip = self.median & ~self.strip & (core == 1) & self.inside
        seen = np.zeros_like(strip)
        for x, z, far in rule["none"]["spots"]:
            X, Z = np.meshgrid(L.box[0] + (np.arange(strip.shape[1]) + 0.5) * FINE - x, L.box[1] + (np.arange(strip.shape[0]) + 0.5) * FINE - z)
            seen |= X * X + Z * Z < far * far
        # Round clipped ones alone where a photograph shows them.
        for part, kinds, size in ((strip & ~seen, RULES["bushes"]["median"], None), (strip & seen, {"ball": 1}, rule["none"]["size"])): self.scatter("median", part, kinds, 3.2, 0.5, rule["inside"] + 0.8, size)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    g = Green()
    g.grounds()
    report = {"maps": g.maps()}
    report["shore_triangles"], report["lakes"] = g.lakes()
    report["mapped"] = g.mapped()
    g.beaches()
    # Rows that a photograph shows and no street explains.
    for row in RULES["rows"]:
        line = LineString(row["line"])
        for s in np.arange(0, line.length + 0.1, row["every"]): g.add(row["kind"], *line.interpolate(s).coords[0], 1.0)
    posts = g.lamps_first()
    g.streets()
    g.parks()
    if "hedge" in json.loads((HERE / "game/data/green.json").read_text())["plants"]: g.hedges()
    g.beds()
    g.strips()
    if "lawn_beach" in RULES:
        def ground(x, z):
            i, j, ok = g.land.index(x, z)
            if not ok: raise ValueError("Beach planting lies outside the town")
            return green_town.FINISH[g.land.what[j, i]], g.land.plan["kerb"] if g.land.raised[j, i] else 0.

        beach_garden.place(g.rows, RULES["lawn_beach"], lots, ground)
    (OUT / "strips.json").write_text(json.dumps({"about": "Written by tools/green.py for tools/furniture.py: a metre of high kerb each, and street trees that stand in a pit between poles: x, z, turn. Lamps of strips and paths: kind, x, z, turn, whether in a strip.", "posts": posts, "kerb_high": g.edges, "pits": g.pits}) + "\n")
    data, index, at = b"", {}, 0
    # How far the crown of each tree reaches at size 1.
    crowns = {k: max(v["reach"] for v in p["variants"]) for k, p in json.loads((HERE / "game/assets/plants/street/planting.json").read_text())["plants"].items() if max(v["height"] for v in p["variants"]) > 3}
    for kind, rows in sorted(g.rows.items()):
        a = np.array(rows, "<f4")
        if kind in crowns: a = g.beside_walls(a, crowns[kind])
        # One metre of hedge fits the next one either way round.
        if kind.startswith("hedge"): a[:, 3] += math.pi * np.array([lots(r[0], r[2], "way").integers(0, 2) for r in a])
        # A clipped bush meets the lawn as a dome does. Set on it whole, a ball touches it in one point and seems to float.
        a[:, 1] -= a[:, 4] * RULES["sunk"].get(kind, 0.0)
        index[kind] = [at, len(a)]
        at += len(a)
        data += a.tobytes()
    (OUT / "plants.bin").write_bytes(data)
    report["plants"] = {k: v[1] for k, v in index.items()}
    (OUT / "plants.json").write_text(json.dumps({"about": "Written by tools/green.py. Rows of x, y, z, turn, size as 32-bit floats: first row and count of each kind.", "kinds": index, "town": report["maps"], "report": {k: v for k, v in report.items() if k != "maps"}}, indent=1) + "\n")
    print(json.dumps(report))


if __name__ == "__main__": main()
