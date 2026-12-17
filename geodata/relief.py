"""Reproject USGS bare-earth LiDAR into the existing highway frame.

Run in geodata. Requires gdal_translate with /vsicurl/, pyproj and the
corridor dependencies. An optional first argument is a local cache directory.
"""

from pathlib import Path
import base64
import hashlib
import json
import subprocess
import sys
import zlib

import numpy as np
from PIL import Image
from pyproj import Transformer
from scipy.ndimage import map_coordinates, gaussian_filter
from alignment import pixels


def source(config, cache):
    cache.mkdir(parents=True, exist_ok=True)
    raster = cache / "ground.tif"
    if not raster.exists():
        subprocess.run(
            [
                "gdal_translate",
                "--config",
                "GDAL_DISABLE_READDIR_ON_OPEN",
                "EMPTY_DIR",
                "-projwin",
                *map(str, config["window"]),
                "-co",
                "COMPRESS=LZW",
                "-co",
                "PREDICTOR=3",
                "/vsicurl/" + config["source"],
                raster,
            ],
            check=True,
        )
    info = json.loads(subprocess.check_output(["gdalinfo", "-json", raster]))
    x0, dx, rx, y0, rz, dy = info["geoTransform"]
    assert dx == 1 and dy == -1 and rx == rz == 0
    epsg = info["stac"]["proj:epsg"]
    mapping = Transformer.from_crs(4326, epsg, always_xy=True)

    # The LiDAR can contain multiple hydro-flattened water surfaces. Match the still-water
    # level to the game's datum and lower only water and offshore no-return cells.
    dem = np.asarray(Image.open(raster)).astype("f") - config["datum"]
    sea = dem < 0.007
    for level in config["waterLevels"]:
        sea |= np.abs(dem + config["datum"] - level) < 0.0001
    dem[sea] = -4.0
    assert np.all(np.isfinite(dem))
    print("DEM", epsg, hashlib.sha256(dem.astype("<f").tobytes()).hexdigest())

    return mapping, dem, x0, y0


def compress(a):
    return base64.b64encode(zlib.compress(a.tobytes(), 9)).decode()


def aerial(u, v, cache, ortho):
    # Deliberately store only coarse luminance and green dominance, not the
    # image, shadows, cars or buildings. Classify rock/soil separately in GLSL.
    out = np.zeros((*u.shape, 3), float)
    i = (np.rint(u) // 256).astype(int)
    j = (np.rint(v) // 256).astype(int)
    for x, y in sorted(set(zip(i.ravel(), j.ravel()))):
        name = cache / f"16-{x}-{y}.jpg"
        if not name.exists():
            subprocess.run(
                [
                    "curl",
                    "--max-time",
                    "30",
                    "--retry",
                    "2",
                    "-fsSL",
                    ortho.format(x=x, y=y),
                    "-o",
                    name,
                ],
                check=True,
            )
        image = np.asarray(Image.open(name).convert("RGB"))
        mask = (i == x) & (j == y)
        out[mask] = image[
            np.rint(v[mask]).astype(int) % 256, np.rint(u[mask]).astype(int) % 256
        ]
    r, g, b = gaussian_filter(out, (0.46, 0.46, 0)).transpose(2, 0, 1)
    green = np.clip((g - 0.55 * r - 0.45 * b + 1.0) / 33.0, 0, 1)
    luminance = np.clip((0.32 * r + 0.54 * g + 0.14 * b - 28.0) / 174.0, 0, 1)
    return (np.rint(luminance * 31.0) * 8 + np.rint(green * 7.0)).astype("u1")


def sample(site, grid, cache, ortho):
    mapping, dem, x0, y0 = grid
    ox, oz = site["origin"]
    cols, rows = site["cells"]
    x, z = np.meshgrid(
        ox + np.arange(cols * 64 + 1) * 2.5, oz + np.arange(rows * 64 + 1) * 2.5
    )
    u, v = pixels(x, z, 16)
    span = 256 * 2**16
    lon = ((u + 0.5) / span) * 360 - 180
    lat = np.degrees(np.arctan(np.sinh(np.pi * (1 - 2 * (v + 0.5) / span))))
    a, b = mapping.transform(lon, lat)
    m, n = a - x0 - 0.5, y0 - b - 0.5
    assert min(m.min(), n.min(), dem.shape[1] - m.max(), dem.shape[0] - n.max()) > 2
    bed = map_coordinates(dem, [n, m], order=1)
    assert bed.min() >= -4.01 and bed.max() < 4000
    data = np.rint(bed * 8).astype("<i2")
    data[:, 1:] -= data[:, :-1]
    tone = aerial(u, v, cache, ortho)
    print(site["id"], "sample count", data.size, "elevation", bed.min(), bed.max())
    return dict(**site, heights=compress(data), tone=compress(tone))


def bake(pack, cache):
    config = json.loads(Path(f"../src/builder/{pack}.json").read_text())
    assert config["version"] == 1
    sites = []
    for region in config.get("sources", [config]):
        local = cache / region["sites"][0]["id"] if "sources" in config else cache
        grid = source(region, local)
        sites.extend(sample(q, grid, local, config["ortho"]) for q in region["sites"])
    body = dict(version=1, corridor=config["corridor"], sites=sites)
    Path(f"../src/data/{pack}.json").write_text(
        json.dumps(body, separators=(",", ":")) + "\n"
    )


if __name__ == "__main__":
    bake(
        sys.argv[2] if len(sys.argv) > 2 else "relief",
        Path(sys.argv[1] if len(sys.argv) > 1 else "relief-cache"),
    )
