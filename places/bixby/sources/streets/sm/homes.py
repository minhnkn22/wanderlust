"""The houses and gardens along the first part of the way, whole: roofs out of the laser's points, their colours out of the photograph, what grows and what is paved between them out of its infrared.

    python3 homes.py ATUM WORK measure 1        # WORK/s1/homes_points.npz (USGS, Los Angeles 2023) and WORK/s1/homes_photo.npz (NAIP 2020, 2022, 2024) -> homes/1. 20 s
    python3 homes.py ATUM WORK draw 1 2         # -> game/data/story/sm_homes, sm_homes_2 ... and the gardens of all stretches that the town SHOWS. Half a minute each

The way is cut into stretches, STRETCHES. The first travels with the first download, each of the others as a parcel of its own. SHOWS says which of them stand in the town. The gardens and the ground are one for all of these, so a WORK that has never
drawn one of them says so, and nothing is written. For one more: into SHOWS with it, `draw` it, build the town (its ground takes homes/drawn.json), `draw` it again on that ground, and name its parcel in journey.json. tests/homes_once.py checks all that.

What is measured: every slope of a roof with its height and its edges, chimneys, the colour of roofs, lawns, beds, drives and paths where no tree hides them. What is inferred: which houses one builder put up at once and painted alike (tools/houses/planes.py, estates), which side looks at the street (the nearest street that is no alley), where a wall
stands below its eave, a garage where a drive ends at a wall, and the kind of house by its size, its height and its roof. What is invented: windows, doors, paint, sills, gutters, vents, meters. No house was looked at one by one, and there is no number, name or address.
"""
import hashlib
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
import solid as stands                                      # noqa: E402
from blocks import blocks                                   # noqa: E402
from kerb import Beside, garden_walls, outlines as parts_of  # noqa: E402

STORY = HERE / "../../../game/data/story"
TOWN = STORY / "sm"
# Metres of the way, from the guest room on.
STRETCHES = {"1": (0, 420), "2": (420, 850), "3": (850, 1280), "4": (1280, 1710), "5": (1710, 2140), "6": (2140, 2560), "7": (2560, 3420)}
SHOWS = ("1", "2", "3", "4", "5", "6", "7")
NAMES = sys.argv[4:]
if set(NAMES) - set(STRETCHES): raise SystemExit("There is no stretch " + ", ".join(sorted(set(NAMES) - set(STRETCHES))))
folder = lambda name: STORY / ("sm_homes" if name == "1" else "sm_homes_" + name)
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


def uses():
    """What the map says that a building is: "apartments", "retail" ... by the number of its outline."""
    root = ET.parse(HERE / "map.osm").getroot()
    return {e.get("id"): g.get("v") for what in ("way", "relation") for e in root.iter(what) for g in e.iter("tag") if g.get("k") == "building"}


def parks():
    """The grounds that the map calls a park of mobile homes."""
    pl, t = plane(), ET.parse(HERE / "map.osm").getroot()
    at = {e.get("id"): pl.metres(float(e.get("lon")), float(e.get("lat"))) for e in t.iter("node")}
    return shapely.unary_union([Polygon([at[r.get("ref")] for r in e.iter("nd") if r.get("ref") in at]).buffer(0) for e in t.iter("way") if any((g.get("k"), g.get("v")) == ("residential", "trailer_park") for g in e.iter("tag"))])


def fits(h):
    """Whether tools/houses/homes.py can draw it. A house of which the survey told less than half, because trees hide it or the survey ends there, it cannot, and slivers of roof beside a larger building are none. Shops, offices, halls and schools it cannot: they stay in sm_houses, with the fronts of styles.py, as the blocks of blocks.py."""
    return h["use"] not in ("commercial", "retail", "industrial", "office", "school", "college", "university", "church", "warehouse", "public", "hotel") and h["area"] < (620 if not h["use"] else 1500) \
        and h["seen"] > 0.45 and (h["area"] > 60 or h["firm"] > 0.12)


def along():
    """The way, a place every five metres."""
    return np.array(json.loads((HERE / "../../../tests/streets_route.json").read_text())["at"]).reshape(-1, 2)


def belongs(places):
    """Of which stretch each place is: that whose piece of the way is nearest. "" beyond the last."""
    way = along()
    nearest = cKDTree(way).query(np.asarray(places).reshape(-1, 2))[1] * 5
    out = np.full(len(nearest), "", "U2")
    for name, (a, b) in STRETCHES.items(): out[(nearest >= a) & (nearest < b)] = name
    return out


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


def points(name):
    d = np.load(WORK / ("s" + name) / "homes_points.npz")
    keep = d["kind"] != 7
    return {k: d[k][keep].astype(float) for k in d.files}


def linear(rgb):
    c = np.asarray(rgb, float) / 255
    return np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)


def measure(name):
    own = HERE / "homes" / name
    own.mkdir(parents=True, exist_ok=True)
    d, photo = points(name), Photo(WORK / ("s" + name) / "homes_photo.npz")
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
    # A house at the seam of two stretches is measured twice and kept once.
    mine = belongs([h["at"] for h in out]) == name
    found_, out = out, [h for h, m in zip(out, mine) if m]
    (own / "homes.json").write_text("[\n" + ",\n".join(json.dumps(h, separators=(",", ":")) for h in out) + "\n]\n")
    print(len(out), "houses,", sum(len(h["roofs"]) for h in out), "slopes, of the survey's cells on them within 15 cm:", np.median([h["true"] for h in out]))
    yards(own, d, over, photo, found_, (x0, z0, x1, z1))


