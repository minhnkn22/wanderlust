"""A photograph beside the game's picture from the same spot: python3 pair.py OUT.jpg PHOTO GAME "what the photograph is" "what the game's is" [PHOTO GAME ...]

The photograph is cut to the game's 16 by 9 about its middle (or about `--middle 0.4`, the share of its height where the cut's middle lies) and
both are laid side by side, one pair a row, with a line below each that says whose it is. Photographs are looked at and not kept in Git:
OUT belongs in the scratch folder unless every photograph's licence lets it be passed on and it shows nobody.
"""
import sys

from PIL import Image, ImageDraw

WIDE, HIGH, LINE = 960, 540, 26


def cut(path, middle=0.5):
    picture = Image.open(path).convert("RGB")
    w, h = picture.size
    high = min(h, round(w * HIGH / WIDE))
    wide = min(w, round(high * WIDE / HIGH))
    top = min(max(round(h * middle - high / 2), 0), h - high)
    return picture.crop(((w - wide) // 2, top, (w - wide) // 2 + wide, top + high)).resize((WIDE, HIGH), Image.LANCZOS)


def main(args):
    middle = 0.5
    if "--middle" in args:
        i = args.index("--middle")
        middle = float(args[i + 1])
        del args[i:i + 2]
    out, rows = args[0], [args[i:i + 4] for i in range(1, len(args), 4)]
    sheet = Image.new("RGB", (WIDE * 2 + 6, (HIGH + LINE) * len(rows)), (24, 24, 24))
    pen = ImageDraw.Draw(sheet)
    for k, (photo, game, left, right) in enumerate(rows):
        y = k * (HIGH + LINE)
        sheet.paste(cut(photo, middle), (0, y))
        sheet.paste(cut(game), (WIDE + 6, y))
        pen.text((8, y + HIGH + 6), left, fill=(230, 230, 230))
        pen.text((WIDE + 14, y + HIGH + 6), right, fill=(230, 230, 230))
    sheet.save(out, quality=88)
    print(out, sheet.size)


if __name__ == "__main__":
    if len(sys.argv) < 6: raise SystemExit(__doc__)
    main(sys.argv[1:])
