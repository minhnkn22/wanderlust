"""Filter mapped roofs alongside a coast road in the route's own metre frame.

Run from geodata after cliffRoute.py. See lab/cliffHouses.md.
"""

import json
import math
import subprocess
from pathlib import Path
from collections import Counter

from shapely.geometry import LineString, Polygon, Point
from shapely.strtree import STRtree

from cliffRoute import TILES, parts, metres
from townLots import outer_ring

OUT = Path("../src/builder")
# Local observations from mapped POI positions. No names survive into gameplay.
SITES = {(874.0, 809.0): "tower", (827.0, 715.0): "veranda", (777.0, 1073.0): "stone"}
DISTRICT = {
    "town": "cruz",
    "s": 600597,
    "style": {
        "alcove": "bay",
        "families": ["board", "board", "board", "sash", "tile", "court"],
        "upper": 0.55,
        "trade": 0,
    },
}


def existing(route):
    # Match the active street pack including its rejections and repositioning.
    code = """
import {townLots} from '../src/townBlocks.js'
import {nodes} from '../src/blockGraph.js'
const origin=nodes.find(n=>n.id===process.argv[1])
const rings=townLots.filter(q=>Math.abs(q.x-origin.x)<1350&&Math.abs(q.z-origin.z)<1200)
    .map(q=>q.ring.map(([u,v])=>[q.x-origin.x+u,q.z-origin.z+v]))
console.log(JSON.stringify(rings))
"""
    rings = json.loads(
        subprocess.check_output(
            ["node", "--input-type=module", "-e", code, route["anchor"]]
        )
    )
    return STRtree(list(map(Polygon, rings)))


def compile_lots(route, connector):
    road = LineString(route["road"])
    link = LineString(connector["road"])
    existing_lots = existing(route)
    buckets = []
    for t in TILES:
        for raw, tags in parts(t, "building"):
            if (
                raw.geom_type != "Polygon"
                or tags.get("hide_3d")
                or tags.get("render_min_height")
            ):
                continue
            shape = Polygon(list(map(metres, raw.exterior.coords)))
            if not shape.is_valid or shape.area < 40:
                continue
            c = shape.centroid
            link_gap = shape.distance(link)
            road_gap = shape.distance(road)
            by_link = c.x < 800 and c.y > 205 and link_gap <= 92
            if road_gap > 144 and not by_link:
                continue
            if link_gap < 9.55 or len(
                existing_lots.query(shape, predicate="intersects")
            ):
                continue
            feature = next(
                (k for q, k in SITES.items() if shape.contains(Point(q))), None
            )
            d = road.project(c)
            # Positive lateral is inland along increasing station.
            a = road.interpolate(max(0, d - 1))
            b = road.interpolate(d + 1)
            side = (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x)
            if (
                feature != "tower"
                and not by_link
                and (side <= 0 or d < 5 or d >= road.length - 1)
            ):
                continue
            if road_gap < 9.55:
                continue
            # Use the existing lot cleaner for short roofline spurs.
            result = outer_ring(shape)
            if (
                result is None
                or min(result.distance(road), result.distance(link)) < 9.55
            ):
                continue
            h = tags.get("render_height", 0)
            buckets.append((result, feature, h if h >= 7 else None))

    # The vector-tile margins can contain identical or truncated outlines.
    # Choose the larger ring, regardless of tile order.
    buckets.sort(key=lambda t: (-t[0].area, t[0].bounds))
    index = STRtree([v[0] for v in buckets])
    used = set()
    lots = []
    for i, (shape, feature, height) in enumerate(buckets):
        if any(
            j in used and shape.intersection(buckets[j][0]).area > 0.05
            for j in index.query(shape)
        ):
            continue
        used.add(i)
        c = shape.centroid
        x, z = round(c.x, 2), round(c.y, 2)
        ring = [
            [round(a - x, 2), round(b - z, 2)]
            for a, b in list(shape.exterior.coords)[:-1]
        ]
        row = dict(id=f"cf-{round(x*100)}-{round(z*100)}", x=x, z=z, ring=ring)
        if feature:
            row[feature] = True
        if feature == "tower":
            row["extent"] = math.ceil(max(math.hypot(*v) for v in ring))
        if height:
            row["height"] = height
        lots.append(row)
    assert len(lots) == len({b["id"] for b in lots})
    assert all(sum(k in row for row in lots) == 1 for k in SITES.values())
    print(len(lots), Counter(len(q["ring"]) for q in lots))
    print([b for b in lots if any(k in b for k in SITES.values())])
    return sorted(lots, key=lambda q: (q["x"], q["z"]))


if __name__ == "__main__":
    route = json.loads((OUT / "westCliff.json").read_text())
    lots = compile_lots(route, json.loads((OUT / "cliffLink.json").read_text()))
    result = dict(
        version=1, id=route["id"], anchor=route["anchor"], **DISTRICT, lots=lots
    )
    (OUT / "cliffHouses.json").write_text(
        json.dumps(result, separators=(",", ":")) + "\n"
    )
