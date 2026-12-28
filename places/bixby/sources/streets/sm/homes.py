"""The houses and gardens along the first part of the way, whole: roofs out of the laser's points, their colours out of the photograph, what grows and what is paved between them out of its infrared.

    python3 homes.py ATUM WORK measure      # WORK/homes_points.npz (USGS, Los Angeles 2023) and WORK/homes_photo.npz (NAIP 2020, 2022, 2024) -> homes.json and yards.webp beside this file. 1 minute
    python3 homes.py ATUM WORK draw         # -> game/data/story/sm_homes. 1 minute

What is measured: every slope of a roof with its height and its edges, chimneys, the colour of roofs, lawns, beds, drives and paths where no tree hides them. What is inferred: which side looks at the street (the nearest street that is no alley), where a wall
stands below its eave, a garage where a drive ends at a wall, and the kind of house by its size, its height and its roof. What is invented: windows, doors, paint, sills, gutters, vents, meters. No house was looked at one by one, and there is no number, name or address.
"""
import json
import math
import os
import sys
import xml.etree.ElementTree as ET
import zlib
from multiprocessing import Pool
from pathlib import Path

import numpy as np
import shapely
import shapely.affinity
from PIL import Image
from scipy import ndimage
from scipy.interpolate import RegularGridInterpolator
from scipy.spatial import cKDTree
from shapely.geometry import LineString, Point, Polygon

HERE = Path(__file__).resolve().parent
ATUM, WORK = Path(sys.argv[1]), Path(sys.argv[2])
sys.path.insert(0, str(ATUM))
from tools.houses import homes, planes                      # noqa: E402
from tools.houses.scattered import Ground                   # noqa: E402
from tools.streets import gardens                          # noqa: E402
from tools.streets.town import Plane                        # noqa: E402

TOWN = HERE / "../../../game/data/story/sm"
OUT = HERE / "../../../game/data/story/sm_homes"
CELL = 0.25                                                 # metres of yards.webp
GARDEN = 26.0                                               # metres from a house to where its garden ends at the latest
# How far each photograph lies beside the laser, in metres: where their infrared agrees best with the laser's brightness.
SHIFT = {"y2020": (-0.5, -0.3), "y2022": (-0.6, -0.7), "y2024": (1.3, -0.5)}
# The square round the guest room has houses of its own: sm_dewey_block.gd.
SQUARE = [363.4, 1154.2, 513.4, 1304.2]


def plane():
    t = json.loads((TOWN / "town.json").read_text())
    return Plane(t["latitude"], t["longitude"])


def osm():
    """(houses [(id, ring, height or None)], streets, alleys) of the map."""
    pl, t = plane(), ET.parse(HERE / "map.osm").getroot()
    at = {e.get("id"): pl.metres(float(e.get("lon")), float(e.get("lat"))) for e in t.iter("node")}
    houses, streets, alleys = [], [], []
    for e in t.iter("way"):
        tags = {g.get("k"): g.get("v") for g in e.iter("tag")}
        line = [at[r.get("ref")] for r in e.iter("nd") if r.get("ref") in at]
        if "building" in tags and len(line) > 3:
            try: high = float(tags.get("height", "").split()[0])
            except (ValueError, IndexError): high = None
            houses.append((e.get("id"), line, high))
        elif len(line) > 1 and tags.get("highway") in ("residential", "secondary", "tertiary", "primary", "unclassified"): streets.append(LineString(line))
        elif len(line) > 1 and tags.get("highway") == "service": alleys.append(LineString(line))
    return houses, streets, alleys


def bare(d):
    """The ground of the survey itself, every metre."""
    g = d["kind"] == 2
    x0, z0 = np.floor(d["x"].min()), np.floor(d["z"].min())
    w, h = int(d["x"].max() - x0) + 1, int(d["z"].max() - z0) + 1
    key = (d["z"][g] - z0).astype(int) * w + (d["x"][g] - x0).astype(int)
    c = np.bincount(key, minlength=w * h)
    s = np.where(c > 0, np.bincount(key, d["y"][g], w * h) / np.maximum(c, 1), np.nan).reshape(h, w)
    near = ndimage.distance_transform_edt(np.isnan(s), return_distances=False, return_indices=True)
    f = RegularGridInterpolator((z0 + np.arange(h) + 0.5, x0 + np.arange(w) + 0.5), ndimage.gaussian_filter(s[tuple(near)], 1.5), bounds_error=False, fill_value=None)
    return lambda x, z: f(np.stack([z, x], -1))


