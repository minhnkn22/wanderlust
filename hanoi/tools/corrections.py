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
from tools.streets.raster import heights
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
# Storeys with the room on the roof, for the low quarters: (villa, row house).
QUARTERS = {"San Hô": (3.5, 4.5), "Ngọc Trai": (3.5, 4.5), "Sao Biển": (3.5, 4.5), "Hải Âu": (3.5, 4.5), "Hải Đăng": (3.5, 4.5), "Biển Hồ": (3.5, 4.5)}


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
    for name, t, shape in town.areas(["building"]):
        called = t.get("name", "")
        if called in TOWERS and TOWERS[called]: tags[name] = {**TOWERS[called], "height:from": "published"}; count["towers"] += 1
        elif "building:levels" in t or "height" in t: continue
        elif any(called.startswith(k) for k in LEVELS):
            tags[name] = {"building:levels": str(LEVELS.get(called) or next(v for k, v in LEVELS.items() if called.startswith(k))), "height:from": "published"}
            count["towers"] += 1
        elif shape.area < 420 and estate.covers(shape.centroid):
            near = min((streets[k] for k in tree.query(shape.centroid, "dwithin", 60)), key=lambda s: s[0].distance(shape), default=None)
            quarter = next((q for q in QUARTERS if near and q in near[1]), None)
            if not quarter: continue
            box = shapely.minimum_rotated_rectangle(shape).exterior.coords
            narrow = min(shapely.Point(box[0]).distance(shapely.Point(box[1])), shapely.Point(box[1]).distance(shapely.Point(box[2])))
            tags[name] = {"building:levels": str(QUARTERS[quarter][int(narrow < 8.5)]), "height:from": "published", "quarter": quarter}
            count["houses"] += 1
    counted = {"about": "Written by tools/corrections.py from research/*.json. Do not edit.", "tags": tags}
    (MAP / "counted.json").write_text(json.dumps(counted, ensure_ascii=False, indent=1) + "\n")
    made = heights(MAP, counted)
    (MAP / "changes.json").write_text(json.dumps(made, ensure_ascii=False, indent=1) + "\n")
    print(dict(count), json.dumps(made["raster"], ensure_ascii=False)[:400])


if __name__ == "__main__": main()