def yards(own, d, over, photo, found, bounds):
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
    Image.fromarray(picture).save(own / "yards.webp", lossless=True, exact=True)
    (own / "yards.json").write_text(json.dumps({"at": [float(x0), float(z0)], "cell": CELL}) + "\n")
    # The strip between kerb and pavement: what most of it is within a few steps, where no crown hides it. Under crowns the next place that one can see counts.
    strip, _ = gardens.verges(gardens.Kinds(TOWN)(gx, gz), CELL)
    clear = strip & (high < 1.0) & (bright > 5)
    near = lambda v: ndimage.gaussian_filter(np.where(clear, v, 0).astype("f4"), 2.2 / CELL) / np.maximum(ndimage.gaussian_filter(clear.astype("f4"), 2.2 / CELL), 1e-4)
    g, b = near(green), near(bright)
    known = ndimage.gaussian_filter(clear.astype("f4"), 2.2 / CELL) > 0.004
    print("verges: %.0f square metres, green" % (strip.sum() * CELL * CELL), np.round(np.percentile(g[clear], [5, 25, 50, 75, 95]), 3), "bright", np.round(np.percentile(b[clear], [5, 25, 50, 75, 95])))
    lies = np.where(~known, 2, np.where(g > 0.02, 0, np.where(b > 125, 2, 1)))
    Image.fromarray(np.stack([(strip & (lies == k)) * 255 for k in range(3)], -1).astype("u1")).save(own / "verges.webp", lossless=True)
    print("yards", picture.shape, [round(float((kind == k).mean()), 3) for k in range(4)])


class Yards:
    """What the surveys of all stretches say of the ground."""

    def __init__(self, picture="yards.webp"):
        self.rows = []
        for name in STRETCHES:
            own = HERE / "homes" / name
            if not (own / picture).is_file(): continue
            said = json.loads((own / "yards.json").read_text())
            self.rows.append((said["at"], said["cell"], np.asarray(Image.open(own / picture).convert("RGBA"))))

    def __call__(self, x, z):
        """The share of lawn, bed and paving at places."""
        out = np.zeros((*np.shape(x), 3))
        for at, cell, what in self.rows:
            spots = [(np.asarray(z) - at[1]) / cell - 0.5, (np.asarray(x) - at[0]) / cell - 0.5]
            if np.max(spots[0]) < 0 or np.max(spots[1]) < 0 or np.min(spots[0]) > what.shape[0] or np.min(spots[1]) > what.shape[1]: continue
            for k in range(3): out[..., k] = np.maximum(out[..., k], ndimage.map_coordinates(what[..., k].astype("f4") / 255, spots, order=1, cval=0))
        return out

    def share(self, middle, way, wide, long, band):
        """How much of a rectangle that begins at `middle` and runs `long` metres along `way` is of one kind."""
        out = np.array([-way[1], way[0]])
        s, t = np.meshgrid(np.linspace(0.3, long, 9), np.linspace(-wide / 2, wide / 2, 9))
        p = np.asarray(middle) + s[..., None] * way + t[..., None] * out
        best = 0.0
        for at, cell, what in self.rows:
            i, j = ((p[..., 0] - at[0]) / cell).astype(int), ((p[..., 1] - at[1]) / cell).astype(int)
            m = (i >= 0) & (j >= 0) & (i < what.shape[1]) & (j < what.shape[0])
            if m.any(): best = max(best, float((what[j[m], i[m], band] > 127).mean()))
        return best


