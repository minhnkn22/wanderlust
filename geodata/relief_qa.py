"""Compare in-between ground samples in the old and new grids to 3DEP."""

import json, base64, zlib
from pathlib import Path
import numpy as np
from scipy.ndimage import map_coordinates
import sys
from relief import pixels, source

cache = Path(sys.argv[1] if len(sys.argv) > 1 else "relief-cache")
name = sys.argv[2] if len(sys.argv) > 2 else "relief"
config = json.loads(Path(f"../src/builder/{name}.json").read_text())
base = json.loads(Path("../src/data/highland.json").read_text())
local = json.loads(Path(f"../src/data/{name}.json").read_text())


def prior(X, Z):
    step = base["step"]

    def corner(dx, dz):
        i, j = np.floor(X / step).astype(int) + dx, np.floor(Z / step).astype(int) + dz
        return np.array(
            [
                base["tiles"][f"{u//16}:{v//16}"][(v % 16) * 16 + u % 16] >> 1
                for u, v in zip(i, j)
            ]
        )

    u, v = (X / step) % 1, (Z / step) % 1
    return (corner(0, 0) * (1 - u) + corner(1, 0) * u) * (1 - v) + (
        corner(0, 1) * (1 - u) + corner(1, 1) * u
    ) * v


for site in local["sites"]:
    region = next(
        x
        for x in config.get("sources", [config])
        if any(k["id"] == site["id"] for k in x["sites"])
    )
    mapping, dem, x0, y0 = source(
        region, cache / region["sites"][0]["id"] if "sources" in config else cache
    )
    cols, rows = site["cells"]
    l, t, r, b = site["detail"]
    # Interior of the refined area only. Half-width offsets avoid mesh vertices.
    px, pz = [
        a.ravel()
        for a in np.meshgrid(
            np.arange(max(l * 64, 16), min(r * 64, cols * 64 - 16), 2) + 0.5,
            np.arange(max(t * 64, 16), min(b * 64, rows * 64 - 16), 2) + 0.5,
        )
    ]
    X, Z = site["origin"][0] + px * 2.5, site["origin"][1] + pz * 2.5
    u, v = pixels(X, Z, 16)
    span = 256 * 2**16
    lon = ((u + 0.5) / span) * 360 - 180
    lat = np.degrees(np.arctan(np.sinh(np.pi * (1 - 2 * (v + 0.5) / span))))
    a, b = mapping.transform(lon, lat)
    truth = map_coordinates(dem, [y0 - b - 0.5, a - x0 - 0.5], order=1)
    use = truth > 1
    buf = zlib.decompress(base64.b64decode(site["heights"]))
    heights = (
        np.frombuffer(buf, dtype="<i2")
        .reshape(rows * 64 + 1, cols * 64 + 1)
        .cumsum(axis=1)
        / 8
    )
    i, j = px.astype(int), pz.astype(int)
    # The visible mesh and foot contact share this diagonal.
    now = 0.5 * (heights[j + 1, i] + heights[j, i + 1])
    print(site["id"], int(use.sum()), "sample points above 1 m")
    models = [("fine", now)]
    if name == "relief":
        models.insert(0, ("prior", prior(X, Z)))
    for label, sample in models:
        e = np.abs((sample - truth)[use])
        print(
            label,
            "mean, median and p95 absolute error in metres",
            np.round([e.mean(), *np.percentile(e, [50, 95])], 3),
        )
