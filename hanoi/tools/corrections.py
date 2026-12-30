"""Corrections for the map of Ocean Park: python3 tools/corrections.py, from hanoi/

Writes sources/ocean-park/counted.json from research/*.json: widths of the named streets, storeys that somebody counted
or the developer published. Then tools.streets.raster fills the rest from the height raster (changes.json).
"""
import json
import sys
from collections import Counter
from pathlib import Path

import shapely
from shapely.strtree import STRtree

HERE = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(HERE / "atum"))
from tools.streets.raster import HUT, heights
from tools.streets.town import Map

MAP = HERE / "sources/ocean-park"
# Carriageway, one way where the two halves are mapped apart: research/ground.json, "estimated_section".
STREETS = {
    "Đường Lý Thánh Tông": (11.25, 3), "Đường Đại Tây Dương": (10.5, 3), "Đường Hải Đăng": (7.5, 2), "Đường San Hô": (7.5, 2), "Đường Sao Biển": (7.5, 2),
    "Hải Âu 2": (7.5, 2), "Đường Biển Hồ": (7.5, 2), "Biển Hồ 2": (7.5, 2), "Biển Hồ 6": (7.5, 2), "Đường Đại Dương": (10.0, 2), "Đường Ngọc Trai": (10.0, 2),
    "Đường Thái Bình Dương": (14.0, 4)}
# research/buildings.json. TechnoPark's 186.18 m is published. Storeys not in the map were published for each cluster.
TOWERS = {"Techno Park Tower": {"height": "186.18", "building:levels": "45"}, "VinUni": {}}
LEVELS = {"The Zurich": 37, "The Beverly": 25, "The London": 26, "The Paris": 30, "The Paris PR6": 38}
# The photographs recorded in research/places.json show four storeys at the primary
# school and three at the kindergarten. Estimate 3.8 m per storey and a 1.6 m
# parapet as in data/fronts.json. Apply the same module to the two kindergarten wings.
SEEN = {"way/1222468000": {"height": "16.8", "building:levels": "4", "height:from": "photograph"},
        "way/1222468011": {"height": "13.0", "building:levels": "3", "height:from": "photograph"},
        "way/1222468024": {"height": "13.0", "building:levels": "3", "height:from": "photograph"}}
# Storeys with the room on the roof, for the low quarters: (villa, row house).
QUARTERS = {"San Hô": (3.5, 4.5), "Ngọc Trai": (3.5, 4.5), "Sao Biển": (3.5, 4.5), "Hải Âu": (3.5, 4.5), "Hải Đăng": (3.5, 4.5), "Biển Hồ": (3.5, 4.5)}

# Outlines that a machine saw in a picture from above and that shut a main street: awnings, vehicles, trees or houses drawn a few metres off.
# No car could pass there. Each lies nearer than 1.1 m to the middle of a lane. None was looked at in a photograph, so one or the other may be a
# real house that stands a little farther back.
REMOVE = {
    "way/1112044240014645": "Hải Đăng 5, 36 m2, 3.4 of them on the carriageway, Google",
    "way/1242768822210328": "an unnamed secondary, 36 m2, 23.1 of them on the carriageway, Google",
    "way/1109207675786127": "Đường Đại Dương, 20 m2, 10.4 of them on the carriageway, Google",
    "way/1042541444313394": "Ngọc Trai 6, 21 m2, 13.3 of them on the carriageway, Google",
    "way/1033452384416127": "an unnamed tertiary, 20 m2, 2.6 of them on the carriageway, Microsoft",
    "way/1215601547019440": "an unnamed tertiary, 52 m2, 7.5 of them on the carriageway, Microsoft",
    "way/1030832621711042": "Đường Lý Thánh Tông, 64 m2, 25.1 of them on the carriageway, Microsoft",
    "way/1055633958303399": "an unnamed secondary, 145 m2, 24.6 of them on the carriageway, Google",
    "way/1190300651888214": "Đường gom từ cầu Thanh Trì đến cầu vượt Phú Thị, 37 m2, 0.2 of them on the carriageway, Google",
    "way/1250105221006251": "Hải Âu 3, 171 m2, 1.5 of them on the carriageway, Google",
    "way/1062887368893147": "Hải Âu 3, 46 m2, 2.7 of them on the carriageway, Google",
    "way/1037186415961842": "Đường Lý Thánh Tông, 13 m2, 2.8 of them on the carriageway, Google",
    "way/1230618045482354": "Đường Lý Thánh Tông, 33 m2, 14.9 of them on the carriageway, Google",
    "way/1084745541257783": "Đường Lý Thánh Tông, 58 m2, 13.9 of them on the carriageway, Microsoft",
    "way/1099554653429637": "Đường Lý Thánh Tông, 57 m2, 5.3 of them on the carriageway, Microsoft",
    "way/1237855551484318": "Đường Lý Thánh Tông, 15 m2, 3.1 of them on the carriageway, Google",
    "way/1159167021232081": "Đường Lý Thánh Tông, 23 m2, 8.6 of them on the carriageway, Google",
    "way/1279555509657500": "an unnamed tertiary, 29 m2, 0.2 of them on the carriageway, Microsoft",
    "way/1059160486128215": "Đường Đại Tây Dương, 86 m2, 22.9 of them on the carriageway, Microsoft",
    "way/1061384712481673": "Đường Đại Tây Dương, 54 m2, 13.4 of them on the carriageway, Microsoft"}


