"""The plans of the steps that tools/landscape takes for Fort Point, found as its onward.py finds them for a road:
PYTHONPATH=atum python3 plans.py [DAY]

Writes aerial.json (the newest NAIP of the box), colour.json, far_ground.json, far_photo.json and far.json (hills and
city out to 24 km: USGS 3DEP at a third of an arc second, Sentinel-2 of DAY). Without a day it lists the clearest
days of Sentinel-2 over the last two summers and autumns and writes nothing: fog lies here on most of them.
"""
import json, sys, urllib.request
from pathlib import Path
from tools.landscape import onward
from tools.streets.town import Plane

here = Path(__file__).parent
box = json.loads((here / "map/map.json").read_text())["box"]
plane = Plane((box[0] + box[2]) / 2, (box[1] + box[3]) / 2)
one = {"id": "fort_point", "box": box}
if len(sys.argv) < 2:
    R = onward.REACH
    wide = [plane.lon - R / plane.east, plane.lat - R / plane.north, plane.lon + R / plane.east, plane.lat + R / plane.north]
    body = {"collections": ["sentinel-2-l2a"], "bbox": wide, "limit": 250, "datetime": "2025-08-15T00:00:00Z/2026-11-15T00:00:00Z", "query": {"eo:cloud_cover": {"lt": 3}}}
    request = urllib.request.Request(onward.STAC, json.dumps(body).encode(), {"Content-Type": "application/json", "User-Agent": "Atum World map tool"})
    with urllib.request.urlopen(request, timeout=90) as answer: found = json.load(answer)["features"]
    days = {}
    for f in found: days.setdefault(f["properties"]["datetime"][:10], []).append((f["id"].split("_")[4] if f["id"].count("_") > 4 else f["id"], round(f["properties"]["eo:cloud_cover"], 2)))
    for day in sorted(days): print(day, sorted(days[day]))
    raise SystemExit
plan = {"build": "../../../build/sf_gate", "game": "../../../game/data/story/sf_fort/fort_point", "hills": {"day": sys.argv[1]}}
for name, what in onward.hills(one, plane, plan).items(): (here / name).write_text(json.dumps(what, indent=1) + "\n")
(photos, days), = onward.photographs(box)
frame = {"at": [plane.lon, plane.lat], "is": [0, 0], "metres": [plane.east, plane.north]}
x, z = round((box[1] - plane.lon) * plane.east) - 2, round((plane.lat - box[2]) * plane.north) - 2
size = [-2 * x, -2 * z]
(here / "aerial.json").write_text(json.dumps({"about": f"NAIP, {', '.join(days)}, United States Department of Agriculture, public domain, from Microsoft's Planetary Computer", "photo": photos, "sign": onward.SPACE.replace("sentinel-2-l2a", "naip"),
                                              "frame": frame, "area": {"at": [x, z], "size": size}, "step": 1, "bands": [1, 2, 3, 4]}, indent=1) + "\n")
(here / "colour.json").write_text(json.dumps({"about": "The colour of the ground: tools/landscape/colour.py", "photo": plan["build"] + "/aerial.png", "area": {"at": [x, z]}, "step": 1, "map": "map", "water": 0.97,
                                              "erase": {"unclassified": 8}}, indent=1) + "\n")
print("NAIP of", days, len(photos), "sheets")
