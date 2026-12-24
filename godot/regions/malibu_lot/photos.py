"""Cuts the car park out of the aerial photographs of all years that Microsoft's Planetary Computer keeps of it (NAIP, USDA, public domain).

    python3 godot/regions/malibu_lot/photos.py FOLDER        then: python3 -m tools.streets.lot tone plan.json tone.png FOLDER/*.tif
"""
import json
import sys
import urllib.request
from pathlib import Path

import rasterio
from rasterio.warp import transform_bounds
from rasterio.windows import from_bounds

API = "https://planetarycomputer.microsoft.com/api/"
BOX = (-118.6770, 34.0365, -118.6735, 34.0390)


def ask(url, body=None):
    with urllib.request.urlopen(urllib.request.Request(url, body, {"Content-Type": "application/json", "User-Agent": "car-park/1.0"}), timeout=40) as answer:
        return json.loads(answer.read())


out = Path(sys.argv[1])
out.mkdir(parents=True, exist_ok=True)
found = ask(API + "stac/v1/search", json.dumps({"collections": ["naip"], "bbox": BOX, "limit": 50}).encode())["features"]
token = ask(API + "sas/v1/token/naip")["token"]
for item in sorted(found, key=lambda item: item["properties"]["datetime"])[-4:]:
    with rasterio.Env(GDAL_DISABLE_READDIR_ON_OPEN="EMPTY_DIR"), rasterio.open(f"/vsicurl/{item['assets']['image']['href']}?{token}") as photo:
        window = from_bounds(*transform_bounds("EPSG:4326", photo.crs, *BOX), photo.transform).round_offsets().round_lengths()
        name = out / (item["properties"]["datetime"][:10] + ".tif")
        with rasterio.open(name, "w", driver="GTiff", width=window.width, height=window.height, count=3, dtype="uint8", crs=photo.crs, transform=photo.window_transform(window), compress="deflate") as cut:
            cut.write(photo.read([1, 2, 3], window=window))
        print(name, item["id"], photo.res)
