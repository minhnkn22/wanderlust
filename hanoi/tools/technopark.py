"""Place the holiday lights on the same glass and grid as anka_led.

The tower steps consist of several touching solids. Some of their short
return walls meet the street face, with opposite normals one atop the other.
Only the outward strips along the named walls carry the picture.
"""
import math

import numpy as np
from shapely.geometry import LineString, Point, Polygon


def star(line, spec):
    """A five-pointed star folded around the corner and across a dark floor."""
    centre = line.project(Point(spec["at"]))
    inner = spec.get("inner", .42)
    tips = []
    for i in range(10):
        a = math.tau * i / 10
        r = inner if i % 2 else 1.0
        tips.append((r * math.sin(a), r * math.cos(a)))
    outline = Polygon(tips)
    low, high = spec.get("skip", [0, 0])

    def lit(p, y):
        if low < y < high:
            return False
        if y >= high:
            y -= high - low
        u = line.project(Point(p)) - centre
        reach = spec["reach"][0 if u < 0 else 1]
        return outline.contains(Point(u / reach, (y - spec["middle"]) / spec["high"]))

    return lit


def points(row, strips, grids):
    """Records are the actual cells of the finished front. x, y, z in metres, yaw in radians."""
    line = LineString(row["walls"])
    lit = star(line, row["star"]) if "star" in row else None
    made = {}
    for one in strips:
        wide = float(one[16])
        a = one[[3, 11]].astype(float)
        along = one[[0, 8]].astype(float)
        along /= np.linalg.norm(along)
        end = a + along * wide
        if max(line.distance(Point(a)), line.distance(Point(end))) > 2.0:
            continue
        # The close returns fit the distance test too, but turn off the face.
        if line.project(Point(end)) - line.project(Point(a)) < .90 * wide:
            continue
        low = max(row["low"], float(one[7]))
        high = min(row["high"], float(one[7]) + float(one[14]) * float(one[17]))
        dx, dy = grids[int(one[12])]
        begin = float(a @ along)
        outside = np.array([-along[1], along[0]]) * row["out"]
        yaw = round(math.atan2(-along[1], along[0]), 4)
        for j in range(math.ceil(low * 2 / dy), math.floor(high * 2 / dy) + 1):
            y = j * dy / 2
            half = .5 * (j % 2)
            for i in range(math.ceil(begin / dx - half), math.floor((begin + wide) / dx - half) + 1):
                p = a + along * ((i + half) * dx - begin)
                if lit and not lit(p, y):
                    continue
                x, z = map(float, p + outside)
                made[round(x, 1), round(y, 1), round(z, 1)] = [round(x, 2), round(y, 2), round(z, 2), yaw]
    return list(made.values())


def lights(rows, kinds, index, records):
    """Use the shader pitch for each strip, including where two faces meet."""
    grids = {}
    for i, name in enumerate(index["kinds"]):
        if name.startswith("techno ") and kinds[name].get("led", 0) > 0:
            spec = kinds[name]
            grids[i] = spec["led_wide"], spec["led_high"]
    strips = []
    ids = sorted(grids)
    for section in index["sections"]:
        offset, count = section["strips"]
        batch = records[offset:offset + count]
        strips.extend(batch[np.isin(batch[:, 12], ids)])
    return {row["id"]: points(row, strips, grids) for row in rows if row["make"] == "points"}
