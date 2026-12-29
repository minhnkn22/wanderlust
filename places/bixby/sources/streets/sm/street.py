"""What stands beside the way from Dewey Street to Berkeley Street: street.json, the plan that ATUM/tools/kerbside/street.py builds.

    python3 street.py ATUM WORK        # half a minute. WORK as in plants.py: laser/I_J.npz, and pw/lanes.npz, which its step `lanes` writes

Measured in the laser's points of 2023 (USGS 3DEP, public domain): wooden poles and the height and breadth of their cross-arms, street lamps, the masts of the signals, and which places at the
kerb had a car on them. From the map: stop signs, bus stops, their benches and bins. From the National Bridge Inventory (public domain): the bridge of the I-10.
Inferred: a wire between two poles whose cross-arms look at each other; how many heads a signal's arm carries. Invented: which car stands at a kerb and its colour, what a bin looks like.
"""
import glob
import json
import os
import sys
import tempfile
import xml.etree.ElementTree as ET
from pathlib import Path

import numpy as np
import shapely
from scipy import ndimage
from scipy.spatial import cKDTree
from shapely.geometry import LineString, Point
from shapely.ops import substring

HERE = Path(__file__).resolve().parent
GAME = Path(os.environ.get("GAME", HERE.parents[2] / "game/data/story"))
ATUM, WORK = Path(sys.argv[1]).resolve(), Path(sys.argv[2]).resolve()
# A stretch of the way has a folder of its own beside this file, with leg.json and stands.json. Without one it is the first, whose files lie here.
OWN = HERE / sys.argv[3] if len(sys.argv) > 3 else HERE
LEG = json.loads((OWN / "leg.json").read_text()) if OWN != HERE else {}
READ = json.loads((OWN / "stands.json").read_text())
sys.path.insert(0, str(ATUM))
from kerb import Beside, Cycling, aside, edges, garden_walls, on_yards, survey
from tools.measuring import canopy
from tools.streets.town import Plane
from tools.streets.traced import Along

town = json.loads((GAME / "sm/town.json").read_text())
plane = Plane(town["latitude"], town["longitude"])
ROUTES = [LineString([plane.metres(*p) for p in r]) for r in json.loads((HERE / "map.json").read_text())["strip"]["route"]]
WAYS = [substring(ROUTES[2], *LEG["way"])] if LEG else ROUTES[:2]
WAY = shapely.union_all(WAYS)
SQUARE = shapely.box(436.6 - 77, 1229.86 - 77, 436.6 + 77, 1229.86 + 77)        # round the guest room, which has things of its own

# The masts of the signals, each fitted by hand to its row of points and looked up in the photograph: foot, way of the arm, its length, and how far its street lamp reaches.
MASTS = {
    "ocean_park_23rd": [(-74.4, 580.1, -.82, .57, 4.7, 3.0), (-87.8, 595.1, .52, .85, 6.1, 4.6), (-57.3, 599.5, -.55, -.84, 6.8, 3.0), (-68.3, 611.7, .70, -.71, 3.1, 3.0)],
    "ocean_park_25th": [(29.7, 538.1, -.56, -.83, 7.7, 4.8), (-.5, 533.1, .55, .84, 7.2, 3.0)],
    "ocean_park_mid": [(222.2, 380.7, .58, .81, 9.6, 3.4), (250.4, 390.9, -.60, -.80, 10.0, 3.4)],
    "ocean_park_28th": [(474.0, 198.5, -.85, .52, 5.1, 4.9), (459.8, 212.3, .54, .84, 12.5, 4.9), (496.8, 216.9, -.64, -.77, 10.6, 3.0), (475.7, 235.6, .81, -.58, 5.9, 4.8)],
    "pico_28th": [(42.5, -401.1, -.8, .6, 4.0, 2.9), (28.6, -386.6, .56, .83, 8.6, 2.9), (69.1, -387.6, -.55, -.83, 8.7, 3.0), (52.0, -371.5, .87, -.5, 4.7, 2.9)],
    "rail": [(-370.3, -947.5, -.97, .24, 7.9, 5.2), (-386.9, -916.1, .97, -.26, 7.8, 5.2)],
    "olympic_stewart": [(-422.3, -993.4, .47, .88, 11.0, 5.2), (-396.4, -1014.2, -.81, .58, 8.8, 3.2), (-373.9, -983.4, -.56, -.83, 14.6, 5.9), (-399.2, -962.7, .92, -.38, 13.9, 3.7)],
}
# Street lamps that stand among other things and were read off by hand: foot and the end of the arm.
LAMPS = [(16.9, 547.1, 15.8, 544.9, 10.2), (227.2, 401.9, 225.6, 399.5, 10.0), (245.3, 400.8, 243.9, 398.7, 10.0)]
# Lumps that look like a lamp and are an arm of a pole or a signal, by the photograph.
NOT_LAMPS = [(-39, -506), (-386, -1008), (-197, -1227), (246, 398)]
# Poles with too many wires about them to be found alone: along Nebraska Avenue, fitted to the points of their wires.
NEBRASKA = {"through": (-379.4, -1040.7), "way": (.7158, -.6983), "at": {-142: 21.0, -104: 21.5, -50: 21.0, -33: 13.5, 3.7: 21.5, 62.5: 21.0, 110.5: 21.0}}
# Those of another stretch were read off in the same way, and are in its stands.json.
if LEG: MASTS, LAMPS, NOT_LAMPS, NEBRASKA = READ["masts"], READ["lamps"], READ["not_lamps"], None


