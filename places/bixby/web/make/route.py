"""Writes ../data/route.json. Needs shapely and ne_10m_land.geojson of Natural Earth:

    python3 route.py ne_10m_land.geojson
"""
import json
import math
import sys
from pathlib import Path

from shapely.geometry import box, shape
from shapely.ops import unary_union

HERE = Path(__file__).resolve().parent
BIXBY = HERE.parents[1]
GAME = BIXBY / "game/data"
WEST, SOUTH, EAST, NORTH = -123.6, 33.3, -117.6, 38.5
K = math.cos(math.radians(36)) * 100  # units of the drawing per degree of longitude, 100 per degree of latitude
# What sources/through/stops.json does not name: from the venues' places on the town's map, the corners of the
# detailed sections and OpenStreetMap.
ELSEWHERE = {
    "dewey": [34.0097, -118.4563], "berkeley": [34.0314, -118.4628], "incline": [34.0187, -118.5041],
    "pch": [34.0223, -118.5092], "king-city": [36.2160, -121.1330], "julia-pfeiffer": [36.1592, -121.6722],
    "bixby": [36.3729, -121.9026], "fort-point": [37.8106, -122.4771], "bush": [37.7898, -122.4085],
}


def apart(a, b):
    return math.hypot((a[0] - b[0]) * 0.81, a[1] - b[1])


def leg(name):
    """Each section knows its box alone. Neighbours meet at the corners that lie closest."""
    boxes = [s["bounds"] for s in json.loads((GAME / f"through/{name}/index.json").read_text())["segments"]]
    corners = [[(w, s), (w, n), (e, s), (e, n)] for w, s, e, n in boxes]
    out = []
    for i, mine in enumerate(corners):
        if i + 1 < len(corners):
            end = min(mine, key=lambda p: min(apart(p, q) for q in corners[i + 1]))
        else:
            end = max(mine, key=lambda p: apart(p, out[-1]))
        if i == 0:
            out.append(max(mine, key=lambda p: apart(p, end)))
        out.append(end)
    return out


def main():
    window = box(WEST, SOUTH, EAST, NORTH)
    shapes = [shape(f["geometry"]) for f in json.loads(Path(sys.argv[1]).read_text())["features"]]
    land = unary_union([s.buffer(0).intersection(window) for s in shapes if s.intersects(window)]).simplify(0.004)
    path = ""
    for p in getattr(land, "geoms", [land]):
        if p.area < 0.0008:
            continue
        for ring in [p.exterior, *[r for r in p.interiors if r.length > 0.05]]:
            path += "M" + "L".join(f"{round((x - WEST) * K, 1):g} {round((NORTH - y) * 100, 1):g}" for x, y in ring.coords) + "Z"
    between = [(-121.893, 36.31), (-121.9052, 36.342), (-121.9017, 36.3715)]
    road = [(-118.4797, 34.0277), *leg("south"), *leg("central"), *between, *leg("north")]
    stops = {d["checkpoint_id"]: [d["lat"], d["lon"]] for d in json.loads((BIXBY / "sources/through/stops.json").read_text())["destinations"]}
    stops.pop("san-francisco")
    stops.update(ELSEWHERE)
    (HERE.parent / "data/route.json").write_text(json.dumps({
        "about": "The coast and the road for the Trip page. Land: Natural Earth 1:10m (public domain), cropped and simplified. Road: corners of the game's own road sections, game/data/through, (c) OpenStreetMap contributors and US Census TIGER/Line.",
        "west": WEST, "north": NORTH, "k": round(K, 5), "land": path,
        "route": [[round(a, 4), round(b, 4)] for a, b in road],
        "stops": {k: [round(a, 4), round(b, 4)] for k, (a, b) in stops.items()},
    }, ensure_ascii=False, separators=(",", ":")))


if __name__ == "__main__":
    main()