def main():
    town = Map(MAP / "map.osm")
    town.place(json.loads((MAP / "map.json").read_text())["box"])
    tags, count = {}, Counter()
    estate = next(s for n, t, s in town.areas(["landuse=residential"]) if t.get("name") == "Vinhomes Ocean Park")
    streets = []
    for name, t in town.tags.items():
        if name not in town.ways or "highway" not in t: continue
        line = shapely.LineString(town.line(name))
        called, kind, one = t.get("name", ""), t["highway"], t.get("oneway") == "yes"
        if kind in ("residential", "tertiary", "secondary", "unclassified") and called: streets.append((line, called))
        if called in STREETS and (one or called in ("Đường Đại Dương", "Đường Ngọc Trai")):
            wide, lanes = STREETS[called]
            tags[name] = {"width": str(wide), "lanes": str(lanes)}
        elif kind == "secondary" and not called and one and estate.buffer(30).covers(line):
            tags[name] = {"width": "14", "lanes": "4"}           # the 52 m axis
        elif called.startswith(("Ngõ", "Ngách", "Hẻm")): tags[name] = {"width": "3.5"}
        else: continue
        tags[name]["width:from"] = "research/ground.json, estimated from measured spacing"
        count["streets"] += 1
    tree = STRtree([s[0] for s in streets])
    keys, shapes = zip(*((n, s) for n, _, s in town.areas(["building"]) if n not in REMOVE))
    houses = STRtree(shapes)

    paths = STRtree([shapely.LineString(town.line(n)) for n, t in town.tags.items() if n in town.ways and t.get("highway") in ("footway", "path", "pedestrian", "steps", "cycleway")])
    unsure = []

    def piece(name, shape):
        """A machine cuts a row of houses into pieces: one as wide as a house, wall to wall with another, is a house. Guards' rooms, kiosks and transformers are not."""
        a, b, c = (shapely.Point(p) for p in shapely.minimum_rotated_rectangle(shape).exterior.coords[:3])
        return shape.area >= 40 and min(a.distance(b), b.distance(c)) >= 4.5 and any(keys[j] != name and shapes[j].area >= 40 for j in houses.query(shape, "dwithin", 0.6))

    for name, t, shape in town.areas(["building"]):
        called = t.get("name", "")
        if name in REMOVE: continue
        if name in SEEN: tags[name] = dict(SEEN[name]); count["seen"] += 1
        elif called in TOWERS and TOWERS[called]: tags[name] = {**TOWERS[called], "height:from": "published"}; count["towers"] += 1
        elif "building:levels" in t or "height" in t: continue
        elif any(called.startswith(k) for k in LEVELS):
            tags[name] = {"building:levels": str(LEVELS.get(called) or next(v for k, v in LEVELS.items() if called.startswith(k))), "height:from": "published"}
            count["towers"] += 1
        elif shape.area < 60 and estate.covers(shape.centroid) and not piece(name, shape) and t.get("source") != "OpenStreetMap" and (shape.area < 20 or len(paths.query(shape, "dwithin", 0.8))):
            # Four metres by four, or across a footway, and only a machine saw it: from above a van, a parasol or a tree's crown looks the same.
            unsure.append(name)
        elif shape.area < 60 and estate.covers(shape.centroid) and not piece(name, shape):
            tags[name] = {"height": str(HUT), "height:from": "estimate", "height:why": "under 60 m2 and no piece of a row: in the estate no house is that small"}
            count["huts"] += 1
        elif shape.area < 420 and estate.covers(shape.centroid):
            near = min((streets[k] for k in tree.query(shape.centroid, "dwithin", 60)), key=lambda s: s[0].distance(shape), default=None)
            quarter = next((q for q in QUARTERS if near and q in near[1]), None)
            if not quarter: continue
            box = shapely.minimum_rotated_rectangle(shape).exterior.coords
            narrow = min(shapely.Point(box[0]).distance(shapely.Point(box[1])), shapely.Point(box[1]).distance(shapely.Point(box[2])))
            tags[name] = {"building:levels": str(QUARTERS[quarter][int(narrow < 8.5)]), "height:from": "published", "quarter": quarter}
            count["houses"] += 1
    counted = {"about": "Written by tools/corrections.py from research/*.json. Do not edit.", "tags": tags, "remove": sorted([*REMOVE, *unsure])}
    count["unsure, taken out"] = len(unsure)
    (MAP / "counted.json").write_text(json.dumps(counted, ensure_ascii=False, indent=1) + "\n")
    made = heights(MAP, counted)
    (MAP / "changes.json").write_text(json.dumps(made, ensure_ascii=False, indent=1) + "\n")
    print(dict(count), json.dumps(made["raster"], ensure_ascii=False)[:400])


if __name__ == "__main__": main()
