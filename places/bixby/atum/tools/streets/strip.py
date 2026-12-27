"""Cut a fetched map down to a strip along a route: python3 -m tools.streets.strip MAP OUT ROUTE.json [--wide 160] [--houses 80]

The drive between two places of a town needs the streets it takes and what one sees from them, not the district around. ROUTE.json is a list of lines, [[[lon, lat], ...], ...], such as the way there and the way back
(tools/streets/ways.py finds them). Streets stay as far as `wide` metres from it and end there, houses, walls and trees as far as `houses`. A park or a yard stays whole if any of it lies in the strip.

Writes OUT/map.osm and OUT/map.json with the same source, credit and day, the strip's own box and what was asked. The same input gives the same files.
"""
import argparse
import hashlib
import json
import xml.etree.ElementTree as ET
from pathlib import Path

import numpy as np
import shapely
from .town import Plane


def strip(source, out, lines, wide=160.0, houses=80.0):
    source, out = Path(source), Path(out)
    root = ET.parse(source / "map.osm").getroot()
    about = json.loads((source / "map.json").read_text())
    lat = float(np.mean([p[1] for line in lines for p in line]))
    plane = Plane(lat, 0)
    east, north = plane.east, plane.north
    flat = lambda points: np.asarray(points, float) * [east, north]
    way = shapely.union_all([shapely.LineString(flat(line)) for line in lines])
    near = {"street": way.buffer(wide), "house": way.buffer(houses)}
    for one in near.values(): shapely.prepare(one)

    nodes = {n.get("id"): (float(n.get("lon")), float(n.get("lat"))) for n in root.iter("node")}
    ids = list(nodes)
    places = shapely.points(flat([nodes[i] for i in ids]))
    inside = {kind: {i for i, yes in zip(ids, shapely.contains(area, places)) if yes} for kind, area in near.items()}
    tags = lambda one: {t.get("k"): t.get("v") for t in one.findall("tag")}

    ways, streets = {}, set()
    for one in root.findall("way"):
        told, refs = tags(one), [n.get("ref") for n in one.findall("nd")]
        street = "highway" in told
        kind = "street" if street else "house"
        here = [i for i, ref in enumerate(refs) if ref in inside[kind]]
        # A long segment may cross the strip without a single node in it, or an area surround it.
        if not here and len(refs) >= 2 and all(r in nodes for r in refs):
            points = flat([nodes[r] for r in refs])
            shape = shapely.Polygon(points) if len(refs) > 3 and refs[0] == refs[-1] else shapely.LineString(points)
            if near[kind].intersects(shape): here = [0, len(refs) - 1]
        if not here: continue
        if street and refs[0] != refs[-1]:
            # One point beyond the edge at either end, so that nothing ends short of it.
            for n in one.findall("nd")[:max(here[0] - 1, 0)] + one.findall("nd")[here[-1] + 2:]: one.remove(n)
        if street: streets.add(one.get("id"))
        ways[one.get("id")] = one
    every = {w.get("id"): w for w in root.findall("way")}
    relations = set()
    for one in root.findall("relation"):
        members = [m.get("ref") for m in one.findall("member") if m.get("type") == "way"]
        # A turn that is forbidden needs all its streets. A house in several outlines gets the ones that are missing.
        turn = tags(one).get("type", "").startswith("restriction")
        if not (all if turn else any)(m in ways for m in members) or not members: continue
        relations.add(one.get("id"))
        for m in members:
            if m in every: ways.setdefault(m, every[m])
    used = {n.get("ref") for one in ways.values() for n in one.findall("nd")}
    used |= {n.get("id") for n in root.findall("node") if n.get("id") in inside["house"] and n.find("tag") is not None}
    keep = {"node": used, "way": set(ways), "relation": relations}
    for one in list(root):
        if one.tag in keep and one.get("id") not in keep[one.tag]: root.remove(one)

    west, south, to_east, to_north = near["street"].bounds
    box = [round(south / north, 6), round(west / east, 6), round(to_north / north, 6), round(to_east / east, 6)]
    text = ET.tostring(root, encoding="unicode")
    out.mkdir(parents=True, exist_ok=True)
    (out / "map.osm").write_text(text)
    about.update(box=box, sha256=hashlib.sha256(text.encode()).hexdigest(), cut_from=about.get("sha256"), strip={"wide": wide, "houses": houses, "route": [[[round(x, 6), round(y, 6)] for x, y in line] for line in lines]})
    (out / "map.json").write_text(json.dumps(about, indent=1) + "\n")
    return {"nodes": len(used), "ways": len(ways), "streets": len(streets), "relations": len(relations), "box": box}


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("map"); parser.add_argument("out"); parser.add_argument("route")
    parser.add_argument("--wide", type=float, default=160.0); parser.add_argument("--houses", type=float, default=80.0)
    args = parser.parse_args()
    print(json.dumps(strip(args.map, args.out, json.loads(Path(args.route).read_text()), args.wide, args.houses)))
