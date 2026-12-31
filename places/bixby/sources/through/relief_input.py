"""Save metric patches from National Map elevation and the existing imagery cache.

Usage: python3 sources/through/relief_input.py DEM_CACHE ORTHO_CACHE [--fetch].
The ordinary road build reads only the compact, versioned local grids.
"""

import argparse
import hashlib
import io
import json
from pathlib import Path
import sys
from urllib.parse import parse_qs, urlsplit
from urllib.request import urlopen
import zlib

import numpy as np
from PIL import Image
from scipy.ndimage import map_coordinates

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1] / "atum"))
from tools.landscape import profile  # noqa: E402


def sha(buf):
    return hashlib.sha256(buf).hexdigest()


def source(file, url, expected, fetch):
    if not file.exists() and fetch:
        with urlopen(url, timeout=110) as response:
            data = response.read()
        if sha(data) != expected:
            raise ValueError(
                f"New raster for {file.name}. Check the source before replacing it."
            )
        file.parent.mkdir(exist_ok=True, parents=True)
        file.write_bytes(data)
    data = file.read_bytes()
    if sha(data) != expected:
        raise ValueError("Unrecognised raster " + str(file))
    return data


def raster(site, photo, cache, images, fetch):
    # Rasterio is already used by the Atum survey tools. No GIS package is
    # required to re-bake the highway from the stored samples.
    from rasterio.io import MemoryFile

    height = source(
        cache / (site["id"] + "-3dep.tif"), site["dem_url"], site["dem_sha256"], fetch
    )
    colour = source(
        images / (sha(photo["url"].encode()) + ".jpg"),
        photo["url"],
        photo["sha256"],
        fetch,
    )
    centre = np.array(site["centre"])
    scale = np.array(profile._axes(centre[1])) * [1, -1]
    spacing = site["grid_m"]
    nx, nz = np.ceil(np.array(site["radius_m"]) / (2 * spacing)).astype(int) * 2
    z, x = np.mgrid[-nz : nz + 1, -nx : nx + 1]
    lon, lat = centre[:, None, None] + np.stack([x, z]) * spacing / scale[:, None, None]
    # ArcGIS can extend the requested box to preserve its pixel aspect.
    # Honour the transform of the delivered GeoTIFF, including the half pixel.
    with MemoryFile(height) as mem, mem.open() as grid:
        if grid.crs.to_epsg() != 4326 or grid.count != 1 or grid.dtypes[0] != "float32":
            raise ValueError("Expected one geographic floating-point elevation grid")
        step = grid.transform
        if step.b or step.d or step.a <= 0 or step.e >= 0:
            raise ValueError("Grid must be north up")
        uv = [(lat - step.f) / step.e - 0.5, (lon - step.c) / step.a - 0.5]
        dem = map_coordinates(grid.read(1), uv, order=1, cval=np.nan)
        if not np.all(np.isfinite(dem) & (dem > -50) & (dem < 2000)):
            raise ValueError(("Invalid elevation or crop beyond the map", site["id"]))
    # Decimetres are sufficient for ground and a smoothed road deck. Use
    # horizontal differences for storage. New samples can be added by site.
    heights = np.rint((dem.astype(float) - site["water_m"]) * 10).astype("<i2")
    delta = np.diff(heights, axis=1, prepend=np.zeros((len(heights), 1), dtype="<i2"))
    box = parse_qs(urlsplit(photo["url"]).query)["bbox"][0]
    left, bottom, right, top = map(float, box.split(","))
    image = Image.open(io.BytesIO(colour)).convert("RGB")
    v = (lat[::2, ::2] - top) * image.height / (bottom - top) - 0.5
    u = (lon[::2, ::2] - left) * image.width / (right - left) - 0.5
    if (
        u.min() < 0
        or v.min() < 0
        or u.max() > image.width - 1
        or v.max() > image.height - 1
    ):
        raise ValueError("Imagery does not cover this site")
    rgb = np.stack(
        [
            map_coordinates(p, [v, u], order=1)
            for p in np.asarray(image).transpose(2, 0, 1)
        ],
        axis=2,
    )
    return zlib.compress(delta.tobytes() + rgb.tobytes(), 9), list(heights.shape)


def build(cache, images, dest, fetch=False):
    facts = json.loads((HERE / "relief/record.json").read_text())
    photos = json.loads((HERE / "imagery.json").read_text())["sheets"]
    dest.mkdir(exist_ok=True, parents=True)
    for row in facts["sites"]:
        b, shape = raster(row, photos[row["sheet"]], cache, images, fetch)
        print(row["id"], shape, len(b), flush=True)
        row.update(shape=shape, file=row["id"] + ".bin", sha256=sha(b))
        (dest / row["file"]).write_bytes(b)
    (dest / "record.json").write_text(json.dumps(facts, indent=1) + "\n")


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("cache", type=Path)
    cli.add_argument("images", type=Path)
    cli.add_argument("--out", type=Path, default=HERE / "relief")
    cli.add_argument("--fetch", action="store_true")
    a = cli.parse_args()
    build(a.cache, a.images, a.out, a.fetch)