def points():
    """x, z, height over the bare ground, for what the survey calls neither ground nor bridge, within 95 m of the way."""
    out = []
    for f in sorted(glob.glob(str(WORK / "laser/*.npz"))):
        i, j = map(int, Path(f).stem.split("_"))
        if shapely.box(i * 128, j * 128, i * 128 + 128, j * 128 + 128).distance(WAY) > 95: continue
        d = survey(f)
        x, z, y, k = (d[q] for q in ("x", "z", "y", "kind"))
        g, at = k == 2, (i * 128 - 4, j * 128 - 4)
        if g.sum() < 50: continue
        low = canopy.surface(*(v[g].astype("f8") for v in (x, z, y)), at, 1.0, (137, 137))
        a, b = ((v - o).round().astype(int).clip(0, 136) for v, o in ((x, at[0]), (z, at[1])))
        h = y - low[b, a]
        q = (k == 1) & (h > .6) & (h < 30)
        out.append(np.c_[x, z, h][q])
    p = np.concatenate(out).astype("f8")
    return p[shapely.dwithin(shapely.points(p[:, :2]), WAY, 85)]


def lumps(p, cell, least, most):
    """What hangs together on a grid seen from above, as rows of indices."""
    g = np.floor((p[:, :2] - p[:, :2].min(0)) / cell).astype(int)
    grid = np.zeros(g.max(0) + 1, bool)
    grid[g[:, 0], g[:, 1]] = True
    names, _ = ndimage.label(grid, np.ones((3, 3)))
    of = names[g[:, 0], g[:, 1]] - 1
    many, order = np.bincount(of), np.argsort(of, kind="stable")
    first = np.r_[0, np.cumsum(many)]
    for k in np.flatnonzero((many >= least) & (many <= most)): yield order[first[k]:first[k + 1]]


def laid(v):
    """Middle, direction, places along and across it."""
    m = v.mean(0)
    u = np.linalg.svd(v - m, full_matrices=False)[2][0]
    return m, u, (v - m) @ u, abs((v - m) @ [-u[1], u[0]])


def levels(h, long, wide):
    """The heights of the cross-arms, the highest first, and how long each is."""
    n, e = np.histogram(h, np.arange(8.5, 27, .3))
    n = ndimage.uniform_filter1d(n.astype(float), 3)
    out = []
    for k in np.argsort(-n):
        y = (e[k] + e[k + 1]) / 2
        q = abs(h - y) < .45
        if n[k] < 1.6 or q.sum() < 5 or any(abs(y - o[0]) < 1.1 for o in out): continue
        reach = np.percentile(long[q], 97) - np.percentile(long[q], 3)
        if reach > 1.0: out.append((float(y), float(np.clip(reach + .15, 1.2, wide))))
        if len(out) == 4: break
    return sorted(out, reverse=True)