# Linear shares of the light that paint sends back: a wall called white has some 0.6, the greys and greens of these streets 0.1 to 0.4. The mixture is that of the freely licensed pictures of Santa Monica's houses that SOURCES names: cream and ochre lead,
# white is one in eight.
WALLS = {
    "bungalow": [(0.55, 0.47, 0.32), (0.47, 0.35, 0.17), (0.38, 0.31, 0.2), (0.23, 0.28, 0.19), (0.46, 0.32, 0.2), (0.2, 0.27, 0.32), (0.58, 0.57, 0.53), (0.32, 0.32, 0.29), (0.5, 0.42, 0.24), (0.16, 0.2, 0.14), (0.3, 0.16, 0.1)],
    "cottage": [(0.58, 0.57, 0.53), (0.17, 0.24, 0.29), (0.26, 0.33, 0.26), (0.48, 0.42, 0.28), (0.08, 0.11, 0.14), (0.52, 0.44, 0.23), (0.3, 0.32, 0.33), (0.2, 0.24, 0.16), (0.42, 0.33, 0.2)],
    "ranch": [(0.5, 0.44, 0.33), (0.33, 0.26, 0.17), (0.56, 0.53, 0.46), (0.23, 0.26, 0.2), (0.42, 0.31, 0.19), (0.27, 0.31, 0.33), (0.45, 0.36, 0.2)],
    "spanish": [(0.6, 0.53, 0.4), (0.54, 0.41, 0.22), (0.47, 0.31, 0.18), (0.6, 0.57, 0.5), (0.52, 0.36, 0.24), (0.42, 0.19, 0.11), (0.5, 0.34, 0.14)],
    "mobile": [(0.62, 0.61, 0.57), (0.55, 0.5, 0.4), (0.42, 0.5, 0.52), (0.5, 0.55, 0.45), (0.6, 0.54, 0.46), (0.45, 0.45, 0.44)],
    "modern": [(0.58, 0.57, 0.53), (0.31, 0.3, 0.27), (0.48, 0.44, 0.35), (0.09, 0.09, 0.092), (0.38, 0.35, 0.29), (0.21, 0.19, 0.16), (0.27, 0.29, 0.24)],
    "flats": [(0.54, 0.46, 0.32), (0.56, 0.52, 0.44), (0.42, 0.34, 0.21), (0.36, 0.39, 0.32), (0.46, 0.33, 0.2)],
}
DOORS = [(0.3, 0.05, 0.04), (0.05, 0.1, 0.16), (0.16, 0.08, 0.04), (0.04, 0.12, 0.09), (0.02, 0.02, 0.022), (0.55, 0.36, 0.08), (0.7, 0.7, 0.68)]
SHUTTERS = [(0.03, 0.07, 0.05), (0.03, 0.05, 0.09), (0.1, 0.04, 0.03), (0.025, 0.025, 0.027), (0.12, 0.17, 0.15)]
CLOTHS = [(0.05, 0.13, 0.08), (0.42, 0.13, 0.07), (0.5, 0.44, 0.33), (0.06, 0.08, 0.16), (0.3, 0.05, 0.04)]
WHITE, BRONZE, WOOD, CREAM = (0.66, 0.65, 0.6), (0.035, 0.03, 0.027), (0.17, 0.09, 0.05), (0.56, 0.51, 0.4)


def barriers():
    """The hedges and garden walls that the laser saw, as wide as they are."""
    out = []
    for one in json.loads((STORY / "sm_plants/hedges.json").read_text()):
        p, wide = one["line"], one["wide"]
        out += [LineString([a, b]).buffer(max(u, v) / 2) for a, b, u, v in zip(p, p[1:], wide, wide[1:])]
    for own in (HERE, HERE / "olympic", HERE / "shore"):
        out += [LineString([e["from"], e["to"]]).buffer(0.15) for e in garden_walls(json.loads((own / "edges.json").read_text())["edges"]) if e["high"] > 0.35 and e["from"] != e["to"]]
    return out


# What the houses of one estate have in common: they had one builder and one painter.
COMMON = ("kind", "wall", "trim", "door", "garage", "frame", "skin", "overhang", "porch", "bay", "shutters", "cloth", "base", "roof")


