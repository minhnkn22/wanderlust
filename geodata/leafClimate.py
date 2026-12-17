"""Vegetation tint field from the USGS orthophoto atlas, 64 m blocks.
Uses brightness and relative green channel as art controls only.
"""

import json, zlib
from pathlib import Path
from PIL import Image
import numpy as np

base = Path("../src")
data = json.loads((base / "data/coastal.json").read_text())
pixels = np.asarray(Image.open(base / "assets/coastal.webp"))
n = data["colourSamples"]
cols = data["columns"]
assert n % 10 == 0
stride = n // 10
tiles = []
for i in range(len(data["cells"])):
    x, z = i % cols * (n + 1), i // cols * (n + 1)
    rgb = (
        pixels[z : z + n, x : x + n]
        .reshape(10, stride, 10, stride, 3)
        .mean(axis=(1, 3))
    )
    r, g, b = rgb.transpose((2, 0, 1))
    # Damp, shaded sites retain cooler hues. Bright, warm patches select dry grass.
    green = np.clip(np.rint(3 + (g - r) * 0.13 + (106 - g) * 0.045), 0, 7)
    lit = np.clip(np.rint((g - 38) / 33), 0, 5)
    tiles.append((green + 8 * lit).astype(np.uint8))
blob = zlib.compress(np.array(tiles).tobytes(), 9)
(base / "assets/leafClimate.bin").write_bytes(blob)
print(len(tiles), len(blob))
