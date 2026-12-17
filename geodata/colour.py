"""Use the full ~15 m source resolution of the cached USGS orthophotos.
Run after miles.py. Pixel centres at both boundaries make tiles continuous.
Generate independent north-up witness crops for the lab at each whole mile.
"""

from alignment import pixels, xy, dist, line, corridor
import json, math
from pathlib import Path
import numpy as np
from PIL import Image

meta = Path("../src/data/coastal.json")
data = json.loads(meta.read_text())
n = data["n"] * 2
size = data["size"]
columns = data["columns"]
cells = data["cells"]
dx = np.arange(n + 1) * size / n
atlas = np.zeros(
    (math.ceil(len(cells) / columns) * (n + 1), columns * (n + 1), 3), np.uint8
)
tiles = {}
for x, y, z in corridor(13, 0.407):
    tiles[x * 8192 + y] = np.asarray(Image.open(f"air-{z}-{x}-{y}.jpg").convert("RGB"))
keys = np.array(sorted(tiles))
stack = np.stack([tiles[k] for k in keys])


def read(x, y):
    t = x // 256 * 8192 + y // 256
    k = np.searchsorted(keys, t)
    assert (keys[k] == t).all()
    return stack[k, y % 256, x % 256]


def image(x, z):
    u, v = pixels(x, z, 13)
    i, j = np.floor(u).astype(int), np.floor(v).astype(int)
    a, b = (u - i)[..., None], (v - j)[..., None]
    return (read(i, j) * (1 - a) + read(i + 1, j) * a) * (1 - b) + (
        read(i, j + 1) * (1 - a) + read(i + 1, j + 1) * a
    ) * b


for k in range(0, len(cells), 64):
    a, b = np.array(cells[k : k + 64]).T
    for j, img in enumerate(
        image(size * a[:, None, None] + dx, size * b[:, None, None] + dx[:, None])
    ):
        r = (k + j) // columns * (n + 1)
        c = (k + j) % columns * (n + 1)
        atlas[r : r + n + 1, c : c + n + 1] = img
Image.fromarray(atlas).save("../src/assets/coastal.webp", quality=85)
data["colourSamples"] = n
meta.write_text(json.dumps(data, separators=(",", ":")))
miles = np.arange(0, line.length, 1609.344)
width = 112
sheet = np.zeros((math.ceil(len(miles) / 20) * width, 20 * width, 3), np.uint8)
offset = (np.arange(width) + 0.5 - width / 2) * 16
for i, s in enumerate(miles):
    r, c = i // 20 * width, i % 20 * width
    x, z = (np.interp(s, dist, xy[:, j]) for j in [0, 1])
    sheet[r : r + width, c : c + width] = image(x + offset, z + offset[:, None])
Image.fromarray(sheet).save("../lab/miles/aerial.webp", quality=85)
