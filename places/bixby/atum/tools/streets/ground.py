"""Shapes on the ground: who owns which square metre, how high it lies, and its triangles."""
import math
import zlib

import mapbox_earcut
import numpy as np
import shapely
from PIL import Image, ImageDraw
from shapely.geometry import LineString, Point, Polygon, box
from shapely.ops import substring

from .town import cut, join, less, polygonless, polygons
from .traced import mouth

# What a square decimetre is, in the picture of the ground that a walker reads.
NOTHING, FLUSH, RAISED, HOUSE, WET = range(5)


class Slope:
    """Heights on a grid, flat within each half of a cell, so that shapes cut along it meet without cracks."""

    def __init__(self, data=None, cell=8.0):
        self.flat = data is None
        self.cell = float(cell if data is None else data["cell"])
        self.y = np.zeros((2, 2)) if data is None else np.asarray(data["y"], float).reshape(data["rows"], data["columns"])
        self.x, self.z = (0.0, 0.0) if data is None else (data["x"], data["z"])
        self.ways = None

    def __call__(self, x, z):
        if self.flat: return np.zeros(np.shape(x))
        u, v = (np.asarray(x) - self.x) / self.cell, (np.asarray(z) - self.z) / self.cell
        i, j = np.clip(np.floor(u).astype(int), 0, self.y.shape[1] - 2), np.clip(np.floor(v).astype(int), 0, self.y.shape[0] - 2)
        u, v = np.clip(u - i, 0, 1), np.clip(v - j, 0, 1)
        a, b, c, d = self.y[j, i], self.y[j, i + 1], self.y[j + 1, i], self.y[j + 1, i + 1]
        return np.where(u + v <= 1, a + (b - a) * u + (c - a) * v, d + (c - d) * (1 - u) + (b - d) * (1 - v))

    def up(self, x, z):
        """Which way is up, blended between the corners of a cell, so that light runs smoothly over it."""
        x, z = np.asarray(x, float), np.asarray(z, float)
        if self.flat: return np.tile((0.0, 1.0, 0.0), (*np.shape(x), 1))
        if self.ways is None:
            dz, dx = np.gradient(self.y, self.cell)
            self.ways = [Slope(dict(cell=self.cell, x=self.x, z=self.z, rows=self.y.shape[0], columns=self.y.shape[1], y=d)) for d in (dx, dz)]
        out = np.stack([-self.ways[0](x, z), np.ones(np.shape(x)), -self.ways[1](x, z)], axis=-1)
        return out / np.linalg.norm(out, axis=-1, keepdims=True)

    def along(self, points):
        """The same line with a point wherever it leaves one plane for the next, so that it lies on the ground all the way."""
        if self.flat: return points
        out = [points[0]]
        for a, b in zip(points, points[1:]):
            p, d = (np.asarray(a) - (self.x, self.z)) / self.cell, (np.asarray(b) - np.asarray(a)) / self.cell
            at = set()
            # Lines along x, along z, and across every cell.
            for start, go in ((p[0], d[0]), (p[1], d[1]), (p[0] + p[1], d[0] + d[1])):
                if abs(go) > 1e-9: at |= {(k - start) / go for k in range(math.ceil(min(start, start + go)), math.floor(max(start, start + go)) + 1)}
            out += [np.asarray(a) + t * (np.asarray(b) - np.asarray(a)) for t in sorted(at) if 1e-4 < t < 1 - 1e-4] + [b]
        return np.array(out)

    def cut(self, shape):
        """The shape in pieces that each lie on one plane."""
        if self.flat:
            yield from polygons(shape)
            return
        if shape.is_empty: return
        x0, z0, x1, z1 = shape.bounds
        i = np.arange(math.floor((x0 - self.x) / self.cell), math.ceil((x1 - self.x) / self.cell))
        j = np.arange(math.floor((z0 - self.z) / self.cell), math.ceil((z1 - self.z) / self.cell))
        if not len(i) * len(j): return
        w = self.cell
        x, z = (v.ravel() for v in np.meshgrid(self.x + i * w, self.z + j * w))
        corner = lambda *at: np.stack([np.stack([x + a * w, z + b * w], -1) for a, b in at], 1)
        halves = shapely.polygons(np.stack([corner((0, 0), (1, 0), (0, 1)), corner((1, 0), (1, 1), (0, 1))], 1).reshape(-1, 3, 2))
        # A long road lies in few of the cells round it.
        shapely.prepare(shape)
        for piece in shapely.intersection(shape, halves[shapely.intersects(shape, halves)]): yield from polygons(piece)


