"""The boards over the shops of a place as one small picture, drawn beforehand: python3 -m tools.fronts.boards STYLES.json FONT OUT.webp [HIGH]

STYLES.json is that of the fronts, with `signs`: ["CAFE", {"say": "Bakery", "under": "since 1998", "tones": ["7a1f1f", "fff4d6"], "font": FILE, "for": "office"}, ...]. `boards.gd` draws the same list while a place starts, with two pictures
read back from the graphics card. In a browser that is a frame of some fifty milliseconds, and a place that arrives on the way has none to give: it hands this picture to `fronts.written()`. Rows as there: eight times as wide as high, HIGH (64) pixels
each, the writing within the middle 4.6 heights. By night they shine as painted boards do, only where a lamp reaches them (alpha 0).

Needs Pillow. Which fonts may be drawn and shown is a question of their licence.
"""
import json
import sys
import zlib
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

LONG, FINE = 4.3, 4         # heights that a line may be long, and how much finer it is drawn than shown
TONES = [["f2efe6", "2b3a4a"], ["2f4a3f", "f2ecd9"], ["7b2d26", "f6eedb"], ["26333d", "e9e2d0"], ["e6ddc6", "7b2d26"], ["d9d4c7", "22211f"]]


def rows(signs, font, high=64):
    big = high * FINE
    out = Image.new("RGB", (big * 8, big * len(signs)))
    pen = ImageDraw.Draw(out)

    def line(text, face, middle, tall, ink):
        size = int(tall)
        while size > 8:
            f = ImageFont.truetype(str(face), size)
            a, b, c, d = pen.textbbox((0, 0), text, font=f)
            if c - a <= LONG * big: break
            size = int(size * 0.94)
        pen.text((big * 4 - (a + c) / 2, middle - (b + d) / 2), text, font=f, fill="#" + ink)
    for i, one in enumerate(signs):
        one = {"say": one} if isinstance(one, str) else one
        ground, ink = one.get("tones") or TONES[zlib.crc32(one["say"].encode()) % len(TONES)]
        pen.rectangle([0, i * big, big * 8, (i + 1) * big], fill="#" + ground)
        face = one.get("font", font)
        under = one.get("under")
        line(one["say"], face, (i + (0.38 if under else 0.5)) * big, big * (0.56 if under else 0.68), ink)
        if under: line(under, face, (i + 0.79) * big, big * 0.26, ink)
    small = out.resize((high * 8, high * len(signs)), Image.LANCZOS)
    small.putalpha(0)
    return small


if __name__ == "__main__":
    if len(sys.argv) not in (4, 5): raise SystemExit(__doc__)
    signs = json.loads(Path(sys.argv[1]).read_text())["signs"]
    rows(signs, sys.argv[2], *map(int, sys.argv[4:])).save(sys.argv[3], lossless=True, exact=True, method=6)
