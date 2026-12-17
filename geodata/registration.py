"""Register a high-resolution local frame to the continuous highway survey.

The Malibu road was built before the state corridor, with a different scale
and origin (art/california/route.py). Preserve road physics and saves. At
each overlap, interpolate *distance along the mapped road*, never a chord
between geodetic positions, then record the residual in survey metres.
"""

import json, math
from pathlib import Path
import numpy as np
from shapely.geometry import LineString, Point, box, shape
from shapely.ops import linemerge, unary_union
from alignment import xy, dist, line, pixels
from get import get


def highway(a, b, ref):
    tiles = set()
    for s in range(a, b, 60):
        x, z = line.interpolate(s).coords[0]
        tx, ty = pixels(x, z, 14)
        for i in (-0.16, 0.16):
            for j in (-0.16, 0.16):
                tiles.add((int(tx / 256 + i), int(ty / 256 + j)))
    paths = []
    for i, j in sorted(tiles):
        for f in get(i, j).get("transportation_name", {}).get("features", []):
            if f["properties"].get("ref") != ref:
                continue
            g = shape(f["geometry"]).intersection(box(0, 0, 4096, 4096))
            if g.is_empty:
                continue
            for part in getattr(g, "geoms", [g]):
                if part.geom_type != "LineString":
                    continue
                uv = (np.array(part.coords) / 4096 + [i, j]) / 16384
                lon = uv[:, 0] * 360 - 180
                lat = np.degrees(np.arctan(np.sinh(np.pi * (1 - 2 * uv[:, 1]))))
                # Transform relative to the closest backbone vertex by latitude
                # AND longitude to retain precision on east/west roads.
                block = xy[dist.searchsorted(a - 2000) : dist.searchsorted(b + 2000)]
                world = []
                for u, v in zip(lon, lat):
                    k = np.sum(
                        ((block[:, 2:] - [u, v]) * [0.83, 1]) ** 2, axis=1
                    ).argmin()
                    frame = block[k]
                    world.append(
                        frame[:2]
                        + ([u, v] - frame[2:])
                        * [111320 * math.cos(math.radians(v)), -110980]
                    )
                paths.append(LineString(np.round(world, 1)))
    return linemerge(unary_union(paths))


def station_shift(a, start, end, b, origin, units, ref):
    g = highway(a, b, ref)
    # Prefer the same carriageway throughout each divided segment.
    parts = []
    for l in g.geoms:
        first, last = [line.project(Point(l.coords[i])) for i in (0, -1)]
        parts.append(
            (min(first, last), max(first, last), l if last > first else l.reverse())
        )
    road = []
    while True:
        station = a if not road else line.project(Point(road[-1]))
        if station >= b:
            break
        valid = [
            (abs(i - station), -l.length, l)
            for i, j, l in parts
            if i < station + 10 and j > station + 10
        ]
        l = min(valid, key=lambda x: x[:2])[2]
        if road:
            assert Point(road[-1]).distance(Point(l.coords[0])) < 3
        road.extend(l.coords)
    road = LineString(road)

    def local(s):
        x, z = line.interpolate(s).coords[0]
        frame = xy[dist.searchsorted(s)]
        lon, lat = origin + [x, z] / np.array(units)
        return frame[:2] + ([lon, lat] - frame[2:]) * [
            111320 * math.cos(math.radians(lat)),
            -110980,
        ]

    knots = np.r_[a, np.arange(start, end + 1, 50), b]
    mapped = [
        road.project(line.interpolate(s) if s in (a, b) else Point(local(s)))
        for s in knots
    ]
    assert np.min(np.diff(mapped) / np.diff(knots)) > 0.5
    offsets = []
    for s in range(a, b + 1, 20):
        here = line.interpolate(s)
        p = road.interpolate(np.interp(s, knots, mapped))
        dx, dz = np.subtract(p.coords[0], here.coords[0])
        offsets.append(
            [s, round(dx, 2), round(dz, 2)] if s not in (a, b) else [s, 0, 0]
        )
    print(
        a,
        b,
        "offset at ties",
        [round(line.interpolate(s).distance(road), 1) for s in (a, b)],
    )
    return offsets


if __name__ == "__main__":
    out = station_shift(
        12900, 13900, 20400, 21500, [-118.497, 34.011], [90600, -111100], "1"
    )
    Path("../src/data/registration.json").write_text(
        json.dumps(dict(version=1, offsets=out), separators=(",", ":"))
    )
