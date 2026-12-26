"""Footways and bus stops of Ocean Park for the people in it: python3 tools/paths.py [infrastructure.geojson], from hanoi/

Writes game/data/paths.json from sources/ocean-park/map.osm, every footway split where another one meets it, and, with
Overture's infrastructure layer of the same box, game/data/stops.json with the bus stops that the map names.
"""
import json
import sys
from collections import Counter
from pathlib import Path

import shapely

HERE = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(HERE / "atum"))
import grounds_here
from tools.grounds import plan
from tools.streets.town import Map

SOURCE = HERE / "sources/ocean-park"
FOOT = ("footway", "pedestrian", "path")


def main(layer=None):
    # With the lines that a photograph moved, as the town was built.
    built = HERE / "build/ocean-park"
    town = Map(built / "map.osm", {"lines": json.loads((built / "changes.json").read_text()).get("lines", {})}) if (built / "changes.json").exists() else Map(SOURCE / "map.osm")
    town.place(json.loads((SOURCE / "map.json").read_text())["box"])
    ways = [(n, t) for n, t in town.tags.items() if n in town.ways and t.get("highway") in FOOT and t.get("area") != "yes"]
    used = Counter(node for n, _ in ways for node in set(town.ways[n]))
    lines, inside = [], town.box.buffer(-8)
    for name, tags in ways:
        kind = tags.get("footway", "path")
        nodes = [n for n in town.ways[name] if n in town.at]
        part = []
        for i, node in enumerate(nodes):
            part.append(town.at[node])
            if len(part) > 1 and (used[node] > 1 or i == len(nodes) - 1):
                line = shapely.LineString(part)
                if inside.covers(line) and line.length > 0.5: lines.append({"kind": kind, "points": [round(c, 2) for p in part for c in p]})
                part = [part[-1]]
    # Nobody walks through the wall of a school: lines end there, and a new one leads in through each gate.
    steps = lambda points: [q for a, b in zip(points, points[1:]) if a != b for q in shapely.get_coordinates(shapely.segmentize(shapely.LineString([a, b]), 3.5))[:-1].tolist()] + [list(points[-1])]
    lines = [{"kind": kind, "points": [round(float(c), 2) for p in points for c in p]} for kind, points in plan.mended([(r["kind"], steps(list(zip(r["points"][::2], r["points"][1::2])))) for r in lines], grounds_here.plots())]
    out = {"about": "Written by tools/paths.py. Footways of the map in metres, x and z", "credit": json.loads((SOURCE / "map.json").read_text())["credit"], "lines": lines}
    (HERE / "game/data/paths.json").write_text(json.dumps(out, ensure_ascii=False, separators=(",", ":")) + "\n")
    print(len(lines), "footways,", round(sum(shapely.LineString(list(zip(r["points"][::2], r["points"][1::2]))).length for r in lines) / 1000, 1), "km", Counter(r["kind"] for r in lines))
    if not layer: return
    stops = []
    for f in json.loads(Path(layer).read_text())["features"]:
        p = f["properties"]
        if p.get("class") != "bus_stop": continue
        x, z = town.plane.metres(*f["geometry"]["coordinates"][:2])
        if inside.covers(shapely.Point(x, z)): stops.append({"name": (p.get("names") or {}).get("primary") or "", "at": [round(x, 1), round(z, 1)]})
    (HERE / "game/data/stops.json").write_text(json.dumps({"about": "Written by tools/paths.py. Bus stops of the map in metres, x and z", "stops": stops}, ensure_ascii=False, indent=1) + "\n")
    print(len(stops), "bus stops")


if __name__ == "__main__": main(*sys.argv[1:2])
