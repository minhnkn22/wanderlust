"""The sheets that are handed in: python3 -I sheets.py SHOTS OUT

SHOTS has what chrome.mjs wrote: pc/ (every spot at three hours), pwall/ and pheap/ (the two photographers' spots at their
hours, the sun's declination that of the photographs' days). OUT, this folder, gets

  place_chrome.jpg    every spot beside itself in the morning, at dusk and at night
  place_beside.jpg    the two free photographs of photos/ above, the game from the same spots below
  place_numbers.json  what each picture cost, and the steel's colour in all four pictures of place_beside.jpg:
                      the brightest and the darkest quarter of the south tower's steel and its middle, as sRGB, as the
                      share of red to green in linear light, and as brightness beside the sky's next to the tower

Needs Pillow and numpy.
"""
import colorsys, json, sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

SHOTS, OUT = Path(sys.argv[1]), Path(sys.argv[2])
HOURS = ["81", "184", "22"]
numbers = json.loads((SHOTS / "pc" / "numbers.json").read_text())
views = list(dict.fromkeys(v["view"] for k, v in numbers.items() if not k.startswith("_")))
sheet = Image.new("RGB", (800 * len(HOURS), 450 * len(views)))
for j, view in enumerate(views):
    for i, hour in enumerate(HOURS): sheet.paste(Image.open(SHOTS / "pc" / f"{view}_{hour}.png").convert("RGB").resize((800, 450), Image.LANCZOS), (800 * i, 450 * j))
sheet.save(OUT / "place_chrome.jpg", quality=84)

# Beside the photographs, each cut to 16 by 10 round its middle.
pairs = [("fort_point_view_caryxz5_cc0.jpg", "CaryXz5, CC0 (Wikimedia Commons)", SHOTS / "pwall" / "wall_99.png", "the game in Chrome, 9.9 h in December"),
         ("gg_ftpoint_bridge_2_david_ball_cc_by_2_5.jpg", "David Ball, CC BY 2.5 (Wikimedia Commons), cropped", SHOTS / "pheap" / "heap_164.png", "the game in Chrome, 16.4 h in December")]
beside = Image.new("RGB", (1920, 1140))
draw = ImageDraw.Draw(beside)
for i, (photo, by, shot, said) in enumerate(pairs):
    for j, (path, words) in enumerate(((OUT / "photos" / photo, by), (shot, said))):
        picture = Image.open(path).convert("RGB")
        w, h = picture.size
        if j == 0: picture = picture.crop((int((w - h * 1.6) / 2), 0, int((w + h * 1.6) / 2), h)) if w / h > 1.6 else picture.crop((0, int((h - w / 1.6) / 2), w, int((h + w / 1.6) / 2)))
        beside.paste(picture.resize((960, 600 if j == 0 else 540), Image.LANCZOS), (960 * i, 600 * j))
        draw.text((960 * i + 8, 600 * j + 8), words, fill=(255, 255, 255))
beside.save(OUT / "place_beside.jpg", quality=84)

# The steel, by numbers: what is clearly red within the box that holds the south tower in each picture.
a = np.asarray(beside).astype(float)
linear = lambda c: np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
grey = lambda c: float(linear(c / 255) @ [0.2126, 0.7152, 0.0722])


def steel(box, sky):
    x0, y0, x1, y1 = box
    p = a[y0:y1, x0:x1].reshape(-1, 3)
    q = p[(p[:, 0] > p[:, 1] * 1.35) & (p[:, 0] > p[:, 2] * 1.35) & (p[:, 0] > 60)]
    order = np.argsort(q @ [0.2126, 0.7152, 0.0722])
    air = a[sky[1]:sky[3], sky[0]:sky[2]].reshape(-1, 3).mean(0)
    out = {"points": len(q), "sky": "#%02x%02x%02x" % tuple(int(round(v)) for v in air)}
    for name, c in (("lit", q[order[int(len(q) * 0.75):int(len(q) * 0.97)]].mean(0)), ("middle", np.median(q, 0)), ("shaded", q[order[int(len(q) * 0.05):int(len(q) * 0.3)]].mean(0))):
        red, green, _ = linear(c / 255)
        out[name] = {"srgb": "#%02x%02x%02x" % tuple(int(round(v)) for v in c), "hue": round(colorsys.rgb_to_hls(*(c / 255))[0] * 360, 1), "red_to_green": round(float(red / green), 1), "beside_sky": round(grey(c) / grey(air), 2)}
    return out


BOXES = json.loads((OUT / "steel_boxes.json").read_text())
numbers["_steel"] = {name: steel(one["tower"], one["sky"]) for name, one in BOXES.items() if not name.startswith("about")}
for extra in ("pwall", "pheap"):
    numbers.update({k: v for k, v in json.loads((SHOTS / extra / "numbers.json").read_text()).items() if not k.startswith("_")})
(OUT / "place_numbers.json").write_text(json.dumps(numbers, indent=1) + "\n")
print(json.dumps(numbers["_steel"], indent=1))
