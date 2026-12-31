"""The pier's pictures: its signs and flag on one sheet, and its planks.
    python3 art.py WORK OUT      WORK/art.json is what bake.mjs heard the browser game draw, stroke by stroke
Lettering is Inter (SIL Open Font License 1.1, @fontsource-variable/inter), for the browser's own sans and Georgia. NODE_ROOT as for bake.mjs."""
import json, math, os, re, sys
from pathlib import Path
from PIL import Image, ImageChops, ImageDraw, ImageFont

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[4]
FONT = Path(os.environ.get("NODE_ROOT", ROOT)) / "node_modules/@fontsource-variable/inter/files/inter-latin-wght-normal.woff2"
UP = 2  # drawn at twice the size


def colour(s, alpha=1.0):
    s = s.strip()
    if s.startswith("#"):
        s = s[1:]
        if len(s) == 3: s = "".join(c * 2 for c in s)
        rgb = [int(s[i:i + 2], 16) for i in range(0, len(s), 2)]
        return tuple(rgb[:3]) + ((rgb[3] if len(rgb) > 3 else 255),)
    n = [float(v) for v in re.findall(r"[\d.]+", s)]
    return (int(n[0]), int(n[1]), int(n[2]), round(255 * (n[3] if len(n) > 3 else 1)))


def font(told):
    size = float(re.search(r"([\d.]+)px", told).group(1))
    f = ImageFont.truetype(str(FONT), round(size * UP))
    f.set_variation_by_axes([760 if "bold" in told else 480])
    return f


