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
from scipy.ndimage import gaussian_filter1d, maximum_filter1d, map_coordinates
from scipy.interpolate import CubicSpline
from scipy.spatial import cKDTree

import highway_lanes
import readings
from hillside import terraces
from relief import Relief
from withheld import Colour, positions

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
                (1 - abs(a - u - i))
                * (1 - abs(b - v - j))
                * self.h[k, (v + j) % self.n, (u + i) % self.n]
            )
        return valid, height


class Inset:
    """The denser Malibu survey uses the original local metres of art/california.
    The regional grid uses the registered origin instead. Mix at the perimeter
    in world metres so there is no change of datum across the seam.
    """

    def __init__(self):
        info = read(REPO / "godot/regions/malibu.json")["terrain"]
        self.left, self.top = info["firstSample"]
        self.right, self.bottom = info["lastSample"]
        self.rgb = np.asarray(Image.open(SRC / "assets/pch.webp").convert("RGB"))
        self.dem = np.frombuffer(raw("pch"), "<i2").reshape(self.rgb.shape[:2]) * 0.1
        self.tide = (
            np.frombuffer(raw("tide"), "u1")
            .reshape(*(n // 2 + 1 for n in self.dem.shape))
            .astype(float)
            - 127
        )

    def apply(self, x, z, y, rgb, sea, labels):
        inner = np.minimum.reduce(
            [x - self.left, self.right - x, z - self.top, self.bottom - z]
        )
        k = inner > 0
        if not k.any():
            return
        uv = np.stack((z[k] - self.top, x[k] - self.left))
        mix = np.clip(inner[k] / 135, 0, 1)
        mix = mix * mix * (3 - 2 * mix)
        height = map_coordinates(self.dem, uv / 2, order=1)
        colour = np.column_stack(
            [map_coordinates(c, uv / 2, order=1) for c in self.rgb.transpose(2, 0, 1)]
        )
        # The laser survey returns the sea surface. Use the mapped edge,
        # not those returns, to decide where waves can reach the sand.
        tide = map_coordinates(self.tide, uv / 4, order=1)
        height = np.where(tide > 0, -np.minimum(4, 0.1 * tide + 0.65), height)
        y[k] += mix * (height - y[k])
        rgb[k] = np.rint(rgb[k] + mix[:, None] * (colour - rgb[k]))
        sea[k] = np.where(mix > 0.5, tide > 0, sea[k])
        labels[k] = np.where((labels[k] == 8) & ~sea[k], 0, labels[k])
        labels[k] = np.where(
            (mix > 0.5) & (tide <= 0) & (tide >= -28) & (height < 4), 7, labels[k]
        )


class Land:
    def __init__(self):
        self.inset = Inset()
        self.withheld = Colour()
        m = read(SRC / "data/coastal.json")
        n = m["n"]
        self.local = TileGrid(m["cells"], n, m["size"] / n)
        self.labels = np.frombuffer(raw("cover"), "u1").reshape(-1, n, n).copy()
        local = np.frombuffer(raw("coastal"), "<i2").reshape(-1, n, n).cumsum(2)
        self.local.h = np.where(self.labels == 8, -4, np.maximum(-4, local))
        readings.mend("local", self.local, self.labels)
        self.columns = m["columns"]
        self.samples = m["colourSamples"]
        self.picture = np.array(Image.open(SRC / "assets/coastal.webp").convert("RGB"))
        m = read(SRC / "data/ranges.json")
        self.far = TileGrid(m["tiles"], m["side"], m["spacing"])
        b = np.frombuffer(raw("ranges"), "u1").reshape(2, -1).T.copy().view("<i2")
        h = b.reshape(-1, m["side"], m["side"]).cumsum(2) * m["vertical"]
        self.far.h = np.where(h > 0, h, -8)
        readings.mend("far", self.far)

    def at(self, east, south, shift, geo):
        x, z = east + shift[0], south + shift[1]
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
        tile = grid.lookup(
            np.floor(tx).astype(int) * grid.n, np.floor(tz).astype(int) * grid.n
        )
        px = (tile % self.columns) * side + np.rint(tx % 1 * self.samples).astype(int)
        pz = (tile // self.columns) * side + np.rint(tz % 1 * self.samples).astype(int)
        rgb = self.picture[pz, px].astype(int)
        # Complete the picture before its edge colour is carried outwards.
        self.withheld.apply(*geo, rgb, tile >= 0)
        # The colour atlas is narrower than the elevation grid. Carry each side's
        # own hill colour outwards beyond its edge, with separate water and land.
        mid = x.shape[1] // 2
        for indices in (slice(mid, None), slice(mid, None, -1)):
            part = rgb[:, indices]
            for j in range(1, part.shape[1]):
                missing = tile[:, indices][:, j] < 0
                part[missing, j] = part[missing, j - 1]
        sea = (labels == 8) | ((y < 0.0) & (labels == 0))
        self.inset.apply(east, south, y, rgb, sea, labels)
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
        self.offsets = np.array(read(SRC / "data/registration.json")["offsets"]).T
        self.lat0 = base[1]
        lat = self.lat0 - pts[:, 1] / 110980
        self.lon = base[0] + np.cumsum(
            np.diff(pts[:, 0], prepend=0) / (111320 * np.cos(np.radians(lat)))
        )
        self.x = pts[:, 0]
        self.dist = np.r_[0, np.cumsum(np.linalg.norm(np.diff(pts, axis=0), axis=1))]

    def shift(self, station):
        # Same 20 m tie points as the original routePosition.highwayProjection.
        axis, dx, dz = self.offsets
        return tuple(np.interp(station, axis, a, left=0, right=0) for a in (dx, dz))

    def gps(self, x, z, original):
        dx, dz = self.shift(original)
        x, z = x + dx, z + dz
        lat = self.lat0 - z / 110980
        a = np.interp(original, self.dist, self.x)
        lon = np.interp(original, self.dist, self.lon) + (x - a) / (
            111320 * np.cos(np.radians(lat))
        )
        return lon, lat


def points(leg, line, frame, limit, relief=None):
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
        curve = (
            3 * (1 - u) ** 2 * u * [6, -95]
            + 3 * (1 - u) * u**2 * (goal + [48, 65])
            + u**3 * goal
        )
        x, z = np.r_[x, x[-1] + curve[:, 0]], np.r_[z, z[-1] + curve[:, 1]]
        old = np.r_[old, old[-1] + np.arange(1, steps + 1) * 8]
        deck = np.r_[deck, deck[-1] + (27.2 - deck[-1]) * u[:, 0]]
    # The source's urban intersections have right-angle vertices and the
    # occasional divided-highway crossover. Round them at car scale.
    # The local overlay is piecewise linear. Fit the final registered
    # alignment, otherwise a 20 m registration knot can reintroduce an
    # abrupt turn after the base line has already been rounded.
    dx, dz = frame.shift(old)
    x, z = [gaussian_filter1d(a, 1.65, mode="nearest") for a in (x + dx, z + dz)]
    # An 8 m chord cuts into tight hairpins. Keep the section endpoints and
    # only spend extra samples where the tangent rotates over a chord. The
    # original station is still the reference for service points and bridges.
    path = CubicSpline(old, np.column_stack((x, z)))
    turns = np.abs(np.diff(np.unwrap(np.arctan2(*np.diff(path(old), axis=0).T))))
    dense = maximum_filter1d(np.r_[0, turns], size=5) > np.radians(5)
    extra = old[:-1][dense, None] + np.array([2.0, 4.0, 6.0])
    finer = np.sort(np.r_[old, extra.ravel()])
    deck = np.interp(finer, old, deck)
    old = finer
    x, z = path(old).T
    # Preserve the local-map inputs for the finer Malibu height inset
    # and its building inventory. gps() and the statewide tiles add this once.
    dx, dz = frame.shift(old)
    x, z = x - dx, z - dz
    lon, lat = frame.gps(x, z, old)
    xy, lengths = profile._trace(lon, lat, np.zeros(2))
    station = np.r_[0, np.cumsum(lengths)]
    tangent = np.gradient(xy, station, axis=0)
    angle = np.arctan2(tangent[:, 0], -tangent[:, 1])
    heading = np.degrees(angle) % 360
    grade = station * 0.076
    deck = np.maximum(3.0, deck)
    if leg == "south":
        deck[:20] = np.linspace(5.6, deck[19], 20)
        # Laser returns averaged along the highway at four metre stations.
        centre = read(SRC / "data/pch.json")["base"]
        knots = 13500 + np.arange(len(centre)) * 4
        fade = np.clip(np.minimum(old - knots[0], knots[-1] - old) / 400, 0, 1)
        deck += (np.interp(old, knots, centre) - deck) * fade
    elif leg == "north":
        deck[:20] = np.linspace(71.5, deck[19], 20)
    if relief is not None:
        relief.deck(lon, lat, heading, deck)
        # A bare-earth survey measures the channel, not the bridge. Stay
        # on the grade between dry approaches and keep the bed independently.
        for start, end in highway_lanes.crossings(leg, station):
            dry = [max(0, start - 2), min(len(station) - 1, end + 2)]
            span = slice(dry[0], dry[1] + 1)
            deck[span] = np.interp(station[span], station[dry], deck[dry])
    deck = np.minimum.accumulate(deck - grade) + grade
    deck = np.minimum.accumulate((deck + grade)[::-1])[::-1] - grade
    # Smooth on an evenly spaced grid to avoid a change of grade at the
    # boundary of a tighter sampling interval.
    grid = np.arange(0, station[-1] + 2.0, 2.0)
    deck = np.interp(
        station,
        grid,
        gaussian_filter1d(np.interp(grid, station, deck), 5.6, mode="nearest"),
    )
    return old, x, z, lon, lat, station, heading, deck


def buildings(old, x, z, cuts, width):
    tree = cKDTree(np.column_stack((x, z)))
    lots = [[] for _ in cuts[:-1]]
    landing = read(HERE / "malibu_landing/site.json")
    px, pz = landing["source_at"]
    cs, sn = math.cos(landing["yaw"]), math.sin(landing["yaw"])
    for key in read(SRC / "data/sectorKeys.json"):
        if key * 600 < old[0] - 500 or key * 600 > old[-1] + 500:
            continue
        # Field 8 is the height estimated from lidar returns inside the
        # footprint by art/california/raster.py. Elsewhere use the map.
        rows = np.array(
            [
                [*r[:5], r[7] if len(r) > 7 else r[5], r[6]]
                for r in read(REPO / f"public/geo/{key}.json")
            ]
        )
        if len(rows) == 0:
            continue
        dist, idx = tree.query(rows[:, :2])
        for row, d, i in zip(rows, dist, idx):
            a, b, w, h, rot, tall, _ = row
            if (
                d < math.hypot(w, h) * 0.5 + width[i] * 0.5 + 6
                or d > 245
                or min(w, h, tall) < 1
            ):
                continue
            # Remove the old aerial boxes before producing fronts or collision.
            u, v = cs * (a - px) - sn * (b - pz), sn * (a - px) + cs * (b - pz)
            if any(x0 < u < x1 and z0 < v < z1 for x0, z0, x1, z1 in landing["clear"]):
                continue
            part = min(len(lots) - 1, int(np.searchsorted(cuts, i, side="right") - 1))
            lots[part].append([a, b, w, h, rot, tall, i])
    return lots


def settle(lots, frame, old, x, z, bearing, heights):
    """Fit one section's lots to its own cross sections, in degrees."""
    tree = cKDTree(np.column_stack((x, z)))
    r = np.radians(bearing)
    right = np.column_stack((np.cos(r), np.sin(r)))

    def ground(points):
        _, j = tree.query(points)
        out = ((points - np.column_stack((x[j], z[j]))) * right[j]).sum(1)
        return np.array([np.interp(o, OFFSETS, heights[k]) for o, k in zip(out, j)])

    rows = []
    for a, b, w, h, rot, tall, i in lots:
        for u, v, p, q, high in terraces(a, b, w, h, rot, tall, ground):
            lon, lat = frame.gps(u, v, old[int(i)])
            rows.append([lon, lat, p, q, (90 - math.degrees(rot)) % 360, high])
    return rows


def bake(leg, out, frame, land, line, limit=0):
    relief = Relief(leg, profile._axes)
    old, x, z, lon, lat, s, bearing, deck = points(leg, line, frame, limit, relief)
    offsets = np.array(OFFSETS)[None, :]
    # Traffic lanes drawn beyond the two routing lanes are manual. Width and
    # shoulder are regional estimates wherever no local road inventory exists.
    spans = read(SRC / "data/roadbook.json")["spans"]
    kinds = np.array([v[1] for v in spans])[
        np.searchsorted([v[0] for v in spans], old, "right") - 1
    ]
    estimate = np.where(np.isin(kinds, ["motorway", "trunk"]), 4, 2)
    lanes = highway_lanes.apply(leg, s, estimate)
    width = lanes * 3.5
    shoulder = np.where(lanes == 4, 1.95, 1.25)
    flags = np.zeros(len(s), int)
    for a, b in read(SRC / "data/highland.json")["bridges"]:
        flags[(old >= a) & (old < b)] |= 1
    for start, end in highway_lanes.crossings(leg, s):
        flags[start:end] |= 1
    cuts = np.r_[np.searchsorted(old, np.arange(old[0], old[-1], 3520)), len(s) - 1]
    lots = buildings(old, x, z, cuts, width)
    landing = read(HERE / "malibu_landing/site.json") if leg == "south" else None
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
            east = x[at, None] + offsets * np.cos(r)
            south = z[at, None] + offsets * np.sin(r)
            geo = positions(
                dict(lon=lon[at], lat=lat[at], bearing=bearing[at], offsets=OFFSETS),
                profile._axes,
            )
            h, rgb, code = land.at(east, south, frame.shift(old[at, None]), geo)
            relief.ground(lon[at], lat[at], bearing[at], offsets[0], h, code)
            lots[k] = settle(lots[k], frame, old, x[at], z[at], bearing[at], h)
            # Reserve the measured landing before Atum shares this section
            # with its vegetation workers. Water and physics stay unchanged.
            if (
                landing
                and old[first] <= landing["source_station_m"] + 500
                and old[last] >= landing["source_station_m"] - 500
            ):
                a = east - landing["source_at"][0]
                b = south - landing["source_at"][1]
                cs, sn = np.cos(landing["yaw"]), np.sin(landing["yaw"])
                u, v = cs * a - sn * b, sn * a + cs * b
                for x0, z0, x1, z1 in landing["bare"]:
                    bare = (u > x0 - 4) & (u < x1 + 4) & (v > z0 - 4) & (v < z1 + 4)
                    code[bare & (code != ord("O"))] = ord("B")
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
                cliff = (deck[at] - h[:, len(OFFSETS) // 2 + side * 4] > 7.5) & (
                    flags[at] == 0
                )
                edges = np.flatnonzero(np.diff(np.r_[False, cliff, False]))
                for a, b in edges.reshape(-1, 2):
                    if b - a < 6:
                        continue
                    indices = range(first + a, first + b)
                    rail = [
                        [s[i], round(side * (width[i] / 2 + shoulder[i] + 0.32), 2)]
                        for i in indices
                    ]
                    rails.append(dict(id=f"{name}_{side}_{a}", line=rail))
            write(
                folder / (name + ".json"),
                dict(
                    version=1, id=name, offsets_m=OFFSETS, rows=rows, buildings=lots[k]
                ),
            )
            meta["segments"].append(
                dict(
                    id=name,
                    file=name + ".json",
                    source_from_m=int(old[first]),
                    source_to_m=int(old[last]),
                )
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
    profile_land.prepare(out, infill=relief.infill if relief.sites else None)
    index = profile_links.prepare(out, reach=350.0, rails=rails)
    print(
        len(index["segments"]),
        "sections",
        sum(f.stat().st_size for f in out.iterdir()) / 1e6,
        "MB",
        flush=True,
    )


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("out", type=Path)
    parser.add_argument("--leg", choices=LEGS)
    parser.add_argument(
        "--limit",
        type=int,
        default=0,
        help="Trial metres from the start (do not publish)",
    )
    args = parser.parse_args()
    line = np.array(json.loads(subprocess.check_output(["node", HERE / "spine.mjs"])))
    frame, land = Frame(), Land()
    for leg in [args.leg] if args.leg else LEGS:
        bake(leg, args.out / leg, frame, land, line, args.limit)