def unslit(drive, wide=0.8):
    """Where the trace of one street ends beside that of another, a strip of nothing may stay open, and would become a kerb in the middle of a crossing. Asphalt without such strips; a notch in its edge stays."""
    slits = less(drive.buffer(wide / 2, join_style="mitre").buffer(-wide / 2, join_style="mitre"), drive)
    around = lambda p: less(p.buffer(0.05), p)
    return join([drive, *(p.buffer(0.02) for p in polygons(slits) if p.area > 0.002 and less(around(p), drive).area < 0.15 * around(p).area)])


def compose(town, made, houses, rules):
    """One owner for every spot: buildings, then road, then pavement, then what the map says, then plain ground."""
    solid = join([h["shape"] for h in houses])
    drive, walk, path, round_ = [], [], [], []
    anew = town.drawn_anew
    zone, ours = join([one["zone"] for one in anew]), set().union(*(one["ways"] for one in anew))
    for road in made["roads"].values():
        # Some pavements are mapped as footways of their own.
        if road.foot:
            own = road.line.buffer(road.half, join_style="round")
            (walk if road.tags.get("footway") == "sidewalk" else path).append(less(own, zone) if anew else own)
        elif anew and ours & set(road.ways):
            drive.append(less(road.strip(road.half), zone))
            walk += [less(road.side(k), zone) for k in (0, 1) if road.walk[k]]
        else:
            drive.append(road.strip(road.half))
            walk += [road.side(k) for k in (0, 1) if road.walk[k]]
    for j in made["junctions"].values():
        if "middle" not in j or any(ours & set(made["roads"][r].ways) for r in j["roads"]) and zone.contains(j["middle"].centroid): continue
        drive.append(j["middle"])
        ends = [(made["roads"][r], k) for r in j["roads"] for k in (0, 1) if not made["roads"][r].foot and made["roads"][r].ends[k] == j["id"]]
        if len(ends) == 2 and abs(ends[0][0].half - ends[1][0].half) > 0.2:
            (thin, k), (wide, _) = sorted(ends, key=lambda e: e[0].half)
            drive.append(thin.taper(k, wide.half))
            if all(thin.walk): walk.append(thin.taper(k, wide.half, min(thin.walk)))
        if sum(not made["roads"][r].foot for r in j["roads"]) > 2: round_.append(j["middle"].buffer(j["reach"] + 2 * rules["corner"]))
    # Bays, forecourts and odd junctions whose asphalt somebody drew as an outline. Footways and islands drawn so are no asphalt.
    drive += [s for _, t, s in town.areas(["area:highway"]) if t["area:highway"] not in ("footway", "path", "steps", "pedestrian", "cycleway", "traffic_island", "prohibited", "no")]
    # Squares and pedestrian areas are drawn as outlines.
    path += [s for _, t, s in town.areas(["highway=pedestrian", "highway=footway", "place=square"]) if t.get("area") == "yes" or "place" in t]
    # Rounding leaves slits between a lane and its neighbour.
    close = lambda s: s.buffer(0.02, join_style="mitre").buffer(-0.02, join_style="mitre")
    drive, r = close(join(drive)), rules["corner"]
    # A kerb goes round a corner in a curve, which is what lets a car turn there.
    drive = join([drive, cut(drive.buffer(r).buffer(-r), join(round_))])
    islands = [i for one in anew for i in one["islands"]]
    for one in anew:
        side = [r.strip(r.half) for r in made["roads"].values() if not r.foot and not ours & set(r.ways) and r.line.distance(one["asphalt"]) < 0.5]
        drive = join([drive, one["asphalt"], *(mouth(one["asphalt"], s, min(one["corner"], s.area / max(s.length / 2, 1.0) * 1.2)) for s in side)])
        walk += one["walks"]
    if anew:
        drive = close(unslit(drive))
    if islands: drive = less(drive, join([i for i, _ in islands]))
    walk = less(join(walk), drive)
    road = less(cut(drive, town.own), solid)
    # Asphalt ends where a dirt road begins.
    firm = join([r.strip(r.half) for r in made["roads"].values() if not r.foot and not r.loose])
    dirt = less(cut(join([r.line.buffer(r.half) for r in made["roads"].values() if not r.foot and r.loose]), road), firm)
    # The deck of a bridge, for one, where the map says what it is made of.
    slab = Polygon()
    if rules.get("concrete_roads"):
        kinds_, wide = {True: [], False: []}, {}
        for r in made["roads"].values():
            for way in r.ways if not r.foot and not r.loose else (): wide[way] = max(wide.get(way, 0), r.half)
        for part, way in town.part.items():
            if way in wide and len(town.drawn.get(part, ())) > 1: kinds_[town.tags.get(way, {}).get("surface") == "concrete"].append((LineString(town.drawn[part]), wide[way]))
        strips = lambda rows, more: join([line.buffer(half + more, cap_style="flat", join_style="mitre", mitre_limit=2.0) for line, half in rows])
        # A little broader, for where a kerb goes round a corner, but never onto the asphalt beside it.
        slab = less(less(cut(strips(kinds_[True], 0.5), road), strips(kinds_[False], 0.0)), dirt)
    laid = [one["asphalt"] for one in anew if one["surface"] == "concrete_road"]
    if laid: slab = join([slab, less(cut(join(laid), road), dirt)])
    free = less(less(town.own, solid), road)
    # Nobody leaves a strip of soil between a pavement and the house or the road beside it.
    half = rules["pocket"] / 2
    pocket = less(join([walk, solid, road]).buffer(half, join_style="mitre").buffer(-half, join_style="mitre"), join([solid, road]))
    pocket = join([p for p in polygons(pocket) if p.distance(walk) < 0.05])
    pave = cut(join([walk, pocket]), free)
    path = less(cut(join(path), free), pave)
    if islands:
        pave = join([pave, cut(join([i for i, top in islands if top == "pavement"]), free)])
        pave, path = (less(s, join([i for i, top in islands if top != "pavement"])) for s in (pave, less(path, pave)))
    left = less(less(free, pave), path)
    kinds = {}
    for kind, wanted in rules["ground"].items():
        kinds[kind] = cut(join([s for _, _, s in town.areas(wanted)] + [i for i, top in islands if top == kind]), left)
        left = less(left, kinds[kind])
    # Whatever hangs together with a pavement lies as high as it does: in a town that is a block. Open country hangs together for miles, so there it is the pavement alone.
    wet = kinds.pop("water", Polygon())
    if rules["country"]: raised = Polygon() if walk.is_empty else less(pave, wet)
    else:
        # So does a strip with asphalt all round, such as the one between the two halves of an avenue: it lies behind a kerb, or it would be read as paint.
        around = road.buffer(0.05)
        island = lambda p: p.buffer(-rules["island"] / 2).is_empty and p.exterior.intersection(around).length > 0.7 * p.exterior.length
        raised = join([p for p in polygons(close(less(free, wet))) if (not walk.is_empty and p.intersection(walk).area > 0.05) or island(p)])
        raised = cut(raised, free)
    if islands: raised = join([raised, cut(join([i for i, _ in islands]), free)])
    built = solid
    if not rules["houses"]:
        # Whoever draws the houses knows better than the map where their walls stand. The ground goes on below them, or one would look through it beside such a wall.
        below = less(solid, road)
        left, built = join([left, below]), Polygon()
        if not raised.is_empty: raised = join([raised] + [p for p in polygons(below) if p.distance(raised) < 0.05])
    # A yard that one drives onto without a kerb, or ground that a place brings itself.
    flush = join([Polygon([town.plane.metres(*p) for p in ring]) for ring in town.changes.get("flush", [])])
    raised = less(raised, flush)
    stone = cut(raised, road.buffer(rules["kerb_stone"], join_style="mitre"))
    # What is as good as nothing makes needles.
    tidy = lambda s: join([p for p in polygons(s) if p.area > 0.002])
    layers = dict(road=less(road, dirt), dirt=dirt, pavement=pave, path=path, ground=left, **kinds)
    layers = {k: tidy(less(v, stone)) for k, v in layers.items()}
    if layers["dirt"].is_empty: del layers["dirt"]
    if not slab.is_empty: layers["concrete_road"], layers["road"] = tidy(less(slab, stone)), tidy(less(layers["road"], slab))
    layers["kerb"] = tidy(stone)
    if not wet.is_empty: layers["water"] = tidy(wet)
    return dict(layers=layers, raised=raised, road=road, solid=solid, built=built, wet=wet, low=less(raised.buffer(0.5), join([raised, solid])) if rules["country"] else join([road, less(cut(flush, town.own), solid)]))


