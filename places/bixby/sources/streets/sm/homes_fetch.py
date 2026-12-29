"""What homes.py measures from, both public domain and without an account: the laser's points beside a part of the way, and three years of aerial photographs with infrared.

    python3 homes_fetch.py ATUM WORK 0 420 75        # from 0 to 420 m of the way, 75 m to both sides: the first slice: WORK/homes_points.npz and WORK/homes_photo.npz. Half a minute
    python3 homes_fetch.py ATUM WORK 2560 3420 75 3365 105     # and from 3365 m to the end 105 m, for what one sees there over a hedge

The way is tests/streets_route.json, a place every five metres. Only boxes of coordinates are asked for.
"""
import json
import sys
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import numpy as np
import rasterio
import shapely
from rasterio.vrt import WarpedVRT
from rasterio.warp import Resampling

HERE, ATUM, WORK = Path(__file__).resolve().parent, Path(sys.argv[1]).resolve(), Path(sys.argv[2])
START, END, FAR = map(float, sys.argv[3:6])
sys.path.insert(0, str(ATUM))
from tools.measuring import lidar                           # noqa: E402
from tools.streets.town import Plane                        # noqa: E402

SURVEY = "https://s3-us-west-2.amazonaws.com/usgs-lidar-public/CA_LosAngeles_1_B23"      # USGS 3DEP, 2023, 17 points a square metre here
SHEETS = {"2020": "m_3411861_sw_11_060_20200515", "2022": "m_3411861_sw_11_060_20220511", "2024": "m_3411861_sw_11_060_20240506"}      # NAIP, 0.6 m
STEP = 0.3
town = json.loads((HERE / "../../../game/data/story/sm/town.json").read_text())
plane = Plane(town["latitude"], town["longitude"])
degrees = lambda x, z: (town["longitude"] + x / plane.east, town["latitude"] - z / plane.north)
way = np.array(json.loads((HERE / "../../../tests/streets_route.json").read_text())["at"]).reshape(-1, 2)
zone = shapely.LineString(way[int(START // 5):int(END // 5) + 1]).buffer(FAR)
if len(sys.argv) > 7: zone = zone.union(shapely.LineString(way[int(float(sys.argv[6]) // 5):int(END // 5) + 1]).buffer(float(sys.argv[7])))

boxes = []
x0, z0, x1, z1 = zone.bounds
for i in range(int(x0 // 64), int(x1 // 64) + 1):
    for j in range(int(z0 // 64), int(z1 // 64) + 1):
        if not shapely.box(i * 64, j * 64, i * 64 + 64, j * 64 + 64).intersects(zone): continue
        (west, north), (east, south) = degrees(i * 64, j * 64), degrees(i * 64 + 64, j * 64 + 64)
        boxes.append((west, south, east, north))
g = lidar.fetch(SURVEY, boxes)
x, z = ((g["lon"] - town["longitude"]) * plane.east).astype("f4"), ((town["latitude"] - g["lat"]) * plane.north).astype("f4")
k = shapely.contains_xy(zone, x, z)
np.savez_compressed(WORK / "homes_points.npz", x=x[k], z=z[k], y=g["z"][k].astype("f4"), kind=g["kind"][k].astype("u1"), nth=g["nth"][k].astype("u1"), light=g["light"][k].astype("u2"))
print(k.sum(), "points")

x0, z0, x1, z1 = np.floor(x0 / 64) * 64, np.floor(z0 / 64) * 64, np.ceil(x1 / 64) * 64, np.ceil(z1 / 64) * 64
wide, deep = round((x1 - x0) / STEP), round((z1 - z0) / STEP)
(west, north), (east, south) = degrees(x0, z0), degrees(x1, z1)
token = json.load(urllib.request.urlopen("https://planetarycomputer.microsoft.com/api/sas/v1/token/naip", timeout=30))["token"]


def photograph(year):
    with rasterio.Env(GDAL_DISABLE_READDIR_ON_OPEN="TRUE", GDAL_HTTP_USERAGENT="generic-client/1.0", GDAL_HTTP_MAX_RETRY=3):
        with rasterio.open(f"/vsicurl/https://naipeuwest.blob.core.windows.net/naip/v002/ca/{year}/ca_060cm_{year}/34118/{SHEETS[year]}.tif?" + token) as sheet:
            with WarpedVRT(sheet, crs="EPSG:4326", transform=rasterio.transform.from_bounds(west, south, east, north, wide, deep), width=wide, height=deep, resampling=Resampling.cubic) as view: return view.read()


with ThreadPoolExecutor(3) as pool: seen = list(pool.map(photograph, SHEETS))
np.savez_compressed(WORK / "homes_photo.npz", at=[x0, z0], step=STEP, **{"y" + y: a for y, a in zip(SHEETS, seen)})
print(len(seen), "photographs of", wide, "x", deep)
