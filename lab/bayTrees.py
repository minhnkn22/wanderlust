"""Regenerate the Monterey tree pack. Run from project root with geodata requirements."""

import concurrent.futures
import json
import os
from pathlib import Path
import shapely as sh
from PIL import Image, ImageDraw
from cliffTrees import image, canopy

root = Path("src/builder")
pack = json.loads((root / "bayRoad.json").read_text())
homes = json.loads((root / "bayHouses.json").read_text())
frame = json.loads((root / "bayFrame.json").read_text())
assert frame["rotation"] == 0
scale = 4 * frame["metresPerUnit"]
offset = (10569, 25590)
origin = tuple(
    256 * (i * 4 - z) + q / 4 for i, z, q in zip(frame["tile"], offset, frame["origin"])
)


def px(p):
    return tuple(x / scale + u for x, u in zip(p, origin))


def world(p):
    return tuple(round((x + 0.5 - u) * scale, 1) for x, u in zip(p, origin))


cache = Path(os.environ.get("AERIAL_CACHE", "../scratch/bayTrees"))
cache.mkdir(parents=True, exist_ok=True)
photo = Image.new("RGB", (2816, 4096))
way = sh.LineString([px(p) for p in pack["road"]])
trunkMask = Image.new("L", photo.size)
mask = ImageDraw.Draw(trunkMask)
mask.line(list(way.coords), 1, width=95, joint="curve")
# The field between Lighthouse Avenue and Ocean View Boulevard is wider than
# the verge. Include the slanted avenue of wind-pruned cypress on the links.
mask.polygon(
    [(200, 485), (286, 300), (500, 300), (551, 503), (420, 586), (320, 565)], 1
)
# Town and pier: leave the approach, streets and gateway clear.
mask.line(list(way.coords), 0, width=12, joint="curve")
mask.ellipse([(origin[0] - 63, origin[1] - 63), (origin[0] + 63, origin[1] + 63)], 0)
# Mapped footprints + at least four metres around their actual edge.
for lot in homes["lots"]:
    ring = [px((u + lot["x"], v + lot["z"])) for u, v in lot["ring"]]
    mask.polygon(ring, 0)
    mask.line([*ring, ring[0]], 0, width=7, joint="curve")
for name, d in [
    ("aquarium", 83),
    ("cannery", 34),
    ("light", 22),
    ("kissing", 21),
    ("lovers", 10),
]:
    u, v = px(pack["points"][name])
    b = d / scale
    mask.ellipse([(u - b, v - b), (u + b, v + b)], 0)
# Exclude the Monterey Bay Aquarium, Cannery Row and their service yards.
mask.polygon(
    [
        px(p)
        for p in [
            (846, -5000),
            (1170, -4950),
            (1520, -4150),
            (1320, -4080),
            (895, -4700),
        ]
    ],
    0,
)
tiles = [
    (i, j)
    for i in range(photo.width // 256)
    for j in range(photo.height // 256)
    if trunkMask.crop((i * 256, j * 256, i * 256 + 256, j * 256 + 256)).getbbox()
]


def fetch(p):
    return image(*p, offset, cache)


with concurrent.futures.ThreadPoolExecutor(max_workers=3) as pool:
    for (i, j), tile in zip(tiles, pool.map(fetch, tiles)):
        photo.paste(tile, (256 * i, 256 * j))
coords = canopy(photo, trunkMask, pack["id"], threshold=9, spacing=9)
line = sh.LineString(pack["road"])
land = sh.make_valid(sh.Polygon(pack["coast"] + pack["closure"]))
sh.prepare(land)
# Thin approaches in town, but retain strips of tall crowns along the road
# leading into Pacific Grove. Canopy colour is not a species survey.
lots = sh.STRtree(
    [
        sh.Polygon([(u + lot["x"], v + lot["z"]) for u, v in lot["ring"]])
        for lot in homes["lots"]
    ]
)
roots = []
for p in coords:
    x, z = world(p)
    if not sh.contains_xy(land, x, z):
        continue
    dist = sh.distance(line, sh.Point(x, z))
    if dist < 11 or (dist > 125 and z > -6300):
        continue
    if lots.query(sh.Point(x, z), predicate="dwithin", distance=4.25).size:
        continue
    roots.append((x, z))
draw = ImageDraw.Draw(photo)
draw.line(list(way.coords), "#ffc55a", width=3)
for x, z in roots:
    u, v = px((x, z))
    draw.ellipse((u - 4, v - 4, u + 4, v + 4), outline="cyan", width=2)
photo.resize((1408, 2048)).save(cache / "roots.jpg")
# Station metres, strength of verge, strength of flowering, retaining bare
# sections east of the aquarium and on the seaward tip of the peninsula.
bands = [
    [4350, 4760, 0.47, 0],
    [6340, 6730, 0.52, 0.22],
    [6730, 7840, 0.74, 0.35],
    [7840, 8110, 0.33, 0.15],
    [8110, 9500, 1, 1],
    [9500, 9860, 0.85, 0.76],
    [9860, 10972, 0.56, 0.14],
]
data = dict(
    version=1,
    id=pack["id"],
    wind=[0.89, 0.455],
    seed=8021,
    setback=11,
    maxDepth=364,
    broadleafUntil=5000,
    exposure=1.24,
    bands=bands,
    exclusions={"light": 23, "aquarium": 46, "cannery": 35, "lovers": 7, "kissing": 5},
    roots=sorted(roots),
)
target = root / "bayTrees.json"
encoded = json.dumps(data, separators=(",", ":")) + "\n"
if not target.exists() or target.read_text() != encoded:
    target.write_text(encoded)
print(len(tiles), "tiles,", len(roots), "candidate trees")