def paint(town, made, rules, asphalt):
    """Lines as pieces of the road itself. A line laid on top flickers in the distance."""
    lines, middles = {}, []
    def stroke(line, how):
        """A line as wide as it is painted, whole, in dashes, or two of them side by side."""
        if "apart" in how: return [s for by in (-1, 1) for s in stroke(line.offset_curve(by * (how["apart"] + how["width"]) / 2), {k: v for k, v in how.items() if k != "apart"})]
        if not how.get("dash"): return [line.buffer(how["width"] / 2, cap_style="flat")]
        step = how["dash"] + how["gap"]
        return [substring(line, s, min(s + how["dash"], line.length)).buffer(how["width"] / 2, cap_style="flat") for s in np.arange(how["gap"] / 2, line.length - 0.5, step)]
    striped = lambda road: not road.foot and road.kind in rules["painted"] and not road.loose and road.tags.get("lane_markings") != "no"
    # Where only a lane, a drive or a path joins, the lines of the big road go on, but for its edge at the mouth of what is driven on.
    on_, mouths = {}, {}
    for i, j in made["junctions"].items():
        ends = [(made["roads"][r], k) for r in j["roads"] for k in (0, 1) if made["roads"][r].ends[k] == i]
        big, small = [e for e in ends if striped(e[0])], [e for e in ends if not striped(e[0])]
        if len(big) != 2 or j["control"] == "Signalled" or big[0][0] is big[1][0] or [d[:3] for d in big[0][0].drawn] != [d[:3] for d in big[1][0].drawn]: continue
        a, b = (np.array(road.line.coords[-k]) for road, k in big)
        ways = [np.array(road.line.interpolate(3.0 if k == 0 else road.line.length - 3.0).coords[0]) - p for (road, k), p in zip(big, (a, b))]
        if np.hypot(*(a - b)) > 0.5 or ways[0] @ ways[1] > -0.8 * np.hypot(*ways[0]) * np.hypot(*ways[1]): continue
        # Both ends stop a hand's breadth before the corner of the map.
        for road, k in big: on_[road.id, k] = tuple((a + b) / 2)
        for road, k in small:
            if road.foot: continue
            # Only as far as it is on its way out: it may turn and run along beside the big road.
            line, wide = road.line if k == 0 else road.line.reverse(), big[0][0].half + road.half + 1.0
            away = [min(r.line.distance(line.interpolate(s)) for r, _ in big) for s in np.arange(0.0, min(line.length, 25.0) + 1.0)]
            out = min(next((s for s in range(1, len(away)) if away[s] > wide or away[s] - away[s - 1] < 0.25), len(away)), line.length)
            mouth = substring(line, 0.0, out).buffer(road.half + 1.0, cap_style="flat")
            for r, _ in big: mouths.setdefault(r.id, []).append(mouth)
    stops = {i for i, j in made["junctions"].items() if j["control"] == "Signalled"}
    for road in made["roads"].values():
        if road.foot or road.line.length < 1: continue
        middles.append((road.line, road.half * 2))
        if road.inner or not striped(road): continue
        a, b = (0.0 if (road.id, k) in on_ else road.trim[k] for k in (0, 1))
        inner = substring(road.line, a, max(road.line.length - b, a + 0.05))
        ends = [[on_[road.id, k]] if (road.id, k) in on_ and math.dist(on_[road.id, k], road.line.coords[-k]) > 1e-3 else [] for k in (0, 1)]
        if any(ends): inner = LineString([*ends[0], *inner.coords, *ends[1]])
        if inner.length < 2: continue
        edge = rules["paint"].get("line_edge")
        open_ = join(mouths.get(road.id, []))
        if edge: lines.setdefault("line_edge", []).extend(s.difference(open_) for by in (-1, 1) for s in stroke(inner.offset_curve(by * (road.half - edge["in"])), edge))
        for a, b in zip(road.drawn, road.drawn[1:]):
            if not {a[0], b[0]} <= {"Driving", "Bus", "SharedLeftTurn"}: continue
            edge = max(polygonless(inner.offset_curve(a[3] + a[2] / 2) if abs(a[3] + a[2] / 2) > 0.01 else inner), key=lambda l: l.length)
            if edge.length < 1: continue
            name = "line_lane" if a[1] == b[1] and "SharedLeftTurn" not in (a[0], b[0]) else "line_centre"
            how = rules["paint"][name]
            # Where nobody may overtake the line between the two directions is whole and there are two of it, as OpenStreetMap's `overtaking` has it.
            if name == "line_centre" and road.tags.get("overtaking") == "no": how = {"width": how["width"], "apart": how.get("apart", how["width"])}
            lines.setdefault(name, []).extend(stroke(edge, how))
        for kind, on, wide, shift, line in road.drawn:
            if kind not in ("Driving", "Bus") or road.ends[int(on)] not in stops or line.length < 3: continue
            deep = rules["paint"]["line_stop"]["width"]
            bar = substring(line, line.length - deep, line.length) if on else substring(line, 0, deep)
            lines.setdefault("line_stop", []).append(bar.buffer(wide / 2 - 0.1, cap_style="flat"))
    z = rules["zebra"]
    # A crossing that is in a trace is drawn there, and not once more a step beside it.
    traced = [stroke for one in town.drawn_anew for finish, strokes in one["paint"] if finish.startswith("zebra") for stroke in strokes]
    for name, tags in town.tags.items():
        if not name.startswith("node/") or tags.get("highway") != "crossing" or tags.get("crossing") in ("unmarked", "no") or tags.get("crossing:markings") == "no": continue
        if not any(k in tags for k in ("crossing", "crossing:markings", "crossing_ref")): continue
        at = Point(town.at[name[5:]])
        if any(one["asphalt"].distance(at) < 0.5 for one in town.drawn_anew) or any(stroke.distance(at) < 5 for stroke in traced): continue
        near = min(middles, key=lambda m: m[0].distance(at), default=None)
        if near is None or near[0].distance(at) > 4: continue
        s = min(max(near[0].project(at), z["depth"] / 2), near[0].length - z["depth"] / 2) if near[0].length > z["depth"] else near[0].length / 2
        a, b = (np.array(near[0].interpolate(s + d).coords[0]) for d in (-0.2, 0.2))
        along = (b - a) / np.hypot(*(b - a))
        side, mid = np.array([-along[1], along[0]]), (a + b) / 2
        step = z["stripe"] + z["gap"]
        count = max(int((near[1] - 0.4) / step), 1)
        for k in range(count):
            c = mid + side * (k - (count - 1) / 2) * step
            half, deep = side * z["stripe"] / 2, along * z["depth"] / 2
            lines.setdefault("zebra", []).append(Polygon([c - half - deep, c + half - deep, c + half + deep, c - half + deep]))
    done, taken = {}, Polygon()
    for finish in sorted(lines, key=lambda f: f != "zebra"):
        done[finish] = less(cut(join(lines[finish]), asphalt), taken.buffer(0.3))
        taken = join([taken, done[finish]])
    if town.drawn_anew:
        anew = join([one["asphalt"] for one in town.drawn_anew])
        done, laid = {k: [less(v, anew)] for k, v in done.items()}, []
        # In the order in which they are told, so that a white line lies over the green below it.
        for finish, strokes in [p for one in town.drawn_anew for p in one["paint"]]:
            new = join(strokes)
            if new.is_empty: continue
            # Only what lies near is taken off: against all that is painted so far, a town of 3 km took two minutes.
            a, b, c, d = new.bounds
            new = less(cut(new, asphalt), join([p for p, (e, f, g, h) in laid if e < c and g > a and f < d and h > b]))
            if new.is_empty: continue
            laid.append((new, new.bounds))
            done.setdefault(finish, []).append(new)
        done = {k: join(v) for k, v in done.items()}
    return {k: v for k, v in done.items() if not v.is_empty}