def poles(p):
    q = p[(p[:, 2] > 9) & (p[:, 2] < 26)]
    tree, near, found = cKDTree(q[:, :2]), [m[:2] for r in MASTS.values() for m in r], []
    for v in lumps(q, .35, 14, 400):
        m, u, a, w = laid(q[v, :2])
        long = np.percentile(a, 98) - np.percentile(a, 2)
        far = len(tree.query_ball_point(m, 4.)) - len(v)
        if not 1.9 < long < 4.6 or np.percentile(w, 80) > .42 or far > .4 * len(v) or (near and np.hypot(*(np.array(near) - m).T).min() < 9) or SQUARE.contains(Point(m)): continue
        rows = levels(q[v, 2], a, 3.6)
        if rows: found.append({"at": m, "arm": u, "arms": rows, "high": float(np.percentile(q[v, 2], 99.5))})
    c, d = (np.array(NEBRASKA[k]) for k in ("through", "way")) if NEBRASKA else (np.zeros(2), np.ones(2))
    if NEBRASKA: found = [f for f in found if not (abs((f["at"] - c) @ [-d[1], d[0]]) < 5 and -30 < (f["at"] - c) @ d < 270)]
    for s, high in NEBRASKA["at"].items() if NEBRASKA else ():
        rows = [(high - .5, 3.4), (high - 3.0, 3.4), (high - 5.0, 3.4), (12.8, 2.6)] if high > 15 else [(12.8, 2.6)]
        found.append({"at": c + d * (s + 150), "arm": np.array([-d[1], d[0]]), "arms": rows, "high": high, "row": "nebraska"})
    # A wire runs square to the arms that carry it, to the next pole whose arms look back.
    pairs = set()
    for i, one in enumerate(found):
        for side in (-1, 1):
            way = np.array([-one["arm"][1], one["arm"][0]]) * side
            best = None
            for j, two in enumerate(found):
                off = two["at"] - one["at"]
                d_ = np.hypot(*off)
                if i == j or not 14 < d_ < 95 or one.get("row") != two.get("row"): continue
                if off @ way / d_ < np.cos(np.radians(17)) or abs(off @ [-two["arm"][1], two["arm"][0]]) / d_ < np.cos(np.radians(24)): continue
                if best is None or d_ < best[0]: best = (d_, j)
            if best: pairs.add(tuple(sorted((i, best[1]))))
    held = {k for r in pairs for k in r}
    # Alone and far off it may be a roof's edge or a branch.
    keep = [i for i, f in enumerate(found) if i in held or WAY.distance(Point(f["at"])) < 25]
    new = {i: n for n, i in enumerate(keep)}
    rows = [{"at": found[i]["at"].round(2).tolist(), "along": found[i]["arm"].round(3).tolist(), "high": round(max(found[i]["high"], found[i]["arms"][0][0]) + .35, 1), "arms": [[round(a, 1), round(b, 1)] for a, b in found[i]["arms"]]} for i in keep]
    return rows, sorted([new[a], new[b]] for a, b in pairs)


def lamps(p, edge):
    q = p[p[:, 2] > 4.4]
    tree, h = cKDTree(q[:, :2]), q[(q[:, 2] > 6.8) & (q[:, 2] < 13.5)]
    masts = np.array([m[:2] for r in MASTS.values() for m in r] or [[1e9, 1e9]])
    out = [{"at": list(r[:2]), "to": list(r[2:4]), "high": r[4]} for r in LAMPS]
    for v in lumps(h, .4, 4, 90):
        w = h[v]
        m, u, a, e = laid(w[:, :2])
        long = np.ptp(a)
        if not .5 <= long <= 4 or np.percentile(e, 85) > .45 or WAY.distance(Point(m)) > 26 or np.ptp(w[:, 2]) > 2.2: continue
        a0, a1 = m + u * a.min(), m + u * a.max()
        if edge(a0) > edge(a1): a0, a1 = a1, a0
        if not (-4.5 < edge(a0) < 3.5 and edge(a1) > -1.5) or np.hypot(*(masts - m).T).min() < 7: continue
        r = q[tree.query_ball_point(m, 3.2)]
        r = r[~((r[:, 2] > 6.8) & (np.hypot(*(r[:, :2] - m).T) < long / 2 + .2))]
        near = np.minimum(np.hypot(*(r[:, :2] - a0).T), np.hypot(*(r[:, :2] - m).T) * 9)
        high = float(np.median(w[:, 2]))
        if (near > .7).sum() > 1.2 * len(v) or not 8.4 < high < 11.6 or any(np.hypot(*(m - n)) < 4 for n in NOT_LAMPS) or any(np.hypot(*(m - o["at"])) < 6 for o in out): continue
        # The head is seen best. The foot stands at the kerb, straight away from the road.
        g = np.array([edge(a1 + d) - edge(a1 - d) for d in ((2, 0), (0, 2))], float)
        back = -g / max(np.hypot(*g), 1e-6)
        s = np.arange(1.0, 5.1, .2)
        k = next((d for d in s if edge(a1 + back * d) < -.3), 2.4)
        out.append({"at": (a1 + back * max(k + .3, 1.8)).round(2).tolist(), "to": a1.round(2).tolist(), "high": round(high, 1)})
    return out


