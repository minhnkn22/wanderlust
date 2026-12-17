"""Rebuild the continuous road survey from public elevation and orthophotos."""

import math, json, subprocess, zlib, concurrent.futures as futures
from pathlib import Path
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter1d
from alignment import cfg, dist, line, corridor, centers, xy, pixels


def path(t):
    i, j, z = t
    if z == 13:
        return (
            f"air-{z}-{i}-{j}.jpg",
            f"https://basemap.nationalmap.gov/arcgis/rest/services/USGSImageryOnly/MapServer/tile/{z}/{j}/{i}",
        )
    return (
        f"{z}-{i}-{j}.png",
        f"https://s3.amazonaws.com/elevation-tiles-prod/terrarium/{z}/{i}/{j}.png",
    )


def fetch(t):
    f, uri = path(t)
    if Path(f).exists():
        return
    if subprocess.run(
        ["curl", "-fsL", "--max-time", "24", "--retry", "1", uri, "-o", f]
    ).returncode:
        print("missing", f, flush=True)


dem = corridor(12, 1.24)
air = corridor(13, 0.407)
print("tiles", len(dem), len(air), line.length, flush=True)
with futures.ThreadPoolExecutor(max_workers=8) as pool:
    list(pool.map(fetch, dem + air))
out = Path("../src/assets")


# Bilinear across tile boundaries, including tile edges at negative longitudes.
def raster(tiles):
    u0 = min(t[0] for t in tiles)
    v0 = min(t[1] for t in tiles)
    index = np.full(
        (max(t[1] for t in tiles) - v0 + 1, max(t[0] for t in tiles) - u0 + 1), -1
    )
    data = []
    for k, t in enumerate(tiles):
        index[t[1] - v0, t[0] - u0] = k
        im = np.asarray(Image.open(path(t)[0]).convert("RGB"))
        if t[2] == 12:
            im = (
                im[:, :, 0].astype(np.float32) * 256
                + im[:, :, 1]
                + im[:, :, 2] / 256
                - 32768
            )
        data.append(im)
    data = np.stack(data)

    def read(x, y):
        idx = index[y // 256 - v0, x // 256 - u0]
        assert idx.min() >= 0
        return data[idx, y % 256, x % 256]

    def sample(u, v):
        i = np.floor(u).astype(int)
        j = np.floor(v).astype(int)

        def blend(a, b, t):
            if a.ndim > t.ndim:
                t = t[..., None]
            return a * (1 - t) + b * t

        return blend(
            blend(read(i, j), read(i + 1, j), u - i),
            blend(read(i, j + 1), read(i + 1, j + 1), u - i),
            v - j,
        )

    return sample, read


elev, ray = raster(dem)
photo, _ = raster(air)
size = 640
x, z = centers(100)
cells = sorted(
    set(
        (a, b)
        for u, v in zip(x, z)
        for a in range(math.floor((u - 690) / size), math.floor((u + 690) / size) + 1)
        for b in range(math.floor((v - 690) / size), math.floor((v + 690) / size) + 1)
    )
)
print("cells", len(cells), flush=True)
columns = math.ceil(math.sqrt(len(cells)))
n = 20
atlas = np.zeros(
    (math.ceil(len(cells) / columns) * (n + 1), columns * (n + 1), 3), np.uint8
)
heights = []
for k in range(0, len(cells), 96):
    a, b = np.array(cells[k : k + 96]).T
    dx = np.arange(n + 1) * size / n
    u, v = pixels(
        size * a[:, None, None] + dx, size * b[:, None, None] + dx[:, None], 12
    )
    h = elev(u, v)
    heights.append(np.rint(h[:, :n, :n]).astype("<i2"))
    for j, image in enumerate(photo(u * 2 + 0.5, v * 2 + 0.5)):
        r = (k + j) // columns * (n + 1)
        c = (k + j) % columns * (n + 1)
        atlas[r : r + n + 1, c : c + n + 1] = image
Image.fromarray(atlas).save(out / "coastal.webp", quality=87)
# Run colour.py after the base survey to restore full resolution.
# Delta encode across each scanline.
h = np.concatenate(heights)
(out / "coastal.bin").write_bytes(
    zlib.compress(np.diff(h, axis=2, prepend=np.zeros_like(h[:, :, :1])).tobytes(), 9)
)
spacing = 40
u, v = pixels(*centers(spacing), 12)
deck = np.maximum(3, gaussian_filter1d(elev(u, v), 2))
for seq in [deck, deck[::-1]]:
    for k in range(1, len(seq)):
        seq[k] = min(seq[k], seq[k - 1] + 0.085 * spacing)
deck = gaussian_filter1d(deck, 1.2)
# Bearing from +Z towards +X. Texture pixel centres, four depth bands.
stride = 200
count = 320
angle = ((np.arange(count) + 0.5) / count - 0.5) * np.pi * 2
roadX, roadZ = centers(stride)
u, v = pixels(roadX, roadZ, 12)
scale = 2**20 / (40075017 * np.cos(np.radians(cfg["tie"][1] - roadZ / 110980)))
sky = np.zeros((len(u), count, 4), np.uint8)
eye = np.interp(np.arange(len(u)) * stride, np.arange(len(deck)) * spacing, deck) + 2.8
for j, (a, b, step) in enumerate(
    [(460, 940, 32), (940, 1840, 45), (1840, 3560, 65), (3560, 7900, 95)]
):
    for k in range(0, len(u), 48):
        sub = slice(k, k + 48)
        top = np.zeros((len(u[sub]), count))
        for distance in range(a, b, step):
            r = scale[sub, None] * distance
            x = np.rint(u[sub, None] + r * np.sin(angle)).astype(int)
            y = np.rint(v[sub, None] + r * np.cos(angle)).astype(int)
            top = np.maximum(top, (ray(x, y) - eye[sub, None]) / distance)
        sky[sub, :, j] = np.minimum(255, np.rint(np.arctan(top) * 385))
(out / "distance.bin").write_bytes(zlib.compress(sky.tobytes(), 9))
meta = dict(
    version=1,
    length=round(line.length),
    size=size,
    n=n,
    cells=cells,
    columns=columns,
    spacing=spacing,
    profile=np.rint(deck * 2).astype(int).tolist(),
    stride=stride,
    angles=count,
    rows=len(u),
)
Path("../src/data/coastal.json").write_text(json.dumps(meta, separators=(",", ":")))
# Independent mile log for reference comparisons and finding suspect sectors.
with Path("../lab/mileposts.csv").open("w") as f:
    print(
        "mile,station_m,latitude,longitude,road_estimate_m,highest_in_8km_deg", file=f
    )
    for mile, s in enumerate(np.arange(0, line.length, 1609.344)):
        lat = np.interp(s, dist, xy[:, 3])
        lng = np.interp(s, dist, xy[:, 2])
        print(
            mile,
            round(s),
            round(lat, 6),
            round(lng, 6),
            round(deck[round(s / spacing)], 1),
            round(math.degrees(sky[round(s / stride)].max() / 385), 1),
            sep=",",
            file=f,
        )
print("done", sky.shape, h.shape, flush=True)
