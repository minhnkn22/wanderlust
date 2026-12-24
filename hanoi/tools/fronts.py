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

LOOKS = {t["site"]: t["look"] for t in json.loads((MAP / "sites.json").read_text())["towers"]}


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
    # Where the map has a building site, what a machine saw from above are huts.
    areas["site"] = [shape for _, tags, shape in town.areas(["landuse"]) if tags["landuse"] == "construction"]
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
        elif row["id"].startswith("way/82000000000"): style = LOOKS[row["name"]]               # and towers that are being built: sources/ocean-park/sites.json
        elif name == "Depot VinBus" or row["id"] == "way/1226679156": style = "depot"
        elif row["id"].startswith("way/81000000000"): style = "terrace white"                 # tools/plots.py numbers its rows so
        elif inside("vinuni"): style = "vinuni"
        elif inside("brick"): style = "brick"
        elif inside("vinschool"): style = "vinschool"
        elif row["use"] == "parking" and area > 1500: style = "garage"
        elif inside("site") and area < 700 or high > 40 and area < 200: style = "shed"         # the height raster smears a tower over the hut beside it
        elif high > 40: style = "campus" if inside("army") else "sapphire"
        elif inside("industry") or (row["use"] == "industrial"): style = "hall"
        elif inside("estate") and not inside("army"):
            q = min(lines, key=lambda q: lines[q].distance(c))
            edge = r["shape"].minimum_rotated_rectangle.exterior.coords
            sides = sorted(shapely.Point(edge[k]).distance(shapely.Point(edge[k + 1])) for k in range(2))
            if q in ("Hải Đăng", "Biển Hồ"): style = "modern" if area > 60 else "shed"       # among the towers: clubs, kindergartens, kiosks
            elif lines[q].distance(c) > 140 or area < 28: style = "shed" if high < 6 else "tube"
            elif sides[1] > 24 and area > 230: style = "shophouse_" + ("i" if QUARTERS[q] == "indochine" else "m")
            else: style = QUARTERS[q]
        elif inside("academy") or inside("school") or inside("army") or row["use"] in ("school", "university", "dormitory", "kindergarten"): style = "campus" if area > 120 else "tube"
        elif area > 900: style = "hall"
        elif area > 330: style = "campus"
        elif area < 26 or high < 3.6: style = "shed"
        else: style = "tube"
        chosen[row["id"]] = style
        # Storeys are counted in the map, their height was read off the drone picture (research/cameras.json): 3.27 m in Sapphire, 3.5 m in Masteri, and what stands above the last.
        if style in ("sapphire", "masteri") and row["known"] == "levels":
            storey, over = (3.27, 3.3) if style == "sapphire" else (3.5, 5.0)
            chosen[row["id"]] = {"style": style, "height": round(row["height"] / 3.15 * storey + over, 2)}
        # Two solved pictures of VinUni: building D, 3 storeys in the map and four with its arcade, is 21.4 m high, and the main block of five 22.5 m.
        if style == "vinuni" and row["known"] == "levels": chosen[row["id"]] = {"style": style, "height": round(row["height"] / 3.15 * 4.7 + 6.6, 2)}
        # The height raster smears towers over what stands at their feet: kiosks and ventilation of 40 m² came out at four storeys.
        if style == "shed" and (inside("site") or high > 40): chosen[row["id"]] = {"style": style, "height": 3.0}
        elif inside("estate") and row["known"] in ("estimate", "guess"):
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
            # The map's steps end at 226 m where the press gives 186.18, and at 196 m where the solved night picture shows 154: a line through both.
            def step(ring, high, area):
                if high < 100: return dict(ring=ring, high=high, style="techno foot")
                if high == 211 and 200 < area < 290 and min(x for x, _ in ring) > -607: return dict(ring=ring, high=159.0, style="techno bar")      # the lit shaft between the two towers
                return dict(ring=ring, high=round(154 + (high - 196) * (row["height"] - 154) / 30, 1), style=None if high == 226 else "techno low")
            # Sheets of fins with strips of light rise from both ends of each front to the middle of the V, and along the avenue: lightaz.com, from the avenue and from the air.
            fins = lambda a, b, left, right: dict(zip(("from", "to", "high"), (a, b, [left, right])), low=row["foot"] + 7.9, out=0.7, step=1.45, kind="techno fin", palette="techno foot")
            screens = [fins([-591.7, 660.9], [-559.6, 608.4], 8.5, 25), fins([-654.3, 589.8], [-620.1, 612.1], 8.5, 25), fins([-605.7, 622.9], [-618.8, 644.4], 25, 14), fins([-618.8, 644.4], [-591.7, 660.9], 14, 8.5)]
            chosen[name] = {"style": "techno", "parts": [step(ring, high, area) for ring, high, _, area in some], "screens": screens}
        elif (chosen[name] if isinstance(chosen[name], str) else chosen[name]["style"]) == "vinuni":
            # Storeys are counted in the map, 4.5 m each: the square tower of 13 came out 61 m high and the neck of 16 as 75. A mast of 1 m² ends at 108 m, which the press gives as well.
            chosen[name] = {"style": "vinuni", "parts": [dict(ring=ring, high=high or floors * 4.5, style="mast" if area < 3 else "vinuni tower" if floors and floors > 5 else None) for ring, high, floors, area in some]}
    # The map counts the mushroom roof over the mall's entrance as building. On Newone - VinBus 01 it is open below, and Newone's VF 9 pictures were taken there.
    for row, r in found:
        if row["name"] == "Vincom Mega Mall Ocean Park":
            left = r["shape"].difference(shapely.Polygon([(1182, 84), (1203.5, 101), (1210.5, 88.6), (1193, 74.4)]).buffer(0.8, join_style="mitre"))
            left = max(getattr(left, "geoms", [left]), key=lambda g: g.area)
            chosen[row["id"]] = {"style": "mall", "parts": [dict(ring=[list(q) for q in left.simplify(0.3).exterior.coords[:-1]], high=row["height"])]}
    count["drawn lower"] = lowered
    return chosen, count


if __name__ == "__main__":
    chosen, count = choose()
    print(dict(count))
    print(json.dumps(bake(TOWN, json.loads((HERE / "game/data/fronts.json").read_text()), chosen, OUT), ensure_ascii=False))