def looks(h, whole, ground, streets, alleys, yard, all_):
    """What is said of one house: see tools/houses/homes.py LOOK. `h["estate"]`: the houses that were built together with it, itself among them."""
    seed = zlib.crc32(("%.0f %.0f" % tuple(h["at"])).encode())
    dice = np.random.default_rng(seed)
    pick = lambda some: some[dice.integers(len(some))]
    at = np.asarray(h["at"])
    turn = np.array([[math.cos(h["yaw"]), -math.sin(h["yaw"])], [math.sin(h["yaw"]), math.cos(h["yaw"])]])
    # In a park of mobile homes the lanes between them are the streets.
    near = min([*streets, *alleys] if _parks.contains(Point(at)) else streets, key=lambda s: s.distance(Point(at)))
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
    small = area < 62 and not h.get("estate") and any(o is not h and o["area"] > area and np.hypot(*(np.asarray(o["at"]) - at)) < 32 for o in all_)
    steep = [r for r, p in own if math.hypot(*r["plane"][:2]) >= 0.07 and r["tone"] and p.area > 4]
    red = np.median([r["tone"][0] / max(r["tone"][2], 0.02) for r in steep]) if steep else 1
    mobile = area < 170 and high < 5 and _parks.contains(Point(at))
    if mobile: kind, small = "mobile", False
    elif small: kind = "shed"
    elif h["use"] == "apartments" and area > 150: kind = "flats"
    elif flat > 0.6: kind = "flats" if high > 5 and area > 330 else "modern" if high > 5 or dice.random() < 0.45 else "spanish"
    elif red > 1.75: kind = "spanish"
    elif h.get("estate") and high < 5: kind = "bungalow"    # a court of small houses under hipped roofs, as they were built round 1940
    elif area > 190 and high < 5: kind = "ranch"
    elif high > 5: kind = pick(["cottage", "modern", "bungalow"])
    else: kind = pick(["bungalow", "bungalow", "cottage", "ranch"])
    walls = WALLS.get(kind) or WALLS["bungalow"]
    # Fifty houses of one strong colour nobody painted: an estate has one of the paler ones.
    if h.get("estate"): walls = sorted(walls, key=sum)[-4:]
    wall = tuple(float(np.clip(c * dice.uniform(0.92, 1.05), 0, 0.66)) for c in pick(walls))
    trim = {"modern": wall, "spanish": pick([wall, CREAM, WOOD])}.get(kind, pick([WHITE, WHITE, CREAM, tuple(0.45 * c for c in wall)]))
    frame = {"modern": BRONZE, "spanish": pick([WOOD, BRONZE, WHITE])}.get(kind, pick([WHITE, WHITE, WHITE, BRONZE]))
    said = dict(kind=kind, seed=int(seed), front=front, wall=wall, trim=trim, frame=frame, door=pick(DOORS) if kind != "spanish" else WOOD, garage=pick([WHITE, WHITE, wall, WOOD if kind in ("modern", "spanish") else wall]),
                skin={"cottage": "boards", "mobile": "boards", "modern": pick(["smooth", "stucco"]), "shed": pick(["stucco", "boards"])}.get(kind, "stucco"), overhang={"modern": 0.4, "spanish": 0.42, "shed": 0.25, "cottage": 0.45, "mobile": 0.15}.get(kind, 0.6))
    # Which other sides a street runs by, and how far it is from the front to the pavement.
    edge_ = np.asarray(place.exterior.coords if isinstance(place, Polygon) else place.convex_hull.exterior.coords)
    reach = lambda o, p=None: min((v for v in gardens.ray(_kinds, at + o * ((edge_ - at) @ o).max() if p is None else p, o, 17.0) if v is not None), default=None)
    barred = lambda p, o, long, wide: len(_barriers.query(Polygon(gardens.strip(p + o * 0.5, o, long, wide, back=0)), predicate="intersects")) > 0
    said["seen"] = tuple(k for k, o in enumerate(outs) if k != front and kind != "shed" and reach(o) is not None)
    room = reach(outs[front])
    said["room"] = 8.0 if room is None else room            # 0 where the house stands at the pavement: no bay, no porch
    if kind != "shed":
        said["porch"] = {"modern": "slab", "flats": "slab", "spanish": "shed"}.get(kind) or pick(["shed", "shed", "gable"])
        said["bay"] = kind in ("bungalow", "cottage", "ranch") and dice.random() < 0.4
        if kind in ("bungalow", "cottage", "ranch") and dice.random() < 0.4: said["shutters"] = pick(SHUTTERS)
        elif kind != "modern" and dice.random() < 0.4: said["cloth"] = pick(CLOTHS)
        if kind in ("bungalow", "ranch", "cottage") and dice.random() < 0.42: said["base"] = pick([("brick", (0.26, 0.11, 0.07), 0.62), ("brick", (0.33, 0.25, 0.17), 0.7), ("boards", tuple(0.6 * c for c in wall), 0.75), ("brick", (0.3, 0.29, 0.26), 0.62)])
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
        # No gate where a hedge or a wall stands across the drive.
        if len(ring): free &= np.array([not f or not barred(p, o, reach(o, p) or 5.0, 2.6) for f, p in zip(free, ring)])
        for p in ring[free]:
            open_ = yard.share(p, o, 3.4, 5.0, 2)
            if open_ > best[0]: best = (open_, p.tolist())
    if mobile:
        # They came on wheels and stand on piers: boards or sheet down to the ground, a flat roof that ends in a thin edge, a cloth or a sheet over some windows. No gate: cars stand beside them.
        said.update(eaves=True, skirt=("boards", pick([tuple(0.72 * c for c in wall), (0.4, 0.39, 0.36), (0.2, 0.17, 0.14)])), porch=pick([None, "slab"]), cloth=said.get("cloth"))
    elif best[0] > 0.72 and (small or area < 330): said["garage_at"] = best[1]
    elif small and alley is not None and alley.distance(place) < 9: said["garage_at"] = (at + toward(alley) * 0.9).tolist()
    if kind != "shed":
        # The door where one gets to it from the pavement: as near to the middle of the front as hedges allow.
        o, side = outs[front], np.array([-outs[front][1], outs[front][0]])
        ring = np.asarray(place.exterior.segmentize(0.8).coords) if isinstance(place, Polygon) else np.zeros((0, 2))
        ring = ring[(ring - at) @ o > ((ring - at) @ o).max() - 2.5] if len(ring) else ring
        clear = [p for p in ring if not shapely.intersects(inner, LineString([p + o * 0.4, p + o * 5])) and not barred(p, o, reach(o, p) or 5.0, 1.3)]
        if clear: said["walk_at"] = min(clear, key=lambda p: abs((p - at) @ side - 1.5 * (seed % 3 - 1))).tolist()
    return said


_ground = _kinds = _barriers = _parks = None


def _begin():
    global _ground, _kinds, _barriers, _parks
    _ground, _kinds, _barriers, _parks = Ground(TOWN), gardens.Kinds(TOWN), shapely.STRtree(barriers()), parks()
    shapely.prepare(_parks)


def joined(squares, few=3):
    """Each square is drawn by itself, and so is its shadow. One with fewer than `few` houses goes with the next square of its stretch, if that is a neighbour."""
    out = dict(squares)
    spot = lambda title: np.mean([h["at"][:2] for h, _ in squares[title]], 0)
    for title in sorted(squares, key=lambda t: (len(squares[t]), t)):
        if title not in out or len(out[title]) >= few: continue
        name, cell = title.split("/")
        i, k = map(int, cell.split("_"))
        by = [t for t in (name + "/%d_%d" % (i + a, k + b) for a in (-1, 0, 1) for b in (-1, 0, 1) if a or b) if t in out]
        if not by: continue
        to = min(by, key=lambda t: float(np.hypot(*(spot(t) - spot(title)))))
        out[to] = out[to] + out.pop(title)
    return out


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


