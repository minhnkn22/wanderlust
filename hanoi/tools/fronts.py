"""Which building of Ocean Park has which front: python3 tools/fronts.py, from hanoi/, after tools/town.sh

Reads the town, the names and quarters of the map and game/data/fronts.json (what each style is made of), and writes
game/data/fronts/ through Atum World's tools/fronts. Python needs numpy, shapely and mapbox_earcut.
"""
import json
import os
import sys
from collections import Counter
from pathlib import Path

import shapely

HERE = Path(__file__).resolve().parent.parent
# While the fronts are developed in Atum World itself, FRONTS_FROM may name its checkout.
sys.path.insert(0, os.environ.get("FRONTS_FROM", str(HERE / "atum")))
from tools.fronts.bake import bake, outlines
from tools.streets.town import Map

TOWN, MAP, OUT = HERE / "game/data/town", HERE / "sources/ocean-park", HERE / "game/data/fronts"
# research/buildings.json: names in the map, and what was published about each cluster.
NAMED = [("Sapphire S1", "sapphire"), ("Sapphire S2", "sapphire"), ("S2.", "sapphire"), ("Zenpark", "zenpark"), ("The Pavilion", "pavilion"),
         ("Masteri Waterfront", "masteri"), ("The Zurich", "zurich"), ("The Beverly", "beverly"), ("The London", "london"), ("The Paris", "paris"),
         ("Techno Park Tower", "techno"), ("Vincom Mega Mall", "mall"), ("Ruby Parking", "garage"), ("Nhà để xe", "garage")]
# The low quarters, by the street that a house is nearest to.
QUARTERS = {"San Hô": "indochine", "Hải Âu": "indochine", "Ngọc Trai": "mediterranean", "Sao Biển": "mediterranean", "Biển Hồ": "", "Hải Đăng": ""}


def choose():
    plan, found = outlines(TOWN)
    town = Map(MAP / "map.osm")
    town.place(json.loads((MAP / "map.json").read_text())["box"])
    areas = {}
    for _, tags, shape in town.areas(["landuse", "amenity"]):
        name, kind = tags.get("name", ""), tags.get("amenity") or tags.get("landuse")
        key = ("estate" if name == "Vinhomes Ocean Park" else "vinuni" if "VinUni" in name else "academy" if name == "Học viện Nông nghiệp Việt Nam" else "brick" if "Brighton" in name
               else "vinschool" if "Vinschool" in name else "school" if kind in ("school", "kindergarten") else "industry" if kind == "industrial" else "army" if kind == "military" else None)
        if key: areas.setdefault(key, []).append(shape)
    areas = {k: shapely.union_all(v) for k, v in areas.items()}
    for v in areas.values(): shapely.prepare(v)
    lines = {}
    for name, tags in town.tags.items():
        if name in town.ways and "highway" in tags:
            for q in QUARTERS:
                if q in tags.get("name", ""): lines.setdefault(q, []).append(shapely.LineString(town.line(name)))
    lines = {q: shapely.union_all(v) for q, v in lines.items()}
    chosen, count = {}, Counter()
    whole, lowered = Counter(), 0
    for row, r in found: whole[row["id"]] += r["shape"].area
    for row, r in found:
        if row["id"] in chosen: continue
        name, area, high, c = row["name"], whole[row["id"]], row["height"], r["shape"].centroid
        inside = lambda k: k in areas and areas[k].covers(c)
        style = next((s for start, s in NAMED if name.startswith(start)), None)
        if style: pass
        elif inside("vinuni"): style = "vinuni"
        elif inside("brick"): style = "brick"
        elif inside("vinschool"): style = "vinschool"
        elif row["use"] == "parking" and area > 1500: style = "garage"
        elif high > 40: style = "sapphire"
        elif inside("industry") or (row["use"] == "industrial"): style = "hall"
        elif inside("estate") and not inside("army"):
            q = min(lines, key=lambda q: lines[q].distance(c))
            edge = r["shape"].minimum_rotated_rectangle.exterior.coords
            sides = sorted(shapely.Point(edge[k]).distance(shapely.Point(edge[k + 1])) for k in range(2))
            if q in ("Hải Đăng", "Biển Hồ"): style = "modern" if area > 60 else "shed"       # among the towers: clubs, kindergartens, kiosks
            elif lines[q].distance(c) > 140 or area < 28: style = "shed" if high < 6 else "tube"
            elif sides[1] > 24 and area > 280: style = "shophouse_" + ("i" if QUARTERS[q] == "indochine" else "m")
            else: style = QUARTERS[q]
        elif inside("academy") or inside("school") or inside("army") or row["use"] in ("school", "university", "dormitory", "kindergarten"): style = "campus" if area > 120 else "tube"
        elif area > 900: style = "hall"
        elif area > 330: style = "campus"
        elif area < 26 or high < 3.6: style = "shed"
        else: style = "tube"
        chosen[row["id"]] = style
        # The height raster smears towers over what stands at their feet: kiosks and ventilation of 40 m² came out at four storeys.
        if inside("estate") and row["known"] in ("estimate", "guess"):
            limit = 3.4 if style == "shed" else 11.4 if style == "modern" else None
            if limit and high > limit: chosen[row["id"]] = {"style": style, "height": limit}; lowered += 1
        count[style] += 1
    # TechnoPark's steps and VinUni's tower are in the map as parts. TechnoPark's heights there end at 226 m, where the press gives 186.18: its steps are shrunk to that.
    parts = {}
    for p in json.loads((MAP / "parts.json").read_text())["parts"]:
        ring = [town.plane.metres(*q) for q in p["ring"]]
        shape = shapely.Polygon(ring)
        home = next((row for row, r in found if r["shape"].buffer(3).covers(shape.centroid)), None)
        if home: parts.setdefault(home["id"], (home, []))[1].append((ring, p["height"], p["floors"], shape.area))
    for name, (row, some) in parts.items():
        if row["name"] == "Techno Park Tower":
            chosen[name] = {"style": "techno", "parts": [dict(ring=ring, high=high * row["height"] / 226.0) for ring, high, _, area in some if area > 60]}
        elif chosen[name] == "vinuni":
            # Storeys are counted in the map, 4.2 m each is an estimate. A mast of 1 m² ends at 108 m, which the press gives as well.
            chosen[name] = {"style": "vinuni", "parts": [dict(ring=ring, high=high or floors * 4.2, style="mast" if area < 3 else None) for ring, high, floors, area in some]}
    count["drawn lower"] = lowered
    return chosen, count


if __name__ == "__main__":
    chosen, count = choose()
    print(dict(count))
    print(json.dumps(bake(TOWN, json.loads((HERE / "game/data/fronts.json").read_text()), chosen, OUT), ensure_ascii=False))
