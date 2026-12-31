"""Bake the existing California survey into Atum's streaming road packets.

Run with Python, Node 24 and the pinned Atum tools. No network calls. See README.
"""

import argparse
import json
import math
from pathlib import Path
import subprocess
import sys
import tempfile
import zlib

import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter1d
from scipy.spatial import cKDTree

HERE = Path(__file__).resolve().parent
PLACE = HERE.parents[1]
REPO = PLACE.parents[1]
SRC = REPO / "src"
sys.path.insert(0, str(PLACE / "atum"))
from tools.landscape import profile, profile_land, profile_links  # noqa: E402

# Legacy horizontal stations. Keep a short overlap with the full city / lidar maps.
LEGS = {"south": (1664, 423744), "central": (423600, 492240), "north": (505984, 721792)}
SAMPLES = [
    8,
    13,
    19,
    27,
    40,
    56,
    78,
    104,
    144,
    192,
    250,
    330,
    440,
    570,
    740,
    960,
    1240,
    1560,
    1940,
    2400,
    3000,
    3700,
    4500,
    5400,
]
OFFSETS = [-d for d in reversed(SAMPLES)] + [0] + SAMPLES
# geodata/edges.py's land cover codes. X is reserved by the terrain maker.


def read(path):
    return json.loads(path.read_text())


def write(path, data):
    path.write_text(json.dumps(data, separators=(",", ":"), allow_nan=False) + "\n")


def raw(name):
    return zlib.decompress((SRC / "assets" / (name + ".bin")).read_bytes())


class TileGrid:
    """Look up the sparse California atlas with negative east/south tile keys."""

    def __init__(self, tiles, side, step):
        self.n, self.step = side, step
        a = np.asarray(tiles)
        self.x, self.z = a.min(0)
        self.k = np.full(np.ptp(a, axis=0) + 1, -1, dtype="i4")
        self.k[a[:, 0] - self.x, a[:, 1] - self.z] = np.arange(len(a))

    def lookup(self, x, z):
        i, j = x // self.n - self.x, z // self.n - self.z
        k = self.k[i.clip(0, self.k.shape[0] - 1), j.clip(0, self.k.shape[1] - 1)]
        ok = (i >= 0) & (j >= 0) & (i < self.k.shape[0]) & (j < self.k.shape[1])
        return np.where(ok, k, -1)

    def sample(self, x, z):
        a, b = x / self.step, z / self.step
        u, v = np.floor(a).astype(int), np.floor(b).astype(int)
        height = np.zeros_like(a)
        valid = np.ones_like(a, dtype=bool)
        for i, j in ((0, 0), (1, 0), (0, 1), (1, 1)):
            k = self.lookup(u + i, v + j)
            valid &= k >= 0
            height += (
                (1 - abs(a - u - i)) * (1 - abs(b - v - j)) * self.h[k, (v + j) % self.n, (u + i) % self.n]
            )
        return valid, height


class Land:
    def __init__(self):
        m = read(SRC / "data/coastal.json")
        n = m["n"]
        self.local = TileGrid(m["cells"], n, m["size"] / n)
        self.labels = np.frombuffer(raw("cover"), "u1").reshape(-1, n, n)
        local = np.frombuffer(raw("coastal"), "<i2").reshape(-1, n, n).cumsum(2)
        self.local.h = np.where(self.labels == 8, -4, np.maximum(-4, local))
        self.columns = m["columns"]
        self.samples = m["colourSamples"]
        self.picture = np.array(Image.open(SRC / "assets/coastal.webp").convert("RGB"))
        m = read(SRC / "data/ranges.json")
        self.far = TileGrid(m["tiles"], m["side"], m["spacing"])
        b = np.frombuffer(raw("ranges"), "u1").reshape(2, -1).T.copy().view("<i2")
        h = b.reshape(-1, m["side"], m["side"]).cumsum(2) * m["vertical"]
        self.far.h = np.where(h > 0, h, -8)

    def at(self, x, z):
        grid = self.local
        valid, y = grid.sample(x, z)
        seen, hills = self.far.sample(x, z)
        if not seen.all():
            raise ValueError(f"{np.sum(~seen)} samples outside the hills survey")
        y = np.where(valid, y, hills)
        i, j = np.rint(x / grid.step).astype(int), np.rint(z / grid.step).astype(int)
        k = grid.lookup(i, j)
        labels = np.where(k >= 0, self.labels[k, j % grid.n, i % grid.n], 0)
        side = self.samples + 1
        tx, tz = x / (grid.n * grid.step), z / (grid.n * grid.step)
        tile = grid.lookup(np.floor(tx).astype(int) * grid.n, np.floor(tz).astype(int) * grid.n)
        px = (tile % self.columns) * side + np.rint(tx % 1 * self.samples).astype(int)
        pz = (tile // self.columns) * side + np.rint(tz % 1 * self.samples).astype(int)
        rgb = self.picture[pz, px].astype(int)
        # The colour atlas is narrower than the elevation grid. Carry each side's
        # own hill colour outwards beyond its edge, with separate water and land.
        mid = x.shape[1] // 2
        for indices in (slice(mid, None), slice(mid, None, -1)):
            part = rgb[:, indices]
            for j in range(1, part.shape[1]):
                missing = tile[:, indices][:, j] < 0
                part[missing, j] = part[missing, j - 1]
        sea = (labels == 8) | ((y < 0.0) & (labels == 0))
        y = np.where(sea, np.minimum(y, -0.65), np.maximum(1.0, y))
        r, g, b = rgb.transpose(2, 0, 1)
        green = (g > r * 0.94) & (g > b * 1.07)
        codes = np.frombuffer(b"BWCGGUUSOBGG", "u1")[labels].copy()
        codes[(labels == 0) & green] = ord("C")
        codes[(labels == 0) & green & (g < 90)] = ord("T")
        codes[sea] = ord("O")
        rgb[sea] = [59, 86, 90]
        # Keep the road-coloured centre out of scrub and forest samples.
        codes[:, mid] = ord("B")
        return np.round(y * 8) / 8, (r << 16) + (g << 8) + b, codes


class Frame:
    def __init__(self):
        pts = np.asarray(read(SRC / "data/road.json")["points"])[:, :2]
        base = read(SRC / "builder/bigSur.json")["tie"]
        self.lat0 = base[1]
        lat = self.lat0 - pts[:, 1] / 110980
        self.lon = base[0] + np.cumsum(np.diff(pts[:, 0], prepend=0) / (111320 * np.cos(np.radians(lat))))
        self.x = pts[:, 0]
        self.dist = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]

    def gps(self, x, z, original):
        lat = self.lat0 - z / 110980
        a = np.interp(original, self.dist, self.x)
        lon = np.interp(original, self.dist, self.lon) + (x - a) / (111320 * np.cos(np.radians(lat)))
        return lon, lat