GREENS = [(58, 78, 38), (98, 108, 74), (40, 56, 32), (128, 134, 108), (92, 102, 44), (66, 74, 46), (112, 112, 60)]
FLOWERS = [(158, 66, 108), (128, 112, 152), (172, 170, 146), (160, 88, 56)]


def planted(told, garden, kinds, yard, streets):
    """Shrubs in the beds along the fronts, behind the trees of plants.py in sm_plants. Each front has a hand of its own: clipped and even, or this and that. All of it is invented but for where a bed can be."""
    folder = STORY / "sm_plants"
    said = json.loads((folder / "trees.json").read_text())
    rows = np.frombuffer(zlib.decompress((folder / "trees.bin").read_bytes(), 15), "<f4").reshape(-1, 6)
    rows = rows[:said["trees"] - said.get("beds", 0)]
    kind = said["kinds"].index("garden")
    away = shapely.unary_union([Polygon(r).buffer(0.55) for r in (*garden["drives"], *garden["paths"])])
    cars = Beside().way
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
    x0, z0 = np.min([at for at, _, _ in yard.rows], 0)
    x1, z1 = np.max([(at[0] + what.shape[1] * cell, at[1] + what.shape[0] * cell) for at, cell, what in yard.rows], 0)
    gx, gz = np.meshgrid(np.arange(x0, x1, 1.05), np.arange(z0, z1, 1.05))
    p = np.stack([gx.ravel(), gz.ravel()], -1) + dice.uniform(-0.42, 0.42, (gx.size, 2))
    p = p[(yard(*p.T)[:, 1] > 0.6)]
    p = p[shapely.dwithin(way, shapely.points(p), 24)]
    p = p[(kinds(*p.T) == "ground") & ~shapely.contains_xy(away, *p.T) & ~shapely.contains_xy(solid, *p.T)]
    # Not in a trunk, nor over the edge of a pavement.
    for dx, dz in ((0.45, 0), (-0.45, 0), (0, 0.45), (0, -0.45)): p = p[kinds(p[:, 0] + dx, p[:, 1] + dz) == "ground"]
    # In the beds of the strip at the kerb, low enough that a car door opens over it.
    strips = garden["strips"]
    q = strips[dice.permutation(len(strips))]
    q = q[~shapely.contains_xy(away, *q.T)]
    kept = []
    for one in q:
        if all(np.hypot(*(one - o)) > 0.62 for o in kept[-400:]) and (not kept or np.min(np.hypot(*(np.array(kept) - one).T)) > 0.62): kept.append(one)
    for q in kept:
        high = float(dice.uniform(0.18, 0.42))
        r, g, b_ = np.clip(np.array(GREENS[dice.integers(7)]) * dice.uniform(0.86, 1.14), 0, 255).astype(int)
        out.append([q[0], q[1], high, high * dice.uniform(1.4, 2.0), kind, r * 65536 + g * 256 + b_])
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
    # None where a car cuts the corner of a bed: its stem would stop it.
    out = np.array(out, "<f4").reshape(-1, 6)
    out = out[cars.far(out[:, :2]) >= .975 + stands.thick(out)[:, 2] / 2 + .1]
    rows = np.concatenate([rows, out]).astype("<f4")
    said.update(trees=len(rows), beds=len(out), bytes=rows.nbytes)
    (folder / "trees.bin").write_bytes(zlib.compress(rows.tobytes(), 9))
    (folder / "trees.json").write_text(json.dumps(said))
    return len(out)


def version(name):
    """What a stretch was drawn with: these lines, the engine's for houses, and what was measured there. What an older one told no longer goes with the rest."""
    files = [Path(__file__), *sorted((ATUM / "tools/houses").glob("*.py")), HERE / "homes" / name / "homes.json"]
    return hashlib.sha256(b"".join(f.read_bytes() for f in files)).hexdigest()[:16]


def told_before(name):
    file = WORK / f"told_{name}.json"
    if not file.is_file(): return None
    one = json.loads(file.read_text())
    return one if one.get("version") == version(name) else None


