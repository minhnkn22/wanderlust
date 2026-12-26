"""Adds buildings that the open map lacks: python3 tools/plots.py, from hanoi/

Reads sources/ocean-park/plots.json (rows of houses read off a layout drawing) and sites.json (towers under construction, and roofs on posts that
are no buildings) and outlines.json (outlines, lines and areas of asphalt that a photograph corrects) and writes build/ocean-park, a copy of the sources with those
rows in map.osm and in changes.json instead of the fragments there. tools/town.sh builds from it. The open map itself stays as it came.
"""
import json
import shutil
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

import shapely

HERE = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(HERE / "atum"))
from tools.streets.town import Map

FROM, OUT = HERE / "sources/ocean-park", HERE / "build/ocean-park"


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for path in FROM.iterdir():
        if path.is_file(): shutil.copy2(path, OUT / path.name)
    plots, changes = json.loads((FROM / "plots.json").read_text()), json.loads((OUT / "changes.json").read_text())
    town = Map(FROM / "map.osm")
    town.place(json.loads((FROM / "map.json").read_text())["box"])
    tree = ET.parse(FROM / "map.osm")
    root, plane = tree.getroot(), town.plane
    sites = json.loads((FROM / "sites.json").read_text())
    # Numbers of their own, the same every time and under 2^53, which the street tool counts in. tools/fronts.py knows houses by 81, towers by 82.
    node = 8 * 10**15

    def add(way, ring, tags):
        nonlocal node
        first = node
        for x, z in ring:
            ET.SubElement(root, "node", id=str(node), version="1", lat=f"{plane.lat - z / plane.north:.8f}", lon=f"{plane.lon + x / plane.east:.8f}")
            node += 1
        one = ET.SubElement(root, "way", id=str(way), version="1")
        for k in [*range(first, node), first]: ET.SubElement(one, "nd", ref=str(k))
        for k, v in tags.items(): ET.SubElement(one, "tag", k=k, v=str(v))

    for k, row in enumerate(plots["rows"]):
        add(81 * 10**14 + k, row["ring"], {"building": "terrace", "building:levels": plots["storeys"], "height:from": "estimate", "source": "layout drawing"})
    for k, row in enumerate(sites["towers"]):
        add(82 * 10**14 + k, row["ring"], {"building": "construction", "name": row["site"], "height": row["height"], "height:from": "published storeys", "source": "satellite"})
    gone = set(plots["instead_of"]) | set(sites["open_roofs"]["instead_of"])
    # Huts that the map shows where a tower stands by now.
    grown = shapely.union_all([shapely.Polygon(t["ring"]) for t in sites["towers"]])
    gone |= {name for name, _, shape in town.areas(["building"]) if shape.intersects(grown)}
    for k, row in enumerate(json.loads((FROM / "outlines.json").read_text())["outlines"]):
        old = row["instead_of"]
        add(83 * 10**14 + k, row["ring"], {a: b for a, b in {**town.tags[old], **changes.get("tags", {}).get(old, {})}.items() if a != "osm"})
        gone.add(old)
    more = json.loads((FROM / "outlines.json").read_text())
    for k, row in enumerate(more["areas"]): add(84 * 10**14 + k, row["ring"], {**row["tags"], "name": row["name"]})
    changes["lines"] = {row["way"]: [[round(plane.lon + x / plane.east, 8), round(plane.lat - z / plane.north, 8)] for x, z in row["line"]] for row in more["lines"]}
    changes["remove"] = sorted(set(changes.get("remove", [])) | gone)
    changes["tags"] = {k: v for k, v in changes.get("tags", {}).items() if k not in gone}
    # Nodes come before ways in such a file.
    root[:] = sorted(root, key=lambda e: {"node": 0, "way": 1, "relation": 2}.get(e.tag, -1))
    tree.write(OUT / "map.osm", encoding="utf-8", xml_declaration=True)
    (OUT / "changes.json").write_text(json.dumps(changes, ensure_ascii=False, indent=1) + "\n")
    print(len(plots["rows"]), "rows of houses,", len(sites["towers"]), "towers,", len(gone), "outlines out")


if __name__ == "__main__": main()