def cars(p, edge):
    """The lane beside the kerb pulled straight, and in it what is as high and as wide as a car. It works along the way and not along side streets."""
    q = p[p[:, 2] < 2.7]
    e = np.array([edge(v) for v in q[:, :2]]) if len(q) < 1000 else edge(q[:, :2])
    q, fine, out = q[(e > -.6) & (e < 3.9)], 3, []
    for n, way in enumerate(WAYS):
        if n: way = way.difference(WAYS[0].buffer(14))
        for line in getattr(way, "geoms", [way]):
            if line.length < 20: continue
            ss = np.arange(0, line.length, 1.0)
            c = np.array([line.interpolate(s).coords[0] for s in ss])
            t = ndimage.uniform_filter1d(np.gradient(c, axis=0), 9, axis=0, mode="nearest")
            t /= np.hypot(*t.T)[:, None]
            d, k = cKDTree(c).query(q[:, :2])
            v, k = q[d < 17], k[d < 17]
            off = v[:, :2] - c[k]
            s, o = ss[k] + (off * t[k]).sum(1), t[k][:, 0] * off[:, 1] - t[k][:, 1] * off[:, 0]
            g = np.zeros((17 * fine * 2, int(line.length * fine) + 6), "f4")
            np.maximum.at(g, (((o + 17) * fine).astype(int).clip(0, len(g) - 1), (s * fine).astype(int).clip(0, g.shape[1] - 1)), v[:, 2])
            m = ndimage.binary_closing(np.pad(g > 0, 4), np.ones((3, 3)))[4:-4, 4:-4]
            names, _ = ndimage.label(ndimage.binary_opening(m, np.ones((3, 4))))
            for r, sl in enumerate(ndimage.find_objects(names)):
                z = names[sl] == r + 1
                h = g[sl][z]
                h = h[h > 0]
                rows = np.nonzero(z.sum(1) >= .3 * z.shape[1])[0]
                if z.sum() < 26 or len(h) < 12 or not len(rows): continue
                wide, long, top = (rows[-1] - rows[0] + 1) / fine, z.shape[1] / fine, np.percentile(h, 92)
                if not (1.2 <= wide <= 2.7 and 1.1 < top < 2.6 and 2.6 <= long < 60 and z.sum() / z.size > .5): continue
                many = max(1, round((long + .4) / 5.5)) if long > 6.6 else 1
                one = long / many
                if one < 3: continue
                across = (sl[0].start + (rows[0] + rows[-1] + 1) / 2) / fine - 17
                for u in range(many):
                    s1 = sl[1].start / fine + (u + .5) * one
                    a = t[min(int(s1), len(t) - 1)]
                    x = np.array(line.interpolate(s1).coords[0]) + across * np.array([-a[1], a[0]])
                    if SQUARE.contains(Point(x)) or any(np.hypot(*(x - w["at"])) < 4.9 for w in out): continue
                    # They stand on the right and look the way they drive.
                    a = a if across > 0 else -a
                    out.append({"at": x.round(2).tolist(), "yaw": round(float(np.arctan2(-a[0], -a[1])), 3), "top": round(float(top), 2), "off": round(abs(float(across)), 2)})
    return out


# Which car it is nobody knows: a high one for a high one. Paint as cars are in this country, white, grey and black before all.
HIGH, LOW = [("defender_110", 3), ("wrangler_jk", 5), ("vw_t1", 1)], [("model_y", 9), ("volvo_s90", 7), ("porsche_930", 1)]
PAINT = [("#e6e7e6", 25), ("#17181a", 19), ("#6d7175", 17), ("#a9adb0", 13), ("#2b4262", 9), ("#6e1d1f", 6), ("#3c4a3e", 4), ("#8a7f6c", 4), ("#4f6f83", 3)]


