"""The map's outlines of houses, put right by the city's: outlines.py THIS_FOLDER

OpenStreetMap draws the houses of this block as plain rectangles, some 1.2 m beside where they stand. The city's outlines
(buildings.json, DataSF ynuv-fyni) are drawn from the air and fit the laser to a few decimetres, but include cornices and
bays that hang over the pavement. So: every way of the map that is one house of the city's (they cover each other by more
than half) gets the city's outline and height, and what then reaches over the measured building line of Bush Street is cut
off: 10.4 m north and 10.8 m south of the middle line (laser, four cross-sections), and 0.32 m more for the fronts that row.py sets before the walls. Writes `outlines` and heights
into changes.json and says what it did.
"""
import json
import math
import sys
import xml.etree.ElementTree as ET

from shapely.geometry import LineString, Polygon

folder = sys.argv[1]
LAT, LON = 37.79025, -122.4098
KX, KZ = 111320 * math.cos(math.radians(LAT)), 110950
SKIN = 0.32          # row.py sets the fronts before the walls by this much
NORTH, SOUTH = 10.4 + SKIN, 10.8 + SKIN


def metres(lon, lat): return ((lon - LON) * KX, -(lat - LAT) * KZ)
def degrees(x, z): return [round(LON + x / KX, 7), round(LAT - z / KZ, 7)]


root = ET.parse(f"{folder}/map.osm").getroot()
nodes = {n.get("id"): metres(float(n.get("lon")), float(n.get("lat"))) for n in root.iter("node")}
members = {m.get("ref") for r in root.iter("relation") for m in r.iter("member") if m.get("type") == "way"}
ways = {}
for way in root.iter("way"):
    tags = {t.get("k"): t.get("v") for t in way.iter("tag")}
    ring = [nodes[n.get("ref")] for n in way.iter("nd") if n.get("ref") in nodes]
    if "building" in tags and len(ring) >= 4 and way.get("id") not in members: ways[way.get("id")] = Polygon(ring).buffer(0)
city = []
for b in json.load(open(f"{folder}/buildings.json"))["buildings"]:
    shape = Polygon([metres(*p) for p in b["rings"][0]]).buffer(0)
    if shape.area > 4: city.append((b, shape))

street = json.load(open(f"{folder}/street.json"))
k, d = street["line"]
x0, x1 = street["points"][0][0], street["points"][-1][0]
middle = LineString([(x0, k * x0 + d), (x1, k * x1 + d)])
# z counts to the south, so left of a line that runs east is south here.
reserve = middle.buffer(-NORTH, single_sided=True, cap_style="flat").union(middle.buffer(SOUTH, single_sided=True, cap_style="flat")).buffer(0.01)

changes = json.load(open(f"{folder}/changes.json"))
outlines, tags, cut, kept = {}, changes.setdefault("tags", {}), 0, 0
gone = set(changes.get("remove", []))
for wid, shape in sorted(ways.items()):
    name = f"way/{wid}"
    if name in gone: continue
    best = max(city, key=lambda c: c[1].intersection(shape).area)
    b, other = best
    both = other.intersection(shape).area
    # One house of the map, one of the city's: each covers more than half of the other.
    if both < 0.5 * shape.area or both < 0.5 * other.area or sum(1 for c in city if c[1].intersection(shape).area > 0.25 * c[1].area) != 1:
        kept += 1
        new = shape
    else:
        new = other
        tags.setdefault(name, {})["height"] = str(round(b["height"], 1))
    trimmed = new.difference(reserve)
    if trimmed.geom_type != "Polygon": trimmed = max(trimmed.geoms, key=lambda g: g.area)
    if new is shape and trimmed.area > shape.area - 0.05: continue
    cut += trimmed.area < new.area - 0.05
    outlines[name] = [degrees(*p) for p in trimmed.simplify(0.05).exterior.coords]
changes["outlines"] = outlines
changes["outlines_about"] = ("M. Written by outlines.py: the city's outline (DataSF ynuv-fyni) for every house that the map and the city draw as one, "
                             "cut back to the building line of Bush Street that the laser shows. Heights of those houses are the city's too.")
json.dump(changes, open(f"{folder}/changes.json", "w"), indent=1)
print(f"{len(outlines)} outlines written, {cut} of them cut back to the building line, {kept} of the map's kept as they are")