class Photo:
    def __init__(self, file):
        self.d = {k: v for k, v in np.load(file).items()}
        self.at, self.step = self.d["at"], float(self.d["step"])

    def __call__(self, x, z, year):
        """Red, green, blue, infrared of 0 to 255."""
        dx, dz = SHIFT[year]
        spots = [(np.asarray(z) + dz - self.at[1]) / self.step - 0.5, (np.asarray(x) + dx - self.at[0]) / self.step - 0.5]
        return np.stack([ndimage.map_coordinates(self.d[year][c].astype("f4"), spots, order=1) for c in range(4)], -1)


def points():
    d = np.load(WORK / "homes_points.npz")
    keep = d["kind"] != 7
    return {k: d[k][keep].astype(float) for k in d.files}


def linear(rgb):
    c = np.asarray(rgb, float) / 255
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def measure():
    d, photo = points(), Photo(WORK / "homes_photo.npz")
    ground = bare(d)
    houses, _, _ = osm()
    x0, z0, x1, z1 = d["x"].min(), d["z"].min(), d["x"].max(), d["z"].max()
    hints = [(i, r, h) for i, r, h in houses if x0 < np.mean(r, 0)[0] < x1 and z0 < np.mean(r, 0)[1] < z1]
    # Boughs over a roof: higher than the map knows this house to be.
    over = d["y"] - ground(d["x"], d["z"])
    most = np.full(len(over), 8.5)
    for _, ring, h in hints:
        if h is None: continue
        shape = Polygon(ring).buffer(1.5)
        a, b, c, e = shape.bounds
        k = np.nonzero((d["x"] > a) & (d["x"] < c) & (d["z"] > b) & (d["z"] < e))[0]
        k = k[shapely.contains_xy(shape, d["x"][k], d["z"][k])]
        most[k] = h * 1.25 + 1.4
    k = over < most
    found = planes.houses(d["x"][k], d["y"][k], d["z"][k], ground, [(i, r) for i, r, _ in hints])
    out = []
    for h in found:
        c, s = math.cos(h["yaw"]), math.sin(h["yaw"])
        turn = np.array([[c, -s], [s, c]])

        def tone(shape):
            a, b, c_, d_ = shape.bounds
            gx, gz = np.meshgrid(np.arange(a, c_, 0.4), np.arange(b, d_, 0.4))
            m = shapely.contains_xy(shape.buffer(-0.4), gx, gz)
            if m.sum() < 6: return None
            p = np.c_[gx[m], gz[m]] @ turn.T + h["at"]
            v = np.median(np.stack([np.median(photo(p[:, 0], p[:, 1], y), 0) for y in SHIFT]), 0)
            return v
        whole = shapely.unary_union([r["shape"] for r in h["roofs"]])
        area = whole.area
        t = tone(whole)
        if t is None: continue
        green = (t[3] - t[0]) / (t[3] + t[0] + 1)
        if h["id"] is None and (green > 0.1 or len(h["roofs"]) / area > 0.16 or h["true"] < 0.6): continue
        if h["true"] < 0.5: continue
        # A bough that nobody could tell from the roof stands over it, small and steep and green.
        roofs = []
        for r in h["roofs"]:
            v = tone(r["shape"])
            if v is not None and (v[3] - v[0]) / (v[3] + v[0] + 1) > 0.16 and len(h["roofs"]) > 1: continue
            roofs.append({"shape": [np.round(q.coords, 2).tolist() for q in (r["shape"].exterior, *r["shape"].interiors)], "plane": np.round(r["plane"], 4).tolist(),
                          "tone": None if v is None else np.round(linear(v[:3]) * 0.8 + 0.01, 3).tolist()})
        if not roofs: continue
        out.append({"id": h["id"], "at": np.round(h["at"], 2).tolist(), "yaw": round(h["yaw"], 5), "true": round(h["true"], 2), "roofs": roofs, "stacks": h.get("stacks", [])})
    (HERE / "homes.json").write_text("[\n" + ",\n".join(json.dumps(h, separators=(",", ":")) for h in out) + "\n]\n")
    print(len(out), "houses,", sum(len(h["roofs"]) for h in out), "slopes, of the survey's cells on them within 15 cm:", np.median([h["true"] for h in out]))
    yards(d, over, photo, out, (x0, z0, x1, z1))


