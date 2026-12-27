"""Cuts a fetched map.osm down to a box, whole ways and what they need, in the order they came.

    python3 crop.py FETCHED_FOLDER OUT_FOLDER SOUTH WEST NORTH EAST

Writes OUT_FOLDER/map.osm and map.json with the same source, credit and day, the new box and a new hash.
"""
import hashlib, json, sys
import xml.etree.ElementTree as ET
from pathlib import Path

src, out = Path(sys.argv[1]), Path(sys.argv[2])
south, west, north, east = map(float, sys.argv[3:7])
root = ET.parse(src / "map.osm").getroot()
at = {n.get("id"): (float(n.get("lat")), float(n.get("lon"))) for n in root.findall("node")}
inside = lambda i: south <= at[i][0] <= north and west <= at[i][1] <= east
ways = {w.get("id") for w in root.findall("way") if any(inside(n.get("ref")) for n in w.findall("nd"))}
relations = {r.get("id") for r in root.findall("relation") if any(m.get("type") == "way" and m.get("ref") in ways for m in r.findall("member"))}
for r in root.findall("relation"):
    if r.get("id") in relations: ways |= {m.get("ref") for m in r.findall("member") if m.get("type") == "way"}
nodes = {n.get("ref") for w in root.findall("way") if w.get("id") in ways for n in w.findall("nd")}
nodes |= {n.get("id") for n in root.findall("node") if inside(n.get("id")) and n.find("tag") is not None}
for one in list(root):
    keep = {"node": nodes, "way": ways, "relation": relations}.get(one.tag)
    if keep is not None and one.get("id") not in keep: root.remove(one)
out.mkdir(parents=True, exist_ok=True)
text = ET.tostring(root, encoding="unicode")
(out / "map.osm").write_text(text)
about = json.loads((src / "map.json").read_text())
about.update(box=[south, west, north, east], sha256=hashlib.sha256(text.encode()).hexdigest(), cropped_from=about["sha256"])
(out / "map.json").write_text(json.dumps(about, indent=2) + "\n")
print(len(nodes), "nodes", len(ways), "ways", len(relations), "relations")