def inlays(rows, plane):
    """Lines cut into existing surfaces. Keep the host's level, including on a raised median."""
    by_finish = {}
    for index, row in enumerate(rows):
        message = f"Invalid inlay {index}"
        try:
            points = [plane.metres(lon, lat) for lon, lat in row["line"]]
            width, over, finish = float(row["width"]), row["over"], row["finish"]
        except (KeyError, TypeError, ValueError):
            raise SystemExit(message)
        if not math.isfinite(width) or width <= 0 or len(set(points)) < 2 or not np.isfinite(points).all():
            raise SystemExit(message + ": give a positive width and at least two distinct points")
        if not isinstance(over, list) or not over or not all(isinstance(k, str) and k for k in over):
            raise SystemExit(message + ": over must list the original finishes")
        if not isinstance(finish, str) or not finish or finish in ("sheet", "wall", "roof", "water"):
            raise SystemExit(message + ": expected a surface finish")
        area = LineString(points).buffer(width / 2, cap_style="flat", join_style="mitre", mitre_limit=2)
        for name in set(over):
            by_finish.setdefault(name, []).append((finish, area))
    return by_finish


def divide(piece, name, strips):
    """Earlier strokes win. A line can cross a change of level without changing the kerb or the ground."""
    for finish, area in strips:
        if not piece.intersects(area): continue
        within = cut(piece, area)
        if within.is_empty: continue
        yield finish, within
        piece = less(piece, area)
        if piece.is_empty: return
    yield name, piece