def points(leg, line, frame, limit):
    lo, hi = LEGS[leg]
    if limit:
        hi = min(lo + limit, hi)
    rows = line[(line[:, 0] >= lo) & (line[:, 0] <= hi)][::2]
    old, x, z, deck = rows.T.copy()
    if leg == "north" and not limit:
        # The older route turns east to the Wharf. Lead the player instead to
        # the Long Avenue lane at the edge of the Fort Point laser survey.
        lon, lat = frame.gps(x[-1], z[-1], old[-1])
        goal = np.array([(-122.47010 - lon) * 88055, (lat - 37.80586) * 110980])
        steps = int(np.linalg.norm(goal) / 8)
        u = np.linspace(0, 1, steps + 1)[1:, None]
        curve = 3 * (1 - u) ** 2 * u * [6, -95] + 3 * (1 - u) * u**2 * (goal + [48, 65]) + u**3 * goal
        x, z = np.r_[x, x[-1] + curve[:, 0]], np.r_[z, z[-1] + curve[:, 1]]
        old = np.r_[old, old[-1] + np.arange(1, steps + 1) * 8]
        deck = np.r_[deck, deck[-1] + (27.2 - deck[-1]) * u[:, 0]]
    # The source's urban intersections have right-angle vertices and the
    # occasional divided-highway crossover. Round them at car scale.
    x, z = [gaussian_filter1d(a, 1.65, mode="nearest") for a in (x, z)]
    lon, lat = frame.gps(x, z, old)
    xy, lengths = profile._trace(lon, lat, np.zeros(2))
    station = np.r_[0, np.cumsum(lengths)]
    tangent = np.gradient(xy, axis=0)
    angle = np.arctan2(tangent[:, 0], -tangent[:, 1])
    heading = np.degrees(angle) % 360
    grade = station * 0.076
    deck = np.maximum(3.0, deck)
    if leg == "south":
        deck[:20] = np.linspace(5.6, deck[19], 20)
    elif leg == "north":
        deck[:20] = np.linspace(71.5, deck[19], 20)
    deck = np.minimum.accumulate(deck - grade) + grade
    deck = np.minimum.accumulate((deck + grade)[::-1])[::-1] - grade
    deck = gaussian_filter1d(deck, 1.4, mode="nearest")
    return old, x, z, lon, lat, station, heading, deck


def buildings(frame, old, x, z, cuts, width):
    tree = cKDTree(np.column_stack((x, z)))
    lots = [[] for _ in cuts[:-1]]
    for key in read(SRC / "data/sectorKeys.json"):
        if key * 600 < old[0] - 500 or key * 600 > old[-1] + 500:
            continue
        rows = np.array([r[:7] for r in read(REPO / f"public/geo/{key}.json")])
        if len(rows) == 0:
            continue
        dist, idx = tree.query(rows[:, :2])
        for row, d, i in zip(rows, dist, idx):
            a, b, w, h, rot, tall, _ = row
            if d < math.hypot(w, h) * 0.5 + width[i] * 0.5 + 6 or d > 245 or min(w, h, tall) < 1:
                continue
            lon, lat = frame.gps(a, b, old[i])
            part = min(len(lots) - 1, int(np.searchsorted(cuts, i, side="right") - 1))
            lots[part].append([lon, lat, w, h, (90 - math.degrees(rot)) % 360, tall])
    return lots