def fellows(all_, shapes, ring):
    """The houses, their shapes and the estate that each belongs to, or -1. Where crowns hid one of an estate from the laser, tore it or made one of two, it stands on its outline of the map, under the roof that its fellows have."""
    steep = [[r for r in h["roofs"] if math.hypot(*r["plane"][:2]) >= 0.07 and r["tone"] and Polygon(r["shape"][0]).area > 4] for h in all_]
    placed = [shapely.affinity.affine_transform(s, [math.cos(h["yaw"]), -math.sin(h["yaw"]), math.sin(h["yaw"]), math.cos(h["yaw"]), *h["at"]]) for h, s in zip(all_, shapes)]
    pitch = np.array([np.median([math.hypot(*r["plane"][:2]) for r in some]) if some else 0 for some in steep])
    group = planes.estates(placed, [np.median([r["tone"] for r in some], 0) if some else None for some in steep], pitch)
    # The outlines of the map lie this far beside the houses: changes.json.
    aside = json.loads((HERE / "changes.json").read_text())["frame"][0]["by"]
    lots = {i: shapely.affinity.translate(r, *aside) for i, r in ring.items() if 45 < r.area < 140 and r.area > 0.9 * r.minimum_rotated_rectangle.area}
    name = [(h["id"] or "").split("/")[-1].split("-")[0].rstrip("abcdefghijklmnop") for h in all_]
    gone, more = set(), []
    for g in sorted(set(group.tolist()) - {-1}):
        own = [i for i in range(len(all_)) if group[i] == g]
        seen = [i for i in own if name[i] not in lots or placed[i].intersection(lots[name[i]]).area > 0.9 * placed[i].union(lots[name[i]]).area]
        floor = lambda at: float(_ground(np.array([at[0]]), np.array([at[1]]))[0])
        eave = np.median([min((np.asarray(r["shape"][0]) @ np.asarray(r["plane"][:2])).min() + r["plane"][2] for r in steep[i]) - floor(all_[i]["at"]) for i in seen if steep[i]])
        tone = np.median([r["tone"] for i in seen for r in steep[i]], 0).round(3).tolist()
        stands = shapely.unary_union([placed[i] for i in range(len(all_)) if i in seen or group[i] != g])
        court = shapely.unary_union([placed[i] for i in own]).buffer(16).buffer(-9)
        torn = set(own) - set(seen)
        for i, r in lots.items():
            if i not in {name[k] for k in torn} and (not court.contains(r.centroid) or r.intersection(stands).area > 0.1 * r.area): continue
            one = planes.hipped(list(r.exterior.coords), eave, float(np.median(pitch[seen])), floor(r.centroid.coords[0]), tone)
            of = next((all_[k]["of"] for k in torn if name[k] == i), None) or str(belongs([one["at"]])[0])
            more.append(({**one, "id": i, "of": of, "stacks": [], "roofs": [{**q, "shape": [list(q["shape"].exterior.coords)]} for q in one["roofs"]]}, g))
        gone |= torn
        print("an estate of", len(own), "houses;", len(torn), "that trees had torn or joined stand on", len([1 for _, of in more if of == g]), "outlines of the map")
    keep = [i for i in range(len(all_)) if i not in gone]
    all_ = [all_[i] for i in keep] + [h for h, _ in more]
    shapes = [shapes[i] for i in keep] + [shapely.unary_union([Polygon(r["shape"][0]).buffer(0.01) for r in h["roofs"]]) for h, _ in more]
    return all_, shapes, np.array([group[i] for i in keep] + [g for _, g in more])


def measured():
    """The town of the map, and its plain houses as they were measured. Where changes.json says that the outlines lie aside (`frame`), the houses go along."""
    from tools.streets.town import Map
    old = json.loads((HERE / "houses_measured.json").read_text())
    town = Map(HERE / "map.osm", json.loads((HERE / "changes.json").read_text()))
    aside = {name: town.by[nodes[0]] for name, nodes in town.ways.items() if nodes[0] in town.by} | {name: town.by[town.ways[w][0]] for name, some in town.relations.items() for w, role in some if role == "outer" and w in town.ways and town.ways[w][0] in town.by}
    for h in old["houses"]:
        by = aside.get("/".join((h["id"].split("/")[0], h["id"].split("/")[1].split("-")[0].rstrip("abcdefghijklmnop"))), (0, 0))
        for key in ("at", "home"): h[key] = [round(h[key][0] + by[0], 2), round(h[key][1] + by[1], 2)]
    return town, old


def corners(plain):
    """Tells whether a house is only a corner of a plain one, seen through a tree: the map does not know it, most of it lies in a house of the map, and it covers less than half of that."""
    whole = [shapely.unary_union([Polygon(r).buffer(0) for _, r in parts_of(h)]) for h in plain]
    tree = shapely.STRtree(whole)

    def corner(h, s):
        if h["id"]: return False
        s = shapely.affinity.affine_transform(s, [math.cos(h["yaw"]), -math.sin(h["yaw"]), math.sin(h["yaw"]), math.cos(h["yaw"]), *h["at"]])
        return any(2 * o > s.area and 2 * o < whole[k].area for k in tree.query(s, predicate="intersects") for o in [s.intersection(whole[k]).area])
    return corner