class Mesh:
    """Triangles of one finish. Metres serve as the texture layout."""

    def __init__(self): self.at, self.normal, self.uv, self.index, self.count = [], [], [], [], 0

    def add(self, at, normal, uv, index):
        self.at.append(np.asarray(at, float)); self.normal.append(np.asarray(normal, float)); self.uv.append(np.asarray(uv, float))
        self.index.append(np.asarray(index, int).reshape(-1, 3) + self.count)
        self.count += len(at)

    def piece(self, name): return name, np.concatenate(self.at), np.concatenate(self.normal), np.concatenate(self.uv), np.concatenate(self.index)

    def level(self, shape, slope, lift):
        found = []
        for p in slope.cut(shape):
            rings = [shapely.get_coordinates(r)[:-1] for r in (p.exterior, *p.interiors)]
            flat = np.concatenate(rings)
            index = np.asarray(mapbox_earcut.triangulate_float64(flat, np.cumsum([len(r) for r in rings]).astype(np.uint32)), int).reshape(-1, 3)
            if not len(index): continue
            a, b, c = (flat[index[:, k]] for k in range(3))
            area = (b[:, 0] - a[:, 0]) * (c[:, 1] - a[:, 1]) - (b[:, 1] - a[:, 1]) * (c[:, 0] - a[:, 0])
            index, area = index[np.abs(area) > 1e-7], area[np.abs(area) > 1e-7]
            if not len(index): continue
            # Seen from above, in glTF's winding.
            found.append((flat, np.where((area > 0)[:, None], index[:, ::-1], index)))
        if not found: return
        # The ground is asked for all pieces at once: one by one that was most of the time that a stretch of road took.
        flat, first = np.concatenate([f for f, _ in found]), np.cumsum([0] + [len(f) for f, _ in found])
        self.add(np.column_stack([flat[:, 0], slope(flat[:, 0], flat[:, 1]) + lift, flat[:, 1]]), slope.up(flat[:, 0], flat[:, 1]), flat, np.concatenate([i + k for (_, i), k in zip(found, first)]))

    def wall(self, a, b, low, high):
        """Upright from a to b, seen from the right of that way. low and high are heights at a and at b."""
        a, b = np.asarray(a, float), np.asarray(b, float)
        long = float(np.hypot(*(b - a)))
        if long < 1e-4: return
        out = np.array([-(b - a)[1], (b - a)[0]]) / long
        self.add([(a[0], low[0], a[1]), (b[0], low[1], b[1]), (b[0], high[1], b[1]), (a[0], high[0], a[1])], np.tile((out[0], 0, out[1]), (4, 1)),
                 [(0, low[0]), (long, low[1]), (long, high[1]), (0, high[0])], [(0, 1, 2), (0, 2, 3)])