def draw(w, h, calls):
    size = (w * UP, h * UP)
    page = Image.new("RGBA", size, (0, 0, 0, 0))
    state = {"fillStyle": "#000", "strokeStyle": "#000", "lineWidth": 1, "font": "10px sans-serif", "textAlign": "left"}
    path, clip = [], None

    def put(mask, style):
        nonlocal page
        if clip is not None: mask = ImageChops.multiply(mask, clip)
        if isinstance(style, dict):
            x0, y0, x1, y1 = style["at"]
            column = Image.new("RGBA", (1, size[1]))
            stops = [(t, colour(c)) for t, c in style["stops"]]
            for y in range(size[1]):
                t = min(1, max(0, (y / UP - y0) / (y1 - y0)))
                for (a, p), (b, q) in zip(stops, stops[1:]):
                    if a <= t <= b: column.putpixel((0, y), tuple(round(m + (n - m) * (t - a) / (b - a)) for m, n in zip(p, q)))
            ink = column.resize(size)
        else:
            c = colour(style)
            ink = Image.new("RGBA", size, c[:3] + (255,))
            if c[3] < 255: mask = mask.point(lambda v: v * c[3] // 255)
        ink.putalpha(mask)
        page = Image.alpha_composite(page, ink)

    def shape(work):
        mask = Image.new("L", size, 0)
        work(ImageDraw.Draw(mask))
        return mask

    specks = None
    for name, *a in calls:
        if name == "=": state[a[0]] = a[1]
        elif name == "fillRect":
            x, y, rw, rh = a
            c = colour(state["fillStyle"]) if isinstance(state["fillStyle"], str) else None
            box = [round(x * UP), round(y * UP), max(round(x * UP), round((x + rw) * UP) - 1), max(round(y * UP), round((y + rh) * UP) - 1)]
            if c and c[3] < 60 and clip is not None:
                # 1800 weather streaks: straight on the page, blended by hand, since they are small.
                piece = page.crop((box[0], box[1], box[2] + 1, box[3] + 1))
                if piece.size[0] and piece.size[1]:
                    tint = Image.new("RGBA", piece.size, c[:3] + (255,)); tint.putalpha(clip.crop((box[0], box[1], box[2] + 1, box[3] + 1)).point(lambda v: v * c[3] // 255))
                    page.paste(Image.alpha_composite(piece, tint), box[:2])
            else: put(shape(lambda d: d.rectangle(box, fill=255)), state["fillStyle"])
        elif name == "strokeRect":
            x, y, rw, rh = [v * UP for v in a]
            put(shape(lambda d: d.rectangle([x, y, x + rw, y + rh], outline=255, width=max(1, round(state["lineWidth"] * UP)))), state["strokeStyle"])
        elif name == "beginPath": path = []
        elif name in ("moveTo", "lineTo"): path.append((a[0], a[1]))
        elif name == "arcTo":
            # Only right angles are asked for: the corner, the way out, the radius.
            x1, y1, x2, y2, r = a
            x0, y0 = path[-1]
            u = (math.copysign(1, x0 - x1) if abs(x0 - x1) > 1e-6 else 0, math.copysign(1, y0 - y1) if abs(y0 - y1) > 1e-6 else 0)
            v = (math.copysign(1, x2 - x1) if abs(x2 - x1) > 1e-6 else 0, math.copysign(1, y2 - y1) if abs(y2 - y1) > 1e-6 else 0)
            for i in range(13):
                t = i * math.pi / 24
                path.append((x1 + r * (u[0] * (1 - math.sin(t)) + v[0] * (1 - math.cos(t))), y1 + r * (u[1] * (1 - math.sin(t)) + v[1] * (1 - math.cos(t)))))
        elif name == "arc":
            x, y, r = a[:3]
            path.extend((x + r * math.cos(i * math.tau / 16), y + r * math.sin(i * math.tau / 16)) for i in range(16))
        elif name == "closePath": pass
        elif name in ("fill", "stroke", "clip"):
            points = [(x * UP, y * UP) for x, y in path]
            if name == "stroke": put(shape(lambda d: d.line(points + points[:2], fill=255, width=round(state["lineWidth"] * UP), joint="curve")), state["strokeStyle"])
            else:
                mask = shape(lambda d: d.polygon(points, fill=255))
                if name == "clip": clip = mask
                else: put(mask, state["fillStyle"])
        elif name == "fillText":
            text, x, y = a[:3]
            f = font(state["font"])
            # Thin and hair spaces, which this cut of the font does not hold, are plain gaps.
            gaps = {"\u2009": f.size / 5, "\u200a": f.size / 9, "\u2002": f.size / 2}
            runs = re.split("([\u2002\u2009\u200a])", text)
            wide = sum(gaps.get(run, f.getlength(run) if run else 0) for run in runs)
            line = Image.new("L", (math.ceil(wide) + 8, f.size * 2), 0)
            pen = 4
            for run in runs:
                if run and run not in gaps: ImageDraw.Draw(line).text((pen, f.size * 1.4), run, font=f, fill=255, anchor="ls")
                pen += gaps.get(run, f.getlength(run) if run else 0)
            if len(a) > 3 and wide > a[3] * UP:
                line = line.resize((round(line.width * a[3] * UP / wide), line.height), Image.LANCZOS); wide = a[3] * UP
            left = x * UP - {"center": wide / 2, "right": wide}.get(state["textAlign"], 0) - 4
            mask = Image.new("L", size, 0)
            mask.paste(line, (round(left), round(y * UP - f.size * 1.4)))
            put(mask, state["fillStyle"])
        elif name in ("strokeText",): pass  # a hairline round each letter, under a pixel here
        else: raise SystemExit("unknown stroke " + name)
    return page


work, out = map(Path, sys.argv[1:3])
told = json.loads((work / "art.json").read_text())
sheet = Image.new("RGB", (told["sheet"],) * 2, (36, 85, 144))
for paper in told["papers"]:
    x, y, w, h = paper["rect"]
    page = draw(paper["w"], paper["h"], paper["calls"])
    ground = Image.new("RGBA", page.size, (36, 85, 144, 255))
    sheet.paste(Image.alpha_composite(ground, page).convert("RGB").resize((w, h), Image.LANCZOS), (x, y))
sheet.save(out / "signs.bin", "WEBP", quality=86, method=6)
planks = Image.open(ROOT / "src/assets/pier-deck-diff.webp").convert("RGB")
planks.resize((512, 512), Image.LANCZOS).save(out / "planks.bin", "WEBP", quality=80, method=6)
mean = [sum(((v / 255 + .055) / 1.055) ** 2.4 if v > 10 else v / 3294.6 for v in band.resize((64, 64)).tobytes()) / 4096 for band in planks.split()]
print("signs", (out / "signs.bin").stat().st_size, "planks", (out / "planks.bin").stat().st_size, "planks' mean", [round(m, 4) for m in mean])
sheet.save(work / "signs.png")
