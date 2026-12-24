"""The houses between Pacific Coast Highway and the beach, from the surveys to the records in this folder:

    PATH=venv/bin:$PATH python3 make.py WORK ATUM_WORLD

ATUM_WORLD is a checkout of the engine at the revision of godot/atum-world.lock.json. WORK keeps what was downloaded: 30 MB of laser points.
Needs numpy, scipy, shapely, mapbox_earcut, Pillow and laspy. docs/godot-beach-houses.md says what is measured and what is not.
"""
import json
import subprocess
import sys
from pathlib import Path

import numpy as np
import shapely
from shapely.geometry import LineString
from shapely.ops import substring

HERE = Path(__file__).resolve().parent
LASER = "https://s3-us-west-2.amazonaws.com/usgs-lidar-public/CA_LosAngeles_1_B23"
# outlines.json was read once with outFields=OBJECTID,CODE and nothing else from this layer: the houses on the sea side, within 50 m of the road.
OUTLINES = "https://services.arcgis.com/RmCCgQtiZLDCtblq/arcgis/rest/services/Countywide_Building_Outlines/FeatureServer/1"


def main(work, engine):
    work, engine = Path(work).resolve(), Path(engine).resolve()
    work.mkdir(parents=True, exist_ok=True)
    sys.path.insert(0, str(engine))
    road = HERE.parent / "malibu_highway/plan.json"
    way = json.loads(road.read_text())["line"]
    line = LineString(way)
    if not (work / "sea.npz").exists():
        from tools.measuring import lidar
        f = json.loads((HERE.parent / "malibu_beach/photo.json").read_text())["frame"]
        lon = lambda x: f["at"][0] + (x - f["is"][0]) / f["metres"][0]
        lat = lambda z: f["at"][1] - (z - f["is"][1]) / f["metres"][1]
        boxes = []
        for i in range(int(line.length // 100) + 1):
            x0, z0, x1, z1 = substring(line, i * 100, min(line.length, (i + 1) * 100)).buffer(70).bounds
            boxes.append((lon(x0), lat(z1), lon(x1), lat(z0)))
        got = lidar.fetch(LASER, boxes)
        x = f["is"][0] + (got["lon"] - f["at"][0]) * f["metres"][0]
        z = f["is"][1] - (got["lat"] - f["at"][1]) * f["metres"][1]
        sea = shapely.buffer(line, -66, single_sided=True).union(line.buffer(6))
        shapely.prepare(sea)
        keep = shapely.contains_xy(sea, x, z)
        np.savez(work / "sea.npz", x=x[keep], z=z[keep], y=got["z"][keep].astype("f4"), kind=got["kind"][keep].astype("u1"), nth=got["nth"][keep].astype("u1"))
    plan = json.loads((HERE / "survey.json").read_text())
    (work / "mass.json").write_text(json.dumps({**plan, "points": "sea.npz", "outlines": json.loads((HERE / "outlines.json").read_text()), "line": way}))
    run = lambda *args: subprocess.run([sys.executable, "-m", *map(str, args)], cwd=engine, check=True)
    run("tools.houses.massing", work / "mass.json", work / "houses.json", "--sheets", work / "sheets")
    # Dry asphalt and the white lines of the same photograph set these two.
    run("tools.houses.tones", road, work / "houses.json", "--lift", 0.04, "--gain", 0.7)
    run("tools.houses.dress", work / "houses.json", HERE / "style.json", HERE)
    (HERE / "houses.json").write_bytes((work / "houses.json").read_bytes())


if __name__ == "__main__":
    if len(sys.argv) != 3: raise SystemExit(__doc__)
    main(*sys.argv[1:])
