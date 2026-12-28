"""What the aerial photograph painted on the ground and should not have: python3 -I paint.py map IN.webp OUT.webp

IN is the colour of the ground as atum/tools/landscape/colour.py makes it, a metre a point, alpha its green. Taken off:

  the sea   every point below still water takes one calm colour, the photograph's own middle of open water. The engine's
            sea whitens where the photograph is bright: surf, glitter and wakes of one morning in May 2024 would lie there
            for ever. Now only its own swell breaks, where the bed is shallow.
  the bridge  where its road lies over the ground (map/deck.png of ground.py) and where its shadow fell that morning,
            up to 80 m west of it, land takes the colour of the nearest land beside.
  paving by the water  below 9 m, what is grey (the car park before the fort, the path along the wall) is taken down to
            half or six tenths: the photograph has it nearly white in the sun of noon.
  paving on the bluff  above 20 m, what is grey and bright (the toll plaza, its car parks and roofs) takes the colour
            of the nearest ground that is neither. Nobody drives there in the game, and from the shore it was a pale stain.

Which points are sea and how high the land lies comes from map/heights.npz; all thresholds were set by looking at the
result from above. Needs numpy, scipy and Pillow.
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

MAP, SOURCE, OUT = Path(sys.argv[1]), sys.argv[2], sys.argv[3]
WATER, SHADOW, HIGH = 0.97, 80, 20.0
picture = np.asarray(Image.open(SOURCE).convert("RGBA")).astype(float)
rows, columns = picture.shape[:2]
with np.load(MAP / "heights.npz") as got: height = got["height"].astype(float)
fit = lambda a, order: ndimage.zoom(a, (rows / a.shape[0], columns / a.shape[1]), order=order, mode="nearest", grid_mode=True)[:rows, :columns]
height = fit(height, 1)
deck = fit(np.asarray(Image.open(MAP / "deck.png")).astype(float), 0) > 127
sea = height < WATER
rgb, green = picture[..., :3], picture[..., 3]


def from_beside(wrong, weight):
    """Points that are wrong take the colour and the green of the good ground around them, each good point counting by
    its weight and less the farther off it lies; the scans the engine lays over the colour give the grain back."""
    for reach in (6.0, 14.0, 40.0, 120.0):
        share = ndimage.gaussian_filter(weight, reach)
        known = wrong & (share > 0.08)
        for band in (rgb[..., 0], rgb[..., 1], rgb[..., 2], green): band[known] = (ndimage.gaussian_filter(band * weight, reach) / np.maximum(share, 1e-6))[known]
        wrong = wrong & ~known


# The bridge and its morning shadow, which lay to the west of it.
shaded = ndimage.binary_dilation(deck, iterations=8)
for west in range(4, SHADOW + 1, 4): shaded[:, :-west] |= deck[:, west:]
shaded = ndimage.binary_dilation(shaded, iterations=3) & ~sea
# Paving on the bluff: little colour and much light.
spread, light = rgb.max(-1) - rgb.min(-1), rgb.mean(-1)
paved = ndimage.binary_dilation((height > HIGH) & (spread < 22) & (light > 95) & (green < 90), iterations=3) & (height > HIGH - 4) & ~sea
good = ~paved & ~shaded & ~sea
from_beside(shaded & ~paved, good.astype(float))
from_beside(paved, (good & (green > 60)).astype(float))
# Paving by the water: the car park before the fort and the path along the wall. A photograph taken at noon in May has them
# nearly white, and the game lights its ground once more: taken down to what old asphalt and trodden gravel reflect.
low = (height < 9.0) & ~sea & (rgb.max(-1) - rgb.min(-1) < 30) & (green < 70)
dim = ndimage.gaussian_filter(low.astype(float), 1.5)[..., None]
rgb *= 1 - dim * (1 - np.where(rgb.mean(-1, keepdims=True) > 150, 0.5, 0.62))
# The sea: one calm colour.
calm = np.median(rgb[sea & (ndimage.distance_transform_edt(sea) > 40)], axis=0)
rgb[sea] = calm
green[sea] = 0
Image.fromarray(np.clip(np.dstack([rgb, green]), 0, 255).astype("u1"), "RGBA").save(OUT, lossless=False, quality=90, method=6, exact=True)
print(OUT, f"sea {sea.mean() * 100:.0f} % calm at {calm.round().tolist()}, bridge and shadow {shaded.mean() * 100:.1f} %, paving {paved.mean() * 100:.1f} %")