def bake(leg, out, frame, land, line, limit=0):
    old, x, z, lon, lat, s, bearing, deck = points(leg, line, frame, limit)
    offsets = np.array(OFFSETS)[None, :]
    # Traffic lanes drawn beyond the two routing lanes are manual. Width and
    # shoulder are regional estimates wherever no local road inventory exists.
    spans = read(SRC / "data/roadbook.json")["spans"]
    kinds = np.array([v[1] for v in spans])[np.searchsorted([v[0] for v in spans], old, "right") - 1]
    lanes = np.where(np.isin(kinds, ["motorway", "trunk"]), 4, 2)
    width = lanes * 3.5
    shoulder = np.where(lanes == 4, 1.95, 1.25)
    flags = np.zeros(len(s), int)
    for a, b in read(SRC / "data/highland.json")["bridges"]:
        flags[(old >= a) & (old < b)] |= 1
    cuts = np.r_[np.arange(0, len(s) - 1, 440), len(s) - 1]
    lots = buildings(frame, old, x, z, cuts, width)
    meta = dict(
        version=1,
        distance_m=s[-1],
        offsets_m=OFFSETS,
        segments=[],
        source="US Census Bureau TIGER/Line, OpenStreetMap contributors (ODbL), Mapzen Terrain Tiles, USDA and USGS National Map",
    )
    rails = []
    with tempfile.TemporaryDirectory() as work:
        folder = Path(work)
        for k, (first, last) in enumerate(zip(cuts, cuts[1:])):
            name = f"{leg}_{k:03d}"
            at = slice(first, last + 1)
            r = np.radians(bearing[at, None])
            h, rgb, code = land.at(x[at, None] + offsets * np.cos(r), z[at, None] + offsets * np.sin(r))
            rows = []
            for j, i in enumerate(range(first, last + 1)):
                ocean = np.flatnonzero(code[j] == ord("O"))
                shore = None
                if ocean.size:
                    k0 = min(ocean, key=lambda t: abs(OFFSETS[t]))
                    inland = k0 + 1 if OFFSETS[k0] < 0 else k0 - 1
                    shore = (OFFSETS[k0] + OFFSETS[inland]) * 0.5
                rows.append(
                    [
                        s[i],
                        lon[i],
                        lat[i],
                        round(deck[i], 3),
                        bearing[i],
                        int(flags[i]),
                        h[j].tolist(),
                        rgb[j].tolist(),
                        code[j].tobytes().decode(),
                        int(lanes[i]),
                        width[i],
                        shoulder[i],
                        shore,
                    ]
                )
            for side in [-1, 1]:
                # Infer protection where the measured ground drops away rapidly.
                cliff = (deck[at] - h[:, len(OFFSETS) // 2 + side * 4] > 7.5) & (flags[at] == 0)
                edges = np.flatnonzero(np.diff(np.r_[False, cliff, False]))
                for a, b in edges.reshape(-1, 2):
                    if b - a < 6:
                        continue
                    indices = range(first + a, first + b)
                    rail = [[s[i], round(side * (width[i] / 2 + shoulder[i] + 0.32), 2)] for i in indices]
                    rails.append(dict(id=f"{name}_{side}_{a}", line=rail))
            write(
                folder / (name + ".json"),
                dict(version=1, id=name, offsets_m=OFFSETS, rows=rows, buildings=lots[k]),
            )
            meta["segments"].append(
                dict(id=name, file=name + ".json", source_from_m=int(old[first]), source_to_m=int(old[last]))
            )
        write(folder / "index.json", meta)
        print(
            leg,
            "intervals",
            len(s) - 1,
            "km",
            s[-1] / 1000,
            "lots",
            sum(map(len, lots)),
            "rails",
            len(rails),
            flush=True,
        )
        profile.pack(folder, out)
    profile_land.prepare(out)
    index = profile_links.prepare(out, reach=350.0, rails=rails)
    print(
        len(index["segments"]), "sections", sum(f.stat().st_size for f in out.iterdir()) / 1e6, "MB", flush=True
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out", type=Path)
    parser.add_argument("--leg", choices=LEGS)
    parser.add_argument("--limit", type=int, default=0, help="Trial metres from the start (do not publish)")
    args = parser.parse_args()
    line = np.array(json.loads(subprocess.check_output(["node", HERE / "spine.mjs"])))
    frame, land = Frame(), Land()
    for leg in [args.leg] if args.leg else LEGS:
        bake(leg, args.out / leg, frame, land, line, args.limit)