def choose(rows, seed):
    """Each by its own place, so that one car more or less at a kerb changes no other."""
    for r in rows:
        rng = np.random.default_rng([seed, *(int(v) + 9999 for v in r["at"])])
        kinds = HIGH if r.pop("top") > 1.78 else LOW
        for key, of in (("car", kinds), ("paint", PAINT)):
            w = np.array([v for _, v in of], float)
            if key not in r: r[key] = of[rng.choice(len(of), p=w / w.sum())][0]
    return rows


def fit_parked(stand, beside, fixed=()):
    """Keep the survey and the paint. Change an inferred model only if a lane lost room.

    Some cars were measured in a lane which traffic already closes. Use the same
    per-lane limits and rounding as solid.py, so those cars stay where they were.
    """
    from tools.streets import envelope
    from solid import size

    known = envelope.read(HERE / "solid.npz")[2]
    sizes = {name: size(name)[:2] for name in {r["car"] for r in stand} | dict(HIGH + LOW).keys()}
    boxes = envelope.boxes([(*r["at"], *sizes[r["car"]][::-1], r["yaw"]) for r in stand])
    bad = beside.way.obstructions(np.round(boxes * 64) / 64, known)
    changed = []
    for i in np.unique(bad // 4):
        r = stand[i]
        if i in fixed: continue
        long, wide = sizes[r["car"]]
        family = HIGH if r["car"] in dict(HIGH) else LOW
        smaller = [name for name, _ in family if sizes[name][0] < long and sizes[name][1] <= wide]
        if not smaller: continue
        model = min(smaller, key=sizes.get)
        clear, to = beside.park(r["at"], r["yaw"], *sizes[model][::-1])
        r.update(car=model, at=to.round(2).tolist())
        changed.append((i, clear))
    return changed


def mapped(edge):
    root = ET.parse(HERE / "map.osm").getroot()
    at = {n.get("id"): plane.metres(float(n.get("lon")), float(n.get("lat"))) for n in root.iter("node")}
    tags = {n.get("id"): {t.get("k"): t.get("v") for t in n.iter("tag")} for n in root.iter("node")}
    roads = [([n.get("ref") for n in w.iter("nd") if n.get("ref") in at], {t.get("k"): t.get("v") for t in w.iter("tag")}) for w in root.iter("way")]
    roads = [(n, t) for n, t in roads if "highway" in t and t["highway"] not in ("footway", "cycleway", "path", "steps", "pedestrian") and len(n) > 1]
    joins = {}
    for nodes, _ in roads:
        for k in set(nodes): joins[k] = joins.get(k, 0) + (1 if k in (nodes[0], nodes[-1]) else 2)
    signs, stops = [], []

    def beside(p, way):
        """Behind the kerb to the right of somebody who drives that way."""
        right = np.array([-way[1], way[0]])
        for d in np.arange(1.5, 14, .25):
            if edge(p + right * d) < -.4: return p + right * (d + .15)

    for nodes, t in roads:
        line = [np.array(at[k]) for k in nodes]
        for i, k in enumerate(nodes):
            if tags[k].get("highway") != "stop" or WAY.distance(Point(at[k])) > 35 or SQUARE.contains(Point(at[k])): continue
            # It looks at whoever drives towards the nearer crossing.
            reach = {}
            for step in (1, -1):
                far, n = 0.0, i
                while 0 <= n + step < len(nodes):
                    far += float(np.hypot(*(line[n + step] - line[n])))
                    n += step
                    if joins.get(nodes[n], 0) > 2: break
                if n != i: reach[step] = far
            step = {"forward": 1, "backward": -1}.get(tags[k].get("direction") or tags[k].get("stop:direction")) or min(reach, key=reach.get)
            n = i + step if 0 <= i + step < len(nodes) else i
            way = line[n] - line[i] if n != i else line[i] - line[i - step]
            way = way / np.hypot(*way)
            foot = beside(line[i], way)
            if foot is None or any(np.hypot(*(foot - s["at"])) < 3 for s in signs): continue
            signs.append({"at": foot.round(2).tolist(), "to": (-way).round(3).tolist(), "all": tags[k].get("stop") == "all"})
    for k, t in tags.items():
        if t.get("highway") != "bus_stop" or WAY.distance(Point(at[k])) > 30: continue
        p = np.array(at[k])
        g = np.array([edge(p + d) - edge(p - d) for d in ((3, 0), (0, 3))], float)
        g /= max(np.hypot(*g), 1e-6)
        # The post a step behind the kerb, whatever the map says.
        s = next((d for d in np.arange(-6, 6, .2) if edge(p + g * d) > -.7), 0.0)
        p = p + g * s
        # Its canopies are blue and round in the photograph at three of the six; the others have trees above them.
        stops.append({"at": p.round(2).tolist(), "to": g.round(3).tolist(), "canopy": t.get("shelter") == "yes", "bench": t.get("bench") == "yes", "bin": t.get("bin") == "yes"})
    return signs, stops


# The I-10 over Stewart Street. Heights, outline, walls and the barrier between the carriageways out of the laser. National Bridge Inventory, structure 53 1600: concrete tee beams in three spans, the
# longest 21 m, 41.8 m long, 42.9 m wide, skewed, 4.64 m clear, of 1965. How many columns and beams there are nobody wrote down.
# It has no railing: at both edges the laser shows the wall, 3 m high, and nothing beside it. That it stands on a foot of concrete, is laid in lengths and is parted where the deck is, is how the state builds them, not measured.
BRIDGE = {"zero": [-167.0, -605.75], "way": [.95578, -.29409], "edge": [-21.4, 21.4], "ends": [[-37.6, 13.0], [-13.1, 32.9]], "deck": [[-40, 52.95], [-15, 53.08], [0, 53.15], [15, 53.2], [40, 53.3]],
          "slab": .2, "beam": [1.3, .36, 2.45], "bents": [.25, .75], "column": [.9, 6.1], "barrier": .75, "middle": 0.0, "clear": 4.64, "joints": .05, "panels": {"long": 7.3, "wide": .02, "foot": .81},
          "walls": [{"side": -1, "line": [[-75, -22.9], [-50, -21.9], [-40, -21.3], [-30, -20.9], [-20, -20.85], [0, -21.1], [10, -21.4], [20, -21.8], [30, -22.8], [40, -23.3], [75, -23.4]], "top": 56.2},
                    {"side": 1, "line": [[-75, 23.2], [-50, 22.9], [-30, 22.3], [-20, 22.0], [0, 21.6], [20, 21.3], [30, 21.2], [40, 21.5], [50, 21.85], [75, 22.6]], "top": 56.1}]}


if __name__ == "__main__":
    p, edge = points(), edges(WORK / (f"{OWN.name}_lanes.npz" if LEG else "pw/lanes.npz"))
    rows, pairs = poles(p)
    lights = lamps(p, edge)
    moved = []
    for r in rows + lights:
        to = aside(r["at"], edge).round(2).tolist()
        if to != r["at"]: moved.append(float(np.hypot(to[0] - r["at"][0], to[1] - r["at"][1])))
        r["at"] = to
    # Where the survey flew over empty kerbs early in the morning, stands.json has those of a photograph at noon, with the paint they have there.
    # Whoever drove down the Incline while the plane passed does not stand there.
    ends = READ.get("no_parking")
    rows_ = [r for r in cars(p, edge) if not ends or not ends[0] < WAY.project(Point(r["at"])) < ends[1]]
    seen = [{"top": 1.5, **r} for r in READ.get("cars", [])]
    stand = [r for r in rows_ if not any(np.hypot(*np.subtract(r["at"], q["at"])) < 5.5 for q in seen)] + seen
    fixed = {i for i, r in enumerate(stand) if "car" in r}
    choose(stand, 1965)
    signs, stops = mapped(edge)
    beside = Beside()
    masts = []
    for name, some in MASTS.items():
        main = max(some, key=lambda m: m[4])
        for x, z, a, b, arm, lamp in some:
            at = aside([x, z], edge).round(2).tolist()
            if at != [x, z]: moved.append(float(np.hypot(at[0] - x, at[1] - z)))
            to = beside(at, .406)
            at = at if to is None else to.round(2).tolist()
            masts.append({"id": name, "at": at, "to": [a, b], "arm": arm, "lamp": lamp, "group": int(abs(a * main[2] + b * main[3]) < .7)})
    # What stands behind the drawn kerb may still be in the way of a car that cuts a corner.
    for some, thick in ((rows, .36), (lights, .2), (signs, .08), (stops, .15)):
        for r in some:
            to = beside(r["at"], thick)
            if to is not None: r["at"] = to.round(2).tolist()
    over, in_lane, lanes, green = [], 0, Cycling(json.loads((HERE / "traced.json").read_text()), plane, Along), []
    for r in stand:
        long, wide = json.loads((GAME.parents[1] / "assets/cars" / r["car"] / "sheet.json").read_text())["size"][:2]
        off = lanes.off(r["at"], r["yaw"], wide, long)
        if (far := float(np.hypot(*np.subtract(off, r["at"])))) > .01: green.append(far); r["at"] = off.round(2).tolist()
        out, to = beside.park(r["at"], r["yaw"], wide, long)
        in_lane += not out
        if to is not r["at"] and np.hypot(*np.subtract(to, r["at"])) > .01:
            over.append(float(np.hypot(*np.subtract(to, r["at"]))))
            r["at"] = to.round(2).tolist()
    fitted = fit_parked(stand, beside, fixed)
    in_lane -= sum(clear for _, clear in fitted)
    print(len(fitted), "shorter cars at tight turns")
    plan = {"about": __doc__.split("\n")[0], "tile": 64, "poles": rows, "wires": pairs, "lamps": lights, "stops": signs, "buses": stops, "signals": masts, "cars": stand, "decks": READ.get("decks", []) if LEG else [BRIDGE], "rails": READ.get("rails", []), "footbridges": READ.get("footbridges", []), "viaducts": READ.get("viaducts", [])}
    text = json.dumps(plan, separators=(",", ":")).replace('],"', '],\n"').replace("},{", "},\n{")
    (OWN / "street.json").write_text(text + "\n")
    # What the engine's other parts set up in the game: lights, cars, and what stops whoever leaves the road. tools/story_web.py brings the cars that a block.json names.
    seen = json.loads((OWN / "edges.json").read_text())["edges"]
    kept = garden_walls(seen)
    if LEG:
        # What stops a car is seen: the parcel with the plain houses draws the same walls.
        from tools.houses import dress, scattered
        kept = on_yards(kept, beside, READ.get("rails", []), stops)
        drawn = GAME / f"sm_houses_{OWN.name}"
        raw = json.dumps({**json.loads((OWN / "houses_measured.json").read_text()), **scattered.bordered({"edges": kept}, scattered.Ground(GAME / "sm"))})
        with tempfile.TemporaryDirectory() as made:
            dress.dress(json.loads(raw), json.loads((drawn / "styles.json").read_text()), made, raw.encode())
            for name in ("index.json", "records.bin", "roofs.bin", "boxes.bin"): (drawn / name).write_bytes((Path(made) / name).read_bytes())
    walls = [[*w["from"], *w["to"], w["high"]] for w in kept]
    print(len(green), f"cars moved off the cycle lane to the kerb, by up to {max(green, default=0):.2f} m;", len(walls), "garden walls,", len(seen) - len(walls), "boards left out")
    into = GAME / ("sm_street" + (f"_{OWN.name}" if LEG else ""))
    into.mkdir(exist_ok=True)
    (into / "block.json").write_text(json.dumps({"cars": stand, "signals": masts, "walls": walls}, separators=(",", ":")) + "\n")
    # Where this stretch runs, a point every 50 m: the game opens and closes it by how far away that is.
    ways = GAME / "sm_streets/ways.json"
    every = json.loads(ways.read_text()) if ways.exists() else {}
    every["_" + OWN.name if LEG else ""] = [[round(v) for v in line.interpolate(s).coords[0]] for line in WAYS for s in np.arange(0, line.length + 49, 50)]
    ways.write_text(json.dumps({k: every[k] for k in ("", "_olympic", "_shore") if k in every}, separators=(",", ":")) + "\n")
    print(len(rows), "poles", len(pairs), "spans", len(lights), "lamps", len(signs), "stop signs", len(stops), "bus stops", len(masts), "masts", len(stand), "cars;", len(moved), "stood on drawn asphalt and moved by up to", round(max(moved, default=0), 1), "m;", beside.told() + ";", len(over), "cars moved over to the kerb, by up to", round(max(over, default=0), 2), "m,", in_lane, "stand in a lane")