def yards(d, over, photo, found, bounds):
    """What the ground is: red a lawn, green a bed, blue paved, alpha where no tree hid it. What is left is bare earth."""
    x0, z0 = np.floor(bounds[0] / 64) * 64, np.floor(bounds[1] / 64) * 64
    w, h = int(np.ceil((bounds[2] - x0) / 64) * 64 / CELL), int(np.ceil((bounds[3] - z0) / 64) * 64 / CELL)
    key = ((d["z"] - z0) / CELL).astype(int) * w + ((d["x"] - x0) / CELL).astype(int)
    first = d["nth"] == 1

    def top(v, m, how):
        out = np.full(w * h, np.nan)
        if how == "max":
            o = np.lexsort((v[m], key[m]))
            k = key[m][o]
            e = np.r_[np.nonzero(np.diff(k))[0], len(k) - 1]
            out[k[e]] = v[m][o][e]
        else:
            c = np.bincount(key[m], minlength=w * h)
            out = np.where(c > 0, np.bincount(key[m], v[m], w * h) / np.maximum(c, 1), np.nan)
        return out.reshape(h, w)

    def filled(a, most=1e9):
        gone, near = ndimage.distance_transform_edt(np.isnan(a), return_indices=True)
        return np.where(gone < most, a[tuple(near)], np.nan)
    high = filled(top(over, first, "max"))
    light = ndimage.median_filter(filled(top(d["light"], over < 0.25, "mean"), 6), 3)
    gx, gz = np.meshgrid(x0 + (np.arange(w) + 0.5) * CELL, z0 + (np.arange(h) + 0.5) * CELL)
    seen = [photo(gx, gz, y) for y in SHIFT]
    green = np.median([(a[..., 3] - a[..., 0]) / (a[..., 3] + a[..., 0] + 1) for a in seen], 0)
    mid = np.median(seen, 0)
    bright = mid[..., :3].mean(-1)
    tan = (mid[..., 0] - mid[..., 2]) / (bright + 1)
    open_ = ndimage.maximum_filter(high, 3) < 0.35
    low = (high >= 0.18) & (high < 2.2)
    lo, hi = np.nanpercentile(light, [2, 98])
    lit = np.nan_to_num((light - lo) / (hi - lo), nan=0.6)
    lawn = ndimage.gaussian_filter((open_ & (green > 0.11)).astype("f4"), 1.0)
    bed = ndimage.gaussian_filter((low & (green > 0.03) | (~open_ & (high > 0.35) & (green > 0.0))).astype("f4"), 1.2)
    paved = ndimage.gaussian_filter((open_ & (green < 0.02) & (bright > 118) & (tan < 0.24) & (lit > 0.3)).astype("f4"), 1.0)
    # Under trees the laser's own light tells stone from soil, where a pulse came through.
    under = high > 2.2
    all_ = np.stack([lawn, bed, paved, np.full_like(lawn, 0.42)])
    kind = all_.argmax(0)
    # Neither a scrap of a lawn nor one of paving.
    for k, least in ((0, 40), (2, 40), (1, 12)):
        lab, n = ndimage.label(kind == k)
        if n: kind[np.isin(lab, np.nonzero(np.bincount(lab.ravel()) < least)[0]) & (lab > 0)] = 3
    kind = ndimage.median_filter(kind, 3)
    # A garden belongs to a house. Farther off is open land, and the photograph's own colours tell more of that than three kinds do.
    built = np.zeros((h // 4, w // 4), bool)
    for one in found:
        c, s = math.cos(one["yaw"]), math.sin(one["yaw"])
        for r in one["roofs"]:
            p = np.asarray(Polygon(r["shape"][0]).exterior.segmentize(0.7).coords) @ np.array([[c, s], [-s, c]]) + one["at"]
            i, j = ((p[:, 0] - x0) / CELL / 4).astype(int), ((p[:, 1] - z0) / CELL / 4).astype(int)
            m = (i >= 0) & (j >= 0) & (i < built.shape[1]) & (j < built.shape[0])
            built[j[m], i[m]] = True
    far = ndimage.distance_transform_edt(~built)
    far = np.kron(far, np.ones((4, 4)))
    kind[far > GARDEN + 3 * (ndimage.gaussian_filter(np.random.default_rng(1).normal(size=far.shape), 12) * 40).clip(-1, 1)] = 3
    picture = np.stack([(kind == k) * 255 for k in range(3)] + [np.where(under, 0, 255)], -1).astype("u1")
    Image.fromarray(picture).save(HERE / "yards.webp", lossless=True, exact=True)
    (HERE / "yards.json").write_text(json.dumps({"at": [float(x0), float(z0)], "cell": CELL}) + "\n")
    print("yards", picture.shape, [round(float((kind == k).mean()), 3) for k in range(4)])


class Yards:
    def __init__(self):
        said = json.loads((HERE / "yards.json").read_text())
        self.at, self.cell, self.what = said["at"], said["cell"], np.asarray(Image.open(HERE / "yards.webp").convert("RGBA"))

    def __call__(self, x, z):
        """The share of lawn, bed and paving at places."""
        spots = [(np.asarray(z) - self.at[1]) / self.cell - 0.5, (np.asarray(x) - self.at[0]) / self.cell - 0.5]
        return np.stack([ndimage.map_coordinates(self.what[..., k].astype("f4") / 255, spots, order=1, cval=0) for k in range(3)], -1)

    def share(self, middle, way, wide, long, band):
        """How much of a rectangle that begins at `middle` and runs `long` metres along `way` is of one kind."""
        out = np.array([-way[1], way[0]])
        s, t = np.meshgrid(np.linspace(0.3, long, 9), np.linspace(-wide / 2, wide / 2, 9))
        p = np.asarray(middle) + s[..., None] * way + t[..., None] * out
        i, j = ((p[..., 0] - self.at[0]) / self.cell).astype(int), ((p[..., 1] - self.at[1]) / self.cell).astype(int)
        m = (i >= 0) & (j >= 0) & (i < self.what.shape[1]) & (j < self.what.shape[0])
        return float((self.what[j[m], i[m], band] > 127).mean()) if m.any() else 0.0


# Linear shares of the light that paint sends back: a wall called white has some 0.6, the greys and greens of these streets 0.1 to 0.4.
WALLS = {
    "bungalow": [(0.55, 0.49, 0.37), (0.6, 0.57, 0.5), (0.4, 0.33, 0.22), (0.27, 0.31, 0.24), (0.5, 0.38, 0.26), (0.24, 0.3, 0.34), (0.62, 0.61, 0.57), (0.36, 0.36, 0.33), (0.52, 0.44, 0.26)],
    "cottage": [(0.6, 0.6, 0.57), (0.2, 0.27, 0.32), (0.3, 0.36, 0.3), (0.48, 0.44, 0.33), (0.1, 0.13, 0.16), (0.53, 0.48, 0.3), (0.33, 0.35, 0.36)],
    "ranch": [(0.5, 0.46, 0.38), (0.34, 0.28, 0.2), (0.58, 0.56, 0.51), (0.26, 0.28, 0.26), (0.42, 0.34, 0.24), (0.3, 0.33, 0.35)],
    "spanish": [(0.63, 0.59, 0.51), (0.57, 0.47, 0.33), (0.5, 0.36, 0.24), (0.64, 0.62, 0.57), (0.55, 0.42, 0.31)],
    "modern": [(0.63, 0.63, 0.6), (0.33, 0.33, 0.31), (0.52, 0.5, 0.44), (0.09, 0.09, 0.092), (0.42, 0.4, 0.36), (0.22, 0.21, 0.19)],
    "flats": [(0.55, 0.5, 0.4), (0.6, 0.58, 0.54), (0.42, 0.36, 0.26), (0.45, 0.47, 0.43)],
}
DOORS = [(0.3, 0.05, 0.04), (0.05, 0.1, 0.16), (0.16, 0.08, 0.04), (0.04, 0.12, 0.09), (0.02, 0.02, 0.022), (0.55, 0.36, 0.08), (0.7, 0.7, 0.68)]
WHITE, BRONZE, WOOD = (0.68, 0.68, 0.65), (0.035, 0.03, 0.027), (0.17, 0.09, 0.05)


def looks(h, whole, ground, streets, alleys, yard, all_):
    """What is said of one house: see tools/houses/homes.py LOOK."""
    seed = zlib.crc32(("%.0f %.0f" % tuple(h["at"])).encode())
    dice = np.random.default_rng(seed)
    pick = lambda some: some[dice.integers(len(some))]
    at = np.asarray(h["at"])
    turn = np.array([[math.cos(h["yaw"]), -math.sin(h["yaw"])], [math.sin(h["yaw"]), math.cos(h["yaw"])]])
    near = min(streets, key=lambda s: s.distance(Point(at)))
    alley = min(alleys, key=lambda s: s.distance(Point(at))) if alleys else None
    toward = lambda line: np.asarray(line.interpolate(line.project(Point(at))).coords[0]) - at
    outs = [turn @ np.array(o)[[0, 2]] for o in homes.OUT]
    front = int(np.argmax([o @ toward(near) for o in outs]))
    area = whole.area
    g = float(ground(at[:1], at[1:])[0])
    own = [(r, Polygon(r["shape"][0], r["shape"][1:])) for r in h["roofs"]]
    flat = sum(p.area for r, p in own if math.hypot(*r["plane"][:2]) < 0.07) / max(sum(p.area for _, p in own), 1)
    high = float(np.percentile([np.dot(r["plane"][:2], p.representative_point().coords[0]) + r["plane"][2] - g for r, p in own if p.area > 3 or len(own) == 1] or [3], 80))
    place = shapely.affinity.affine_transform(whole, [*turn.ravel(), *at])
    small = area < 62 and any(o is not h and o["area"] > area and np.hypot(*(np.asarray(o["at"]) - at)) < 32 for o in all_)
    steep = [r for r, p in own if math.hypot(*r["plane"][:2]) >= 0.07 and r["tone"] and p.area > 4]
    red = np.median([r["tone"][0] / max(r["tone"][2], 0.02) for r in steep]) if steep else 1
    if small: kind = "shed"
    elif flat > 0.6: kind = "flats" if high > 5 and area > 330 else "modern" if high > 5 or dice.random() < 0.45 else "spanish"
    elif red > 1.75: kind = "spanish"
    elif area > 190 and high < 5: kind = "ranch"
    elif high > 5: kind = pick(["cottage", "modern", "bungalow"])
    else: kind = pick(["bungalow", "bungalow", "cottage", "ranch"])
    walls = WALLS.get(kind) or WALLS["bungalow"]
    wall = tuple(float(np.clip(c * dice.uniform(0.92, 1.05), 0, 0.66)) for c in pick(walls))
    trim = {"modern": wall, "spanish": wall, "flats": WHITE}.get(kind, WHITE)
    frame = {"modern": BRONZE, "spanish": pick([WOOD, BRONZE, WHITE])}.get(kind, pick([WHITE, WHITE, WHITE, BRONZE]))
    said = dict(kind=kind, seed=int(seed), front=front, wall=wall, trim=trim, frame=frame, door=pick(DOORS) if kind != "spanish" else WOOD, garage=pick([WHITE, WHITE, wall, WOOD if kind in ("modern", "spanish") else wall]),
                skin={"cottage": "boards", "modern": pick(["smooth", "stucco"]), "shed": pick(["stucco", "boards"])}.get(kind, "stucco"), overhang={"modern": 0.35, "spanish": 0.3, "shed": 0.25}.get(kind, 0.45))
    tone = lambda some, other: tuple(np.median([r["tone"] for r in some], 0).tolist()) if some else other
    said["roof"] = ("tile" if red > 1.75 else "metal" if kind == "modern" and steep and min(tone(steep, (0,))) > 0.4 else "shingle", tone(steep, (0.14, 0.13, 0.12)))
    flats = [r for r, _ in own if math.hypot(*r["plane"][:2]) < 0.07 and r["tone"]]
    said["flat"] = (pick(["felt", "gravel"]), tone(flats, (0.4, 0.4, 0.38)))
    said["stacks"] = h.get("stacks", [])
    # A drive that ends at a wall has a gate there. A shed beside the alley opens to it.
    best = (0.0, None)
    inner = place.buffer(-0.1)
    shapely.prepare(inner)
    for side, o in enumerate(outs):
        if side == (front + 2) % 4 and not small: continue
        ring = np.asarray(place.exterior.segmentize(1.0).coords) if isinstance(place, Polygon) else np.zeros((0, 2))
        free = ~shapely.intersects(inner, shapely.linestrings(np.stack([ring + o * 0.4, ring + o * 5], 1))) if len(ring) else []
        for p in ring[free]:
            open_ = yard.share(p, o, 3.4, 5.0, 2)
            if open_ > best[0]: best = (open_, p.tolist())
    if best[0] > 0.72 and (small or area < 330): said["garage_at"] = best[1]
    elif small and alley is not None and alley.distance(place) < 9: said["garage_at"] = (at + toward(alley) * 0.9).tolist()
    return said


_ground = None


def _begin():
    global _ground
    _ground = Ground(TOWN)


def _one(job):
    """The houses of one square of the town, drawn."""
    name, some = job
    d, told = homes.Drawn(), []
    for h, said in some:
        house = {**h, "roofs": [{"shape": Polygon(r["shape"][0], r["shape"][1:]).buffer(0), "plane": r["plane"]} for r in h["roofs"]]}
        said = {**said, "tones": [r["tone"] for r in h["roofs"]] if said["roof"][0] != "tile" else None}
        if said["tones"] is None: del said["tones"]
        else:
            # A slope keeps its own colour where the photograph has it, drawn towards the house's: the sun stood on one side of it.
            said["tones"] = [None if t is None else tuple(0.35 * np.asarray(t) + 0.65 * np.asarray(said["roof"][1] if math.hypot(*r["plane"][:2]) >= 0.07 else said["flat"][1])) for t, r in zip(said["tones"], h["roofs"])]
        got = homes.draw(d, house, _ground, said)
        if got: told.append(got)
    return name, d, told


GREENS = [(58, 78, 38), (84, 94, 58), (44, 62, 34), (108, 116, 90), (74, 88, 40), (66, 74, 46), (96, 100, 52)]
FLOWERS = [(170, 62, 112), (122, 106, 152), (172, 172, 152), (176, 92, 60)]


def planted(told, garden, kinds, yard, streets):
    """Shrubs in the beds along the fronts, behind the trees of plants.py in sm_plants. Each front has a hand of its own: clipped and even, or this and that. All of it is invented but for where a bed can be."""
    folder = HERE / "../../../game/data/story/sm_plants"
    said = json.loads((folder / "trees.json").read_text())
    rows = np.frombuffer(zlib.decompress((folder / "trees.bin").read_bytes(), 15), "<f4").reshape(-1, 6)
    rows = rows[:said["trees"] - said.get("beds", 0)]
    kind = said["kinds"].index("garden")
    away = shapely.unary_union([Polygon(r).buffer(0.55) for r in (*garden["drives"], *garden["paths"])])
    solid = shapely.unary_union([Polygon(r).buffer(0.25) for t in told for r in t["outline"]])
    out = []
    for t in told:
        if not t["doors"]: continue
        x, z, ox, oz = t["doors"][0][:4]
        dice = np.random.default_rng(zlib.crc32(("%.0f %.0f bed" % (x, z)).encode()))
        clipped, own = dice.random() < 0.35, [GREENS[k] for k in dice.permutation(len(GREENS))[:3]]
        for ring in t["outline"]:
            ring = np.asarray(shapely.geometry.polygon.orient(Polygon(ring), 1.0).exterior.coords)
            for a, b in zip(ring, ring[1:]):
                long = float(np.linalg.norm(b - a))
                n = np.array([b[1] - a[1], a[0] - b[0]]) / max(long, 1e-6)
                if long < 1.2 or abs(n @ (ox, oz)) < 0.9 and dice.random() < 0.6 or n @ (ox, oz) < -0.5: continue
                step = 0.85 if clipped else 1.15
                for s in np.arange(step / 2, long, step):
                    if not clipped and dice.random() < 0.18: continue
                    high = 0.75 if clipped else float(dice.choice([0.45, 0.6, 0.8, 1.1, 1.5], p=[0.25, 0.3, 0.25, 0.14, 0.06]))
                    wide = 1.0 if clipped else high * dice.uniform(1.0, 1.7)
                    p = a + (b - a) * s / long + n * (0.3 + wide / 2)
                    if away.contains(Point(p)) or solid.contains(Point(p)): continue
                    tone = np.array(own[0] if clipped else FLOWERS[dice.integers(4)] if dice.random() < 0.13 else own[dice.integers(3)]) * dice.uniform(0.9, 1.12)
                    r, g, b_ = np.clip(tone, 0, 255).astype(int)
                    out.append([p[0], p[1], high * dice.uniform(0.92, 1.08), wide, kind, r * 65536 + g * 256 + b_])
    # And the rest of a bed, as far as one sees into a garden from the street: low things under high ones, in drifts of one kind.
    dice = np.random.default_rng(23)
    way = shapely.unary_union(streets)
    shapely.prepare(way); shapely.prepare(away); shapely.prepare(solid)
    x0, z0 = yard.at
    h, w = yard.what.shape[:2]
    gx, gz = np.meshgrid(np.arange(x0, x0 + w * yard.cell, 1.05), np.arange(z0, z0 + h * yard.cell, 1.05))
    p = np.stack([gx.ravel(), gz.ravel()], -1) + dice.uniform(-0.42, 0.42, (gx.size, 2))
    p = p[(yard(*p.T)[:, 1] > 0.6)]
    p = p[shapely.dwithin(way, shapely.points(p), 24)]
    p = p[(kinds(*p.T) == "ground") & ~shapely.contains_xy(away, *p.T) & ~shapely.contains_xy(solid, *p.T)]
    # Not in a trunk, nor over the edge of a pavement.
    for dx, dz in ((0.45, 0), (-0.45, 0), (0, 0.45), (0, -0.45)): p = p[kinds(p[:, 0] + dx, p[:, 1] + dz) == "ground"]
    others = np.array([[*r[:2]] for r in out] + rows[:, :2].tolist())
    p = p[cKDTree(others).query(p)[0] > 0.85]
    drift = lambda q, s: np.sin(q[:, 0] / s + 3 * np.sin(q[:, 1] / s / 1.7)) + np.sin(q[:, 1] / s * 1.3 + 2 * np.sin(q[:, 0] / s / 2.1))
    tall, which = drift(p, 2.6), np.floor((drift(p + 91, 3.7) + 2) / 4 * 7.99).astype(int)
    kept = dice.random(len(p)) < 0.8
    for q, t_, k in zip(p[kept], tall[kept], which[kept]):
        high = float(np.clip(0.42 + 0.22 * max(t_, 0) + dice.normal(0, 0.07), 0.24, 0.95))
        tone = np.array(FLOWERS[k % 4] if k == 6 and dice.random() < 0.7 else GREENS[k % 7]) * dice.uniform(0.86, 1.14)
        r, g, b_ = np.clip(tone, 0, 255).astype(int)
        out.append([q[0], q[1], high, high * dice.uniform(1.3, 2.1), kind, r * 65536 + g * 256 + b_])
    rows = np.concatenate([rows, np.array(out, "<f4").reshape(-1, 6)]).astype("<f4")
    said.update(trees=len(rows), beds=len(out), bytes=rows.nbytes)
    (folder / "trees.bin").write_bytes(zlib.compress(rows.tobytes(), 9))
    (folder / "trees.json").write_text(json.dumps(said))
    return len(out)


def draw():
    _begin()
    _, streets, alleys = osm()
    yard, all_ = Yards(), json.loads((HERE / "homes.json").read_text())
    shapes = [shapely.unary_union([Polygon(r["shape"][0], r["shape"][1:]).buffer(0.01) for r in h["roofs"]]) for h in all_]
    for h, s in zip(all_, shapes): h["area"] = s.area
    squares = {}
    for h, s in zip(all_, shapes):
        x, z = h["at"]
        if SQUARE[0] < x < SQUARE[2] and SQUARE[1] < z < SQUARE[3]: continue
        squares.setdefault("%d_%d" % (x // 64, z // 64), []).append((h, looks(h, s, _ground, streets, alleys, yard, all_)))
    jobs = sorted(squares.items(), key=lambda s: -len(s[1]))
    with Pool(3, _begin) as pool: drawn = pool.map(_one, jobs, chunksize=1)
    kinds = gardens.Kinds(TOWN)
    garden = gardens.plan(kinds, [t for _, _, some in drawn for t in some], yard)
    by = {name: d for name, d, _ in drawn}
    kerb = kinds.plan["kerb"]
    for one in garden["aprons"]:
        d = by.get("%d_%d" % (one["at"][0] // 64, one["at"][1] // 64)) or drawn[0][1]
        gardens.apron(d.base, d.paint((0.33, 0.32, 0.29)), one, lambda x, z: _ground(np.array([x]), np.array([z]))[0], kerb)
    size = gardens.write(HERE / "../../../game/data/story/sm_streets", garden)
    print("gardens: %d drives, %d paths, %.2f MB" % (len(garden["drives"]), len(garden["paths"]), size / 1e6))
    palette, picture = homes.paints([d for _, d, _ in drawn])
    from tools.kerbside.mesh import write
    groups = {}
    for name, d, _ in drawn:
        for part, mesh in (("base", d.base), ("fine", d.fine)):
            if mesh.parts: groups[f"{name}/{part}"] = [(finish, *row, None) for finish, row in d.surfaces(mesh, palette, picture.shape[0]).items()]
    size = write(OUT / "homes.glb.bin", groups)
    told = [t for _, _, some in drawn for t in some]
    (OUT / "homes.json").write_text(json.dumps({"version": 1, "palette": picture.ravel().tolist(), "walls": [[round(float(v), 2) for v in w] for t in told for w in t["walls"]]}, separators=(",", ":")))
    print(len(told), "houses in", len(jobs), "squares,", sum(d.base.triangles() for _, d, _ in drawn), "+", sum(d.fine.triangles() for _, d, _ in drawn), "triangles, %.1f MB," % (size / 1e6), len(palette), "paints",
          sum(len(t["gates"]) for t in told), "gates", sum(len(t["doors"]) for t in told), "doors")
    print(planted(told, garden, kinds, yard, streets), "shrubs along the walls and in the beds")
    # The plain houses of the same places go: houses_left.json is what tools/houses/dress.py is told for sm_houses.
    old = json.loads((HERE / "houses_measured.json").read_text())
    drawn_ = shapely.unary_union([Polygon(r) for t in told for r in t["outline"]])
    shapely.prepare(drawn_)
    ids = {h["id"].split("/")[-1] for some in squares.values() for h, _ in some if h["id"]}
    old["houses"] = [h for h in old["houses"] if h["id"].split("/")[-1].split("-")[0].rstrip("abcdefghijklmnop") not in ids and not drawn_.contains(Point(h["home"]))]
    (WORK / "houses_left.json").write_text(json.dumps(old, separators=(",", ":")))
    print(len(old["houses"]), "plain houses are left")
    kinds = [s["kind"] for _, some in jobs for _, s in some]
    print({k: kinds.count(k) for k in sorted(set(kinds))})


if __name__ == "__main__": {"measure": measure, "draw": draw}[sys.argv[3]]()