def kerb_line(ground):
    """Where raised ground ends at a road, or at whatever else is lower there. Once for the whole network: grown for each tile it was two thirds of all the time."""
    return ground["raised"].boundary.intersection(ground["low"].buffer(0.03)).difference(ground["solid"].buffer(0.05))


def kerbs(ground, slope, cell):
    """The upright faces: from a to b with the road on the right, or whatever else is lower there. `ground` holds its kerb_line as `edge`."""
    edge, low = ground["edge"].intersection(cell), ground["low"].intersection(cell.buffer(1))
    for line in [l for l in (edge.geoms if hasattr(edge, "geoms") else [edge]) if l.geom_type == "LineString"]:
        line = shapely.segmentize(line, slope.cell if slope.flat else slope.cell / 4)
        for a, b in zip(line.coords, line.coords[1:]):
            a, b = np.array(a), np.array(b)
            if np.hypot(*(b - a)) < 1e-3: continue
            right = np.array([-(b - a)[1], (b - a)[0]]) / np.hypot(*(b - a)) * 0.02
            yield (a, b) if low.distance(Point((a + b) / 2 + right)) < low.distance(Point((a + b) / 2 - right)) + 1e-9 else (b, a)


def picture(ground, tile, cell):
    """What every square decimetre of a section is, as bytes in rows from north to south."""
    x0, z0, x1, _ = tile.bounds
    n = round((x1 - x0) / cell)
    image = Image.new("L", (n, n), NOTHING)
    draw = ImageDraw.Draw(image)
    raised, solid, wet = ground["raised"], ground["solid"], ground["wet"]
    here = ground["whole"].intersection(tile.buffer(1))
    for value, shape in ((FLUSH, tile), (RAISED, raised), (WET, wet), (HOUSE, solid)):
        for p in polygons(shape.intersection(here)):
            layer = Image.new("1", (n, n))
            put = ImageDraw.Draw(layer)
            for k, ring in enumerate((p.exterior, *p.interiors)):
                put.polygon([((x - x0) / cell - 0.5, (z - z0) / cell - 0.5) for x, z in ring.coords], fill=0 if k else 1)
            image.paste(value, mask=layer)
    return zlib.compress(image.tobytes(), 9)
