"""Adds houses that the open map lacks: python3 tools/plots.py, from hanoi/

Reads sources/ocean-park/plots.json (rows of houses read off a layout drawing) and writes build/ocean-park, a copy of the sources with those
rows in map.osm and in changes.json instead of the fragments there. tools/town.sh builds from it. The open map itself stays as it came.
"""
import json
import shutil
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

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
    # Numbers of their own, far from those of the map and the same every time.
    node, way = 8 * 10**15, 81 * 10**14      # under 2^53, which the street tool counts in
    for row in plots["rows"]:
        first = node
        for x, z in row["ring"]:
            ET.SubElement(root, "node", id=str(node), version="1", lat=f"{plane.lat - z / plane.north:.8f}", lon=f"{plane.lon + x / plane.east:.8f}")
            node += 1
        one = ET.SubElement(root, "way", id=str(way), version="1")
        for k in [*range(first, node), first]: ET.SubElement(one, "nd", ref=str(k))
        for k, v in {"building": "terrace", "building:levels": str(plots["storeys"]), "height:from": "estimate", "source": "layout drawing"}.items(): ET.SubElement(one, "tag", k=k, v=v)
        way += 1
    gone = set(plots["instead_of"])
    changes["remove"] = sorted(set(changes.get("remove", [])) | gone)
    changes["tags"] = {k: v for k, v in changes.get("tags", {}).items() if k not in gone}
    # Nodes come before ways in such a file.
    root[:] = sorted(root, key=lambda e: {"node": 0, "way": 1, "relation": 2}.get(e.tag, -1))
    tree.write(OUT / "map.osm", encoding="utf-8", xml_declaration=True)
    (OUT / "changes.json").write_text(json.dumps(changes, ensure_ascii=False, indent=1) + "\n")
    print(len(plots["rows"]), "rows of houses,", len(gone), "fragments out")


if __name__ == "__main__": main()
