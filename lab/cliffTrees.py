"""Estimate stands visible in USGS aerial tiles around three park edges.

Use existing geodata requirements and run python lab/cliffTrees.py from root.
Imagery stays out of the game. Store in the same east/south metres as the street.
"""

import io
import json
import random
from pathlib import Path
import urllib.request

import numpy as np
from PIL import Image, ImageDraw

out = Path("src/builder/cliffTrees.json")
scale = 4 * 0.477148585
origin = (1536 + 233 / 4, -345 / 4)
basemap = "https://basemap.nationalmap.gov/arcgis/rest/services/USGSImageryOnly/MapServer/tile/16/"
# Pixels from the upper left of tile 10546, 25516. Keep several metres clear
# of houses and leave the beach, parking and surrounding streets unmasked.
parks = {
    "lighthouse": [
        (1705, 790),
        (2048, 740),
        (2035, 785),
        (1990, 896),
        (1902, 872),
        (1856, 879),
        (1763, 898),
        (1712, 886),
    ],
    "bridges": [
        (490, 769),
        (649, 740),
        (679, 889),
        (615, 1030),
        (579, 1024),
        (580, 983),
        (492, 968),
    ],
    "verge": [
        (1338, 821),
        (1264, 863),
        (1227, 924),
        (1140, 963),
        (1126, 975),
        (1149, 990),
        (1238, 948),
        (1285, 859),
    ],
}
# Occasional isolated strips between sea and pavement. Inferred from visible
# clusters so these stay sparse and do not form a hedge on the walking path.
individuals = [
    (1776, 906),
    (1800, 906),
    (1816, 901),
    (1827, 898),
    (1152, 982),
    (1173, 969),
    (1228, 937),
    (1118, 989),
    (2041, 830),
]
cache = Path("../scratch/cliffTreesQA")


# Optional offline re-bake from cached orthophotos.
def image(u, v, offset=(10546, 25516), cache=cache):
    key = f"{offset[1] + v}-{offset[0] + u}.jpg"
    if (cache / key).exists():
        return Image.open(cache / key)
    with urllib.request.urlopen(
        basemap + key[:-4].replace("-", "/"), timeout=30
    ) as data:
        raw = data.read()
    if cache.exists():
        (cache / key).write_bytes(raw)
    return Image.open(io.BytesIO(raw))


def plants(region, points):
    sample = Image.new("L", (2304, 1280))
    ImageDraw.Draw(sample).polygon(points, fill=1)
    photo = Image.new("RGB", sample.size)
    x0, y0, x1, y1 = sample.getbbox()
    for i in range(x0 // 256, (x1 - 1) // 256 + 1):
        for j in range(y0 // 256, (y1 - 1) // 256 + 1):
            photo.paste(image(i, j), (i * 256, j * 256))
    return canopy(photo, sample, region)


def canopy(photo, sample, region, threshold=7, spacing=6):
    r, g, b = np.array(photo, dtype=np.int16).transpose((2, 0, 1))
    # Approximate dark green canopy. Bright grass and deep shade do not
    # qualify as grove centres. Reject lone pixels in a five pixel window.
    dark = (g >= 33) & (g < 88) & (g > r + 4) & (b + 5 < g) & (r < 79)
    mass = sum(
        np.roll(dark, (i, j), (0, 1)) for i in range(-2, 3) for j in range(-2, 3)
    )
    y, x = np.where(dark & (mass >= threshold) & np.asarray(sample))
    rand = random.Random(region)
    prob = sorted(
        ((int(mass[v, u]) + rand.uniform(-3, 3), int(u), int(v)) for u, v in zip(x, y)),
        reverse=True,
    )
    cells = {}
    kept = []
    for _, u, v in prob:
        i, j = u // spacing, v // spacing
        if all(
            (u - a) ** 2 + (v - b) ** 2 >= spacing * spacing
            for c in range(i - 1, i + 2)
            for d in range(j - 1, j + 2)
            for a, b in cells.get((c, d), [])
        ):
            cells.setdefault((i, j), []).append((u, v))
            kept.append((u, v))
    return kept


if __name__ == "__main__":
    positions = individuals + sum(
        [plants(name, path) for name, path in parks.items()], []
    )
    trees = [
        [
            round((u + 0.5 - origin[0]) * scale, 1),
            round((v + 0.5 - origin[1]) * scale, 1),
        ]
        for u, v in sorted(set(positions))
    ]
    out.write_text(
        json.dumps(
            dict(
                version=1, id="west-cliff", wind=[0.95, -0.312], seed=3067, roots=trees
            ),
            separators=(",", ":"),
        )
        + "\n"
    )
    print(len(trees), "candidates")