def draw(names):
    hidden, never = [n for n in names if n not in SHOWS], [n for n in SHOWS if n not in names and told_before(n) is None]
    if hidden: raise SystemExit("SHOWS does not name stretch " + ", ".join(hidden))
    if never: raise SystemExit(f"{WORK} does not know what stands along stretch {', '.join(never)}, or an earlier homes.py drew it: draw that as well")
    _begin()
    _, streets, alleys = osm()
    yard = Yards()
    all_ = [{**h, "of": name} for name in STRETCHES if (HERE / "homes" / name / "homes.json").is_file() for h in json.loads((HERE / "homes" / name / "homes.json").read_text())]
    for h in all_: h["roofs"] = [r for r, stands in zip(h["roofs"], planes.standing([Polygon(r["shape"][0], r["shape"][1:]) for r in h["roofs"]])) if stands]
    shapes = [shapely.unary_union([Polygon(r["shape"][0], r["shape"][1:]).buffer(0.01) for r in h["roofs"]]) for h in all_]
    use = uses()
    ring = {i: Polygon(line).buffer(0) for i, line, _ in osm()[0]}
    all_, shapes, group = fellows(all_, shapes, ring)
    of = [(h["id"] or "").split("/")[-1].split("-")[0].rstrip("abcdefghijklmnop") for h in all_]
    parts = {}
    for i, h, s in zip(of, all_, shapes): parts.setdefault(i, []).append(shapely.affinity.affine_transform(s, [math.cos(h["yaw"]), -math.sin(h["yaw"]), math.sin(h["yaw"]), math.cos(h["yaw"]), *h["at"]]))
    told_ = {i: shapely.unary_union(some).intersection(ring[i]).area / ring[i].area if i in ring else 1.0 for i, some in parts.items()}
    for i, h, s in zip(of, all_, shapes): h.update(area=s.area, use=use.get(i), seen=told_[i], firm=s.buffer(-1.2).area / s.area)
    leads = {}
    # Homes in a park came one by one, whatever they have in common.
    group = np.where([_parks.contains(Point(h["at"])) for h in all_], -1, group)
    for g in sorted(set(group.tolist()) - {-1}):
        own = [i for i in range(len(all_)) if group[i] == g]
        for i in own: all_[i]["estate"] = len(own)
        # The most ordinary of them speaks for all.
        i = min(own, key=lambda i: abs(shapes[i].area - np.median([shapes[k].area for k in own])))
        said = looks(all_[i], shapes[i], _ground, streets, alleys, yard, all_)
        leads[g] = {k: said[k] for k in COMMON if k in said} | {"bay": False}
        print("all of one estate as a", said["kind"])
    town, old = measured()
    ours = {i for i, h in zip(of, all_) if i and h["of"] in SHOWS and fits(h)}
    corner = corners([h for h in old["houses"] if h["id"].split("/")[-1].split("-")[0].rstrip("abcdefghijklmnop") not in ours])
    squares, ids = {}, {}
    for h, s, g in zip(all_, shapes, group):
        x, z = h["at"]
        if h["of"] in names and fits(h) and corner(h, s):
            print("a corner of a plain house, and none of its own:", np.round(h["at"], 0).tolist())
            continue
        if h["of"] not in names or not fits(h) or SQUARE[0] < x < SQUARE[2] and SQUARE[1] < z < SQUARE[3]: continue
        squares.setdefault(h["of"] + "/%d_%d" % (x // 64, z // 64), []).append((h, {k: v for k, v in looks(h, s, _ground, streets, alleys, yard, all_).items() if g not in leads or k not in COMMON} | leads.get(g, {})))
        if h["id"]: ids.setdefault(h["of"], []).append(h["id"].split("/")[-1])
    squares = joined(squares)
    jobs = sorted(squares.items(), key=lambda s: -len(s[1]))
    with Pool(3, _begin) as pool: drawn = pool.map(_one, jobs, chunksize=1)
    # The gardens and the plain houses that go are those of every stretch: what the others told when they were drawn lies in WORK.
    # By place and not by square, for the town calls them by their number.
    told = {}
    for name in SHOWS:
        kept = WORK / ("told_%s.json" % name)
        if name in names: kept.write_text(json.dumps({"version": version(name), "ids": ids.get(name, []), "houses": sorted((one for title, _, some in drawn if title.split("/")[0] == name for one in some), key=lambda t: min(map(tuple, t["outline"][0])))}, default=float))
        told[name] = json.loads(kept.read_text())
    every = [t for one in told.values() for t in one["houses"]]
    kinds = _kinds
    said = json.loads((STORY / "sm_plants/trees.json").read_text())
    trees = np.frombuffer(zlib.decompress((STORY / "sm_plants/trees.bin").read_bytes(), 15), "<f4").reshape(-1, 6)[:said["trees"] - said.get("beds", 0)]
    trees = trees[trees[:, 4] != said["kinds"].index("garden")][:, :2]
    # What the survey took for a wall may be the edge of the house itself.
    solid = shapely.unary_union([Polygon(r).buffer(0.6) for t in every for r in t["outline"]])
    across = [s for s in (b.difference(solid) for b in barriers()) if s.area > 0.05]
    garden = gardens.plan(kinds, every, yard, verge=Yards("verges.webp"), trees=trees.tolist(), barriers=across)
    kerb = kinds.plan["kerb"]
    where = belongs([a["at"] for a in garden["aprons"]]) if garden["aprons"] else []
    outlines = [r for t in every for r in t["outline"]]
    size = gardens.write(STORY / "sm_streets", garden)
    print("gardens: %d drives, %d paths, %.2f MB" % (len(garden["drives"]), len(garden["paths"]), size / 1e6))
    from tools.kerbside.mesh import write
    for name in names:
        mine = [(title.split("/")[1], d, some) for title, d, some in drawn if title.split("/")[0] == name]
        near = cKDTree([np.mean([p for t in some for r in t["outline"] for p in r], 0) for _, _, some in mine])
        for one, of in zip(garden["aprons"], where):
            if of != name: continue
            d = mine[near.query(one["at"][:2])[1]][1]
            gardens.apron(d.base, d.paint((0.33, 0.31, 0.27)), one, lambda x, z: _ground(np.array([x]), np.array([z]))[0], kerb)
        palette, picture = homes.paints([d for _, d, _ in mine])
        groups = {}
        for title, d, _ in mine:
            for part, mesh in (("base", d.base), ("fine", d.fine)):
                if mesh.parts: groups[f"{title}/{part}"] = [(finish, *row, None) for finish, row in d.surfaces(mesh, palette, picture.shape[0]).items()]
        folder(name).mkdir(exist_ok=True)
        size = write(folder(name) / "homes.glb.bin", groups)
        some = [t for _, _, s in mine for t in s]
        (folder(name) / "homes.json").write_text(json.dumps({"version": 1, "palette": picture.ravel().tolist(), "walls": [[round(float(v), 2) for v in w] for w in homes.lacking([w for t in some for w in t["walls"]], outlines)]}, separators=(",", ":")))
        print(name, len(some), "houses in", len(mine), "squares,", sum(d.base.triangles() for _, d, _ in mine), "+", sum(d.fine.triangles() for _, d, _ in mine), "triangles, %.1f MB," % (size / 1e6), len(palette), "paints",
              sum(len(t["gates"]) for t in some), "gates", sum(len(t["doors"]) for t in some), "doors")
    # Where each stretch runs: sm_streets.gd brings its houses when somebody comes near.
    way = along()
    (STORY / "sm_streets/homes.json").write_text(json.dumps({"" if name == "1" else "_" + name: way[STRETCHES[name][0] // 5:STRETCHES[name][1] // 5 + 1:4].round(1).tolist() for name in told}, separators=(",", ":")) + "\n")
    print(planted(every, garden, kinds, yard, streets), "shrubs along the walls and in the beds")
    # The plain houses of the same places go: houses_left.json is what tools/houses/dress.py is told for sm_houses.
    drawn_ = shapely.unary_union([Polygon(r) for t in every for r in t["outline"]])
    shapely.prepare(drawn_)
    gone = {i for one in told.values() for i in one["ids"]}
    from tools.streets.build import merged
    from tools.streets.town import buildings
    old["houses"] = [h for h in old["houses"] if h["id"].split("/")[-1].split("-")[0].rstrip("abcdefghijklmnop") not in gone]
    # A house of several parts may have its middle beside a drawn one and a wing in it: each part that would be drawn is asked, and goes if more than a wall's breadth of it stands there already.
    whole = [len(h["parts"]) for h in old["houses"]]
    for h in old["houses"]:
        ground_ = [Polygon(ring) for _, ring in parts_of(h)]
        h["parts"] = [p for p, g in zip(h["parts"], ground_) if g.intersection(drawn_).area <= max(1.0, 0.05 * g.area)]
    print(sum(n > len(h["parts"]) > 0 for n, h in zip(whole, old["houses"])), "plain houses lose a wing to a drawn one,", sum(not h["parts"] for h in old["houses"]), "go whole")
    old["houses"] = [h for h in old["houses"] if h["parts"]]
    # And the ground of the town knows these instead: rules.json names the file. An outline of the map that nobody draws any more goes too, as far as these stretches reach.
    source = json.loads((HERE / "map.json").read_text())
    town.place(source["box"], source.get("strip"))
    bare_ = lambda i: i.split("/")[-1].split("-")[0].rstrip("abcdefghijklmnop")
    plain = {bare_(h["id"]) for h in old["houses"]} | {bare_(h["id"]) for leg in ("olympic", "shore") for h in json.loads((HERE / leg / "houses_measured.json").read_text())["houses"]}
    mapped = buildings(town, merged(json.loads((ATUM / "tools/streets/rules.json").read_text()), json.loads((HERE / "rules.json").read_text())))
    # Shops, offices and halls stand as blocks on their outlines.
    old["houses"] = blocks(old["houses"], {b["id"]: b["shape"] for b in mapped}, streets, _ground)
    print(sum("ring" in h for h in old["houses"]), "shops, offices and halls stand as blocks")
    old["edges"] = garden_walls(old["edges"])
    (WORK / "houses_left.json").write_text(json.dumps(old, separators=(",", ":")))
    where = belongs([b["shape"].centroid.coords[0] for b in mapped])
    line = LineString(along())
    nobody = [b["id"] for b, of in zip(mapped, where) if b["id"].split("/")[-1] in gone or of in told and bare_(b["id"]) not in plain and line.distance(b["shape"]) < 70
              and not (SQUARE[0] < b["shape"].centroid.x < SQUARE[2] and SQUARE[1] < b["shape"].centroid.y < SQUARE[3])]
    pl = plane()
    degrees = lambda p: [round(pl.lon + p[0] / pl.east, 7), round(pl.lat - p[1] / pl.north, 7)]
    (HERE / "homes/drawn.json").write_text(json.dumps({"gone": sorted(nobody), "houses": [{"id": "home/%d" % k, "rings": [[degrees(p) for p in r[:-1]] for r in t["outline"]], "height": round(max((w[4] for w in t["walls"]), default=t["floor"] + 3) - t["floor"], 1)}
                                                                                          for k, t in enumerate(every)]}, separators=(",", ":")) + "\n")
    print(len(nobody), "outlines of the map go,", len(every), "come")
    print(len(old["houses"]), "plain houses are left")
    kinds_ = [s["kind"] for _, some in jobs for _, s in some]
    print({k: kinds_.count(k) for k in sorted(set(kinds_))})
    stands.check()


if __name__ == "__main__":
    if sys.argv[3] == "measure":
        for one in NAMES: measure(one)
    elif sys.argv[3] == "draw": draw(NAMES)
