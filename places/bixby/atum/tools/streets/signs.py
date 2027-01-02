"""Draws road signs, bus stop plates and street nameplates into one RGBA atlas from a country standards JSON file.

No copied pictures: every sign is drawn procedurally from the published dimensions, shapes, colours and text rules
in addons/anka_world/streets/furniture_standards/<country>.json (or any country file passed in).
Text uses bundled SIL OFL 1.1 fonts in assets/finish/common/fonts/ or falls back to stroke letters when font is null.
Needs numpy and Pillow only.
"""
import io
import json
import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

REPO = Path(__file__).resolve().parents[2]
FONTS_DIR = REPO / "assets/finish/common/fonts"
STANDARDS_DIR = REPO / "addons/anka_world/streets/furniture_standards"
LETTERS_PATH = REPO / "addons/anka_world/streets/letters.json"

# Supersampling factor for crisp anti-aliased edges and lettering.
FINE = 3
CELL = 256
WIDE = 2048

# Fallback geometric stroke glyphs (4x6 field) for font=None or missing font files.
_EXTRA_STROKES = {
    "0": [[1, 6, 0, 5], [0, 5, 0, 1], [0, 1, 1, 0], [1, 0, 3, 0], [3, 0, 4, 1], [4, 1, 4, 5], [4, 5, 3, 6], [3, 6, 1, 6]],
    "1": [[1, 4.8, 2.2, 6], [2.2, 6, 2.2, 0], [0.8, 0, 3.6, 0]],
    "2": [[0, 4.8, 1, 6], [1, 6, 3, 6], [3, 6, 4, 5], [4, 5, 4, 3.8], [4, 3.8, 0, 0], [0, 0, 4, 0]],
    "3": [[0, 5.2, 1, 6], [1, 6, 3, 6], [3, 6, 4, 5], [4, 5, 4, 3.8], [4, 3.8, 2.8, 3.1], [1.4, 3.1, 2.8, 3.1], [2.8, 3.1, 4, 2.2], [4, 2.2, 4, 1], [4, 1, 3, 0], [3, 0, 1, 0], [1, 0, 0, 0.8]],
    "6": [[3.8, 5.4, 2.8, 6], [2.8, 6, 1, 6], [1, 6, 0, 4.8], [0, 4.8, 0, 1], [0, 1, 1, 0], [1, 0, 3, 0], [3, 0, 4, 1], [4, 1, 4, 2.4], [4, 2.4, 3, 3.3], [3, 3.3, 0, 3.3]],
    "7": [[0, 6, 4, 6], [4, 6, 1.4, 0]],
    "8": [[1, 6, 3, 6], [3, 6, 3.8, 5.1], [3.8, 5.1, 3.8, 3.9], [3.8, 3.9, 3, 3.1], [3, 3.1, 1, 3.1], [1, 3.1, 0.2, 3.9], [0.2, 3.9, 0.2, 5.1], [0.2, 5.1, 1, 6], [1, 3.1, 0, 2.2], [0, 2.2, 0, 0.9], [0, 0.9, 1, 0], [1, 0, 3, 0], [3, 0, 4, 0.9], [4, 0.9, 4, 2.2], [4, 2.2, 3, 3.1]],
    "9": [[4, 3, 1, 3], [1, 3, 0, 4], [0, 4, 0, 5], [0, 5, 1, 6], [1, 6, 3, 6], [3, 6, 4, 5], [4, 5, 4, 1.2], [4, 1.2, 2.8, 0], [2.8, 0, 0.6, 0]],
    "B": [[0, 0, 0, 6], [0, 6, 3, 6], [3, 6, 3.8, 5.2], [3.8, 5.2, 3.8, 3.9], [3.8, 3.9, 3, 3.1], [3, 3.1, 0, 3.1], [3, 3.1, 4, 2.2], [4, 2.2, 4, 0.8], [4, 0.8, 3, 0], [3, 0, 0, 0]],
    "F": [[0, 0, 0, 6], [0, 6, 4, 6], [0, 3.1, 3.2, 3.1]],
    "J": [[3.6, 6, 3.6, 1.2], [3.6, 1.2, 2.6, 0], [2.6, 0, 1, 0], [1, 0, 0.2, 1]],
    "Q": [[1, 6, 0, 5], [0, 5, 0, 1], [0, 1, 1, 0], [1, 0, 3, 0], [3, 0, 4, 1], [4, 1, 4, 5], [4, 5, 3, 6], [3, 6, 1, 6], [2.4, 1.8, 4.2, -0.2]],
    "U": [[0, 6, 0, 1], [0, 1, 1, 0], [1, 0, 3, 0], [3, 0, 4, 1], [4, 1, 4, 6]],
    "V": [[0, 6, 2, 0], [2, 0, 4, 6]],
    "Y": [[0, 6, 2, 3], [4, 6, 2, 3], [2, 3, 2, 0]],
    "Z": [[0, 6, 4, 6], [4, 6, 0, 0], [0, 0, 4, 0]],
    "-": [[0.6, 3, 3.4, 3]],
    ".": [[1.7, 0.3, 2.3, 0.3]],
    "/": [[0.5, 0, 3.5, 6]],
}
_STROKES_CACHE = None


def _strokes():
    global _STROKES_CACHE
    if _STROKES_CACHE is None:
        base = json.loads(LETTERS_PATH.read_text())["letters"] if LETTERS_PATH.is_file() else {}
        _STROKES_CACHE = {**base, **_EXTRA_STROKES}
    return _STROKES_CACHE


def load_standard(country):
    """Load a country furniture standard JSON by code ('vn', 'us', 'gb') or file path."""
    path = Path(country)
    if not path.is_file():
        path = STANDARDS_DIR / f"{str(country).lower()}.json"
    if not path.is_file():
        raise FileNotFoundError(f"No street furniture standard file for {country!r} (looked in {STANDARDS_DIR})")
    return json.loads(path.read_text())


class FontPack:
    """Multi-subset Fontsource WOFF2 reader using Pillow FreeType, with fallback to geometric stroke letters."""

    def __init__(self, family=None, fonts_dir=FONTS_DIR):
        self.named = {}
        self.paths = []
        if family:
            for part in ("latin", "vietnamese", "latin-ext"):
                p = Path(fonts_dir) / f"{family}.{part}.bin"
                if p.is_file():
                    self.named[part] = str(p)
                    self.paths.append(str(p))
            if not self.paths and Path(family).is_file():
                self.named["single"] = str(family)
                self.paths.append(str(family))
        self._cache = {}
        self._notdef = {}

    def _fonts(self, size):
        size = max(int(size), 8)
        if size not in self._cache:
            loaded = {}
            for part, p in self.named.items():
                try:
                    f = ImageFont.truetype(p, size)
                    loaded[part] = f
                    # Cache the .notdef glyph raster so subset fonts that draw a tofu box are skipped.
                    m = f.getmask("\u0378")
                    self._notdef[(part, size)] = (m.size, bytes(m))
                except OSError:
                    pass
            self._cache[size] = loaded
        return self._cache[size]

    def _has_glyph(self, part, f, ch, size):
        m = f.getmask(ch)
        if m.getbbox() is None:
            return False
        return (m.size, bytes(m)) != self._notdef.get((part, size))

    def _pick(self, ch, fonts, size):
        if ch.isspace():
            return fonts.get("latin") or next(iter(fonts.values()))
        # ASCII lives in the latin subset; non-ASCII checks vietnamese first for precomposed diacritics.
        order = ("latin", "vietnamese", "latin-ext", "single") if ord(ch) < 128 else ("vietnamese", "latin-ext", "latin", "single")
        for part in order:
            f = fonts.get(part)
            if f is not None and self._has_glyph(part, f, ch, size):
                return f
        return fonts.get("latin") or next(iter(fonts.values()))

    def _runs(self, text, size):
        fonts = self._fonts(size)
        if not fonts:
            return []
        runs = []
        for ch in text:
            f = self._pick(ch, fonts, size)
            if runs and runs[-1][0] is f:
                runs[-1][1] += ch
            else:
                runs.append([f, ch])
        return runs

    def measure(self, text, size):
        runs = self._runs(text, size)
        if not runs:
            # Stroke fallback dimensions
            return len(text) * size * 0.62, size * 0.78
        w = 0.0
        top, bot = 1e9, -1e9
        for f, seg in runs:
            w += f.getlength(seg)
            box = f.getbbox(seg)
            if box:
                top = min(top, box[1])
                bot = max(bot, box[3])
        if top > bot:
            top, bot = 0.0, size * 0.75
        return w, bot - top

    def draw_line(self, draw, text, center, size, colour, max_width=None):
        size = max(int(size), 10)
        if max_width is not None:
            while size > 12:
                w, _ = self.measure(text, size)
                if w <= max_width:
                    break
                size = max(12, int(size * 0.92))
        runs = self._runs(text, size)
        if not runs:
            _draw_stroke_line(draw, text, center, size, colour, max_width)
            return
        total_w = sum(f.getlength(seg) for f, seg in runs)
        boxes = [f.getbbox(seg) for f, seg in runs]
        valid = [b for b in boxes if b]
        top = min(b[1] for b in valid) if valid else 0
        bot = max(b[3] for b in valid) if valid else size * 0.75
        x = center[0] - total_w / 2.0
        y = center[1] - (top + bot) / 2.0
        fill = (*colour[:3], 255)
        for f, seg in runs:
            draw.text((x, y), seg, font=f, fill=fill)
            x += f.getlength(seg)

    def draw_lines(self, draw, text, center, size, colour, max_width=None, line_gap=1.12):
        lines = [line for line in str(text).split("\n") if line]
        if not lines:
            return
        if len(lines) == 1:
            self.draw_line(draw, lines[0], center, size, colour, max_width)
            return
        step = size * line_gap
        y0 = center[1] - step * (len(lines) - 1) / 2.0
        for idx, line in enumerate(lines):
            self.draw_line(draw, line, (center[0], y0 + idx * step), size, colour, max_width)


def _draw_stroke_line(draw, text, center, size, colour, max_width=None):
    """Minimal vector-stroke text fallback when no font file is used."""
    glyphs = _strokes()
    text = text.upper()
    if not text:
        return
    h = size * 0.72
    w_each = h * 0.62
    gap = h * 0.22
    total = len(text) * w_each + max(len(text) - 1, 0) * gap
    if max_width and total > max_width and total > 1e-3:
        scale = max_width / total
        h *= scale
        w_each *= scale
        gap *= scale
        total = max_width
    x0 = center[0] - total / 2.0
    y0 = center[1] + h / 2.0
    thick = max(2, int(h * 0.16))
    fill = (*colour[:3], 255)
    for k, ch in enumerate(text):
        gx = x0 + k * (w_each + gap)
        for sx0, sy0, sx1, sy1 in glyphs.get(ch, ()):
            p0 = (gx + sx0 / 4.0 * w_each, y0 - sy0 / 6.0 * h)
            p1 = (gx + sx1 / 4.0 * w_each, y0 - sy1 / 6.0 * h)
            draw.line([p0, p1], fill=fill, width=thick)


class Sheet:
    """Packs drawn sign faces into one RGBA atlas and returns normalized [u, v, du, dv] cells."""

    def __init__(self, standard, fonts_dir=FONTS_DIR):
        self.standard = standard
        self.fonts = FontPack(standard.get("font"), fonts_dir)
        self.cells = {}
        self.order = []

    def add(self, name, image):
        if name not in self.cells:
            self.order.append(name)
        self.cells[name] = image

    def has(self, name):
        return name in self.cells

    def picture(self):
        """Pack all registered cells into one RGBA PIL Image and {name: [u, v, du, dv]}."""
        if not self.order:
            im = Image.new("RGBA", (64, 64), (0, 0, 0, 0))
            return im, {}
        x = y = row_h = 0
        pad = 4
        spots = []
        ordered = sorted(self.order, key=lambda n: (-self.cells[n].size[1], n))
        for name in ordered:
            im = self.cells[name]
            w, h = im.size
            if x + w + pad > WIDE and x > 0:
                x, y, row_h = 0, y + row_h + pad, 0
            spots.append((name, im, x, y))
            x += w + pad
            row_h = max(row_h, h)
        deep = max(64, math.ceil((y + row_h) / 64) * 64)
        page = Image.new("RGBA", (WIDE, deep), (0, 0, 0, 0))
        uvs = {}
        for name, im, sx, sy in spots:
            page.paste(im, (sx, sy))
            uvs[name] = [sx / WIDE, sy / deep, im.size[0] / WIDE, im.size[1] / deep]
        page = page.resize((WIDE // 2, deep // 2), Image.LANCZOS)
        return page, uvs

    def save_webp(self, path):
        page, uvs = self.picture()
        buf = io.BytesIO()
        page.save(buf, format="WEBP", lossless=True, quality=100, method=4)
        Path(path).write_bytes(buf.getvalue())
        return page.size, uvs


def _blank(w, h, fill=None):
    im = Image.new("RGBA", (w * FINE, h * FINE), (*fill[:3], 255) if fill else (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def _finish(im, target_w, target_h):
    return im.resize((max(16, int(target_w)), max(16, int(target_h))), Image.LANCZOS)


def _rgba(rgb):
    return (int(rgb[0]), int(rgb[1]), int(rgb[2]), 255)


def _poly_inset(pts, factor):
    c = np.mean(pts, axis=0)
    return [tuple(c + (np.asarray(p) - c) * factor) for p in pts]


def _draw_walker(d, cx, foot_y, tall, colour, turn=1):
    p = lambda a, b: (cx + turn * a * tall, foot_y - b * tall)
    fill = _rgba(colour)

    def limb(pts, w):
        pw = max(2, int(w * tall))
        r = pw / 2.0
        d.line([p(*q) for q in pts], fill=fill, width=pw, joint="curve")
        for q in pts:
            u, v = p(*q)
            d.ellipse([u - r, v - r, u + r, v + r], fill=fill)

    hx, hy = p(0.03, 0.91)
    hr = 0.085 * tall
    d.ellipse([hx - hr, hy - hr, hx + hr, hy + hr], fill=fill)
    limb([(0.02, 0.74), (-0.02, 0.45)], 0.17)
    limb([(0.0, 0.45), (0.12, 0.25), (0.10, 0.04), (0.17, 0.03)], 0.09)
    limb([(-0.02, 0.45), (-0.08, 0.24), (-0.22, 0.05)], 0.09)
    limb([(0.04, 0.74), (0.17, 0.56), (0.27, 0.60)], 0.06)
    limb([(-0.02, 0.74), (-0.16, 0.58), (-0.15, 0.44)], 0.06)


def _draw_arrow(d, a, b, width, colour, head=2.4):
    a, b = np.asarray(a, float), np.asarray(b, float)
    delta = b - a
    length = float(np.linalg.norm(delta))
    if length < 1e-3:
        return
    ahead = delta / length
    side = np.array([-ahead[1], ahead[0]])
    neck = b - ahead * width * head * 0.85
    pts = [
        a + side * width / 2,
        neck + side * width / 2,
        neck + side * width * head / 2,
        b,
        neck - side * width * head / 2,
        neck - side * width / 2,
        a - side * width / 2,
    ]
    d.polygon([tuple(v) for v in pts], fill=_rgba(colour))


def _draw_bus_icon(d, x0, y0, size, body_colour, window_colour):
    fill = _rgba(body_colour)
    win = _rgba(window_colour)
    d.rounded_rectangle([x0 + 0.12 * size, y0 + 0.22 * size, x0 + 0.88 * size, y0 + 0.68 * size], radius=0.06 * size, fill=fill)
    for k in range(4):
        wx0 = x0 + (0.17 + 0.17 * k) * size
        d.rectangle([wx0, y0 + 0.29 * size, wx0 + 0.13 * size, y0 + 0.46 * size], fill=win)
    for cx in (0.30, 0.70):
        r = 0.08 * size
        d.ellipse([x0 + cx * size - r, y0 + 0.62 * size - r, x0 + cx * size + r, y0 + 0.62 * size + r], fill=fill, outline=win, width=max(2, int(0.02 * size)))


def _draw_shape_base(d, spec, w, h):
    """Draw outer shape + border + inner fill purely from spec['shape'] and colours."""
    shape = spec["shape"]
    border = spec.get("border_colour", [240, 240, 236])
    fill = spec.get("fill_colour", [240, 240, 236])
    ratio = float(spec.get("border_ratio", 0.08))
    s = min(w, h)

    if shape == "circle":
        d.ellipse([2, 2, w - 3, h - 3], fill=_rgba((244, 244, 240)))
        d.ellipse([0.015 * s, 0.015 * s, w - 0.015 * s, h - 0.015 * s], fill=_rgba(border))
        inset = ratio * s
        d.ellipse([inset, inset, w - inset, h - inset], fill=_rgba(fill))
    elif shape == "octagon":
        cx, cy, r = w / 2.0, h / 2.0, min(w, h) * 0.49
        ang = [math.pi / 8 + k * math.pi / 4 for k in range(8)]
        outer = [(cx + r * math.cos(a) / math.cos(math.pi / 8) * 0.96, cy + r * math.sin(a) / math.cos(math.pi / 8) * 0.96) for a in ang]
        d.polygon(outer, fill=_rgba(fill))
        d.polygon(_poly_inset(outer, 0.96), fill=_rgba(border))
        d.polygon(_poly_inset(outer, 0.96 - ratio * 1.4), fill=_rgba(fill))
    elif shape == "triangle_up":
        pts = [(w * 0.5, h * 0.03), (w * 0.02, h * 0.95), (w * 0.98, h * 0.95)]
        d.polygon(pts, fill=_rgba(border))
        d.polygon(_poly_inset(pts, 1.0 - ratio * 2.1), fill=_rgba(fill))
    elif shape == "triangle_down":
        pts = [(w * 0.02, h * 0.05), (w * 0.98, h * 0.05), (w * 0.5, h * 0.97)]
        d.polygon(pts, fill=_rgba(border))
        d.polygon(_poly_inset(pts, 1.0 - ratio * 2.1), fill=_rgba(fill))
    elif shape == "diamond":
        pts = [(w * 0.5, h * 0.02), (w * 0.98, h * 0.5), (w * 0.5, h * 0.98), (w * 0.02, h * 0.5)]
        d.polygon(pts, fill=_rgba(fill))
        d.polygon(_poly_inset(pts, 0.94), fill=_rgba(border))
        d.polygon(_poly_inset(pts, 0.94 - ratio * 1.5), fill=_rgba(fill))
    else:
        # square or rectangle
        rad = int(0.05 * s)
        d.rounded_rectangle([2, 2, w - 3, h - 3], radius=rad, fill=_rgba(fill))
        bw = max(3, int(ratio * s))
        m = max(4, int(0.02 * s))
        d.rounded_rectangle([m, m, w - m - 1, h - m - 1], radius=max(2, rad - m // 2), outline=_rgba(border), width=bw)


def draw_sign(sheet, sign_key, value=None):
    """Draw a standard sign defined in sheet.standard['signs'][sign_key] and return its atlas cell name."""
    std = sheet.standard
    spec = std["signs"][sign_key]
    cell_name = f"{sign_key}_{value}" if value is not None else sign_key
    if sheet.has(cell_name):
        return cell_name

    wm, hm = float(spec["width_m"]), float(spec["height_m"])
    aspect = wm / max(hm, 1e-3)
    if aspect >= 1.0:
        cw, ch = CELL, max(64, int(round(CELL / aspect)))
    else:
        cw, ch = max(64, int(round(CELL * aspect))), CELL

    im, d = _blank(cw, ch)
    w, h = im.size
    s = min(w, h)
    _draw_shape_base(d, spec, w, h)

    sym = spec.get("symbol", "none")
    text_col = spec.get("text_colour", [22, 22, 24])
    sym_col = spec.get("symbol_colour", [22, 22, 24])
    inner_col = spec.get("inner_colour", [240, 240, 236])

    if sym == "text":
        txt = str(value if value is not None else spec.get("text", ""))
        if spec["shape"] == "triangle_down":
            lines = [line for line in txt.split("\n") if line]
            if len(lines) >= 2:
                # Taper width down into the inverted triangle so both lines keep crisp white margins.
                sheet.fonts.draw_line(d, lines[0], (w / 2.0, h * 0.27), s * 0.145, text_col, max_width=w * 0.42)
                sheet.fonts.draw_line(d, lines[1], (w / 2.0, h * 0.43), s * 0.145, text_col, max_width=w * 0.28)
            else:
                sheet.fonts.draw_line(d, txt, (w / 2.0, h * 0.34), s * 0.18, text_col, max_width=w * 0.42)
        else:
            fsize = s * (0.20 if "\n" in txt else 0.34)
            sheet.fonts.draw_lines(d, txt, (w / 2.0, h * 0.50), fsize, text_col, max_width=w * 0.78)

    elif sym == "speed":
        num = str(value if value is not None else "50")
        header = spec.get("header", "")
        if header:
            sheet.fonts.draw_lines(d, header, (w / 2.0, h * 0.27), h * 0.145, text_col, max_width=w * 0.78, line_gap=1.08)
            sheet.fonts.draw_line(d, num, (w / 2.0, h * 0.69), h * 0.44, text_col, max_width=w * 0.80)
        else:
            sheet.fonts.draw_line(d, num, (w / 2.0, h * 0.50), s * 0.52, text_col, max_width=w * 0.68)

    elif sym == "no_entry_bar":
        d.rectangle([0.18 * w, 0.41 * h, 0.82 * w, 0.59 * h], fill=_rgba(sym_col))

    elif sym == "do_not_enter":
        pad = 0.08 * s
        d.ellipse([pad, pad, w - pad, h - pad], fill=_rgba(inner_col))
        d.rectangle([0.16 * w, 0.42 * h, 0.84 * w, 0.58 * h], fill=_rgba(sym_col))
        lines = (spec.get("text") or "DO NOT\nENTER").split("\n")
        if len(lines) >= 1:
            sheet.fonts.draw_line(d, lines[0], (w / 2.0, h * 0.29), s * 0.16, text_col, max_width=w * 0.58)
        if len(lines) >= 2:
            sheet.fonts.draw_line(d, lines[1], (w / 2.0, h * 0.72), s * 0.16, text_col, max_width=w * 0.58)

    elif sym == "no_parking_slash":
        r = 0.37 * s
        a = r * math.sqrt(0.5)
        d.line([w / 2.0 - a, h / 2.0 - a, w / 2.0 + a, h / 2.0 + a], fill=_rgba(sym_col), width=max(4, int(0.10 * s)))

    elif sym == "no_parking_p":
        sheet.fonts.draw_line(d, "P", (w / 2.0, h * 0.50), s * 0.56, sym_col, max_width=w * 0.55)
        r = 0.36 * s
        d.ellipse([w / 2.0 - r, h / 2.0 - r, w / 2.0 + r, h / 2.0 + r], outline=_rgba(inner_col), width=max(4, int(0.085 * s)))
        a = r * 0.88 * math.sqrt(0.5)
        d.line([w / 2.0 - a, h / 2.0 - a, w / 2.0 + a, h / 2.0 + a], fill=_rgba(inner_col), width=max(4, int(0.085 * s)))

    elif sym == "arrow_up":
        _draw_arrow(d, (w * 0.5, h * 0.78), (w * 0.5, h * 0.20), 0.13 * s, sym_col)

    elif sym == "one_way_banner":
        _draw_arrow(d, (w * 0.12, h * 0.5), (w * 0.90, h * 0.5), h * 0.42, sym_col, head=1.7)
        sheet.fonts.draw_line(d, spec.get("text", "ONE WAY"), (w * 0.44, h * 0.50), h * 0.32, text_col, max_width=w * 0.52)

    elif sym == "walker_crossing_square":
        d.polygon([(w * 0.5, h * 0.14), (w * 0.12, h * 0.82), (w * 0.88, h * 0.82)], fill=_rgba(inner_col))
        _draw_walker(d, w * 0.49, h * 0.76, h * 0.42, sym_col)
        for k in range(6):
            d.rectangle([(0.20 + 0.105 * k) * w, 0.765 * h, (0.25 + 0.105 * k) * w, 0.80 * h], fill=_rgba(sym_col))

    elif sym == "walker_diamond":
        _draw_walker(d, w * 0.50, h * 0.77, h * 0.52, sym_col)

    elif sym == "walker_triangle":
        _draw_walker(d, w * 0.50, h * 0.86, h * 0.44, sym_col)

    elif sym == "side_road_t":
        cy = h * (0.64 if spec["shape"] == "triangle_up" else 0.50)
        d.rectangle([w * 0.46, cy - 0.22 * s, w * 0.54, cy + 0.22 * s], fill=_rgba(sym_col))
        d.rectangle([w * 0.50, cy - 0.04 * s, w * 0.68, cy + 0.04 * s], fill=_rgba(sym_col))

    elif sym == "bus":
        if spec["shape"] == "square":
            d.rectangle([0.12 * w, 0.14 * h, 0.88 * w, 0.86 * h], fill=_rgba(inner_col))
            _draw_bus_icon(d, 0.12 * w, 0.14 * h, 0.76 * s, sym_col, inner_col)
        else:
            # Rectangular transit sign (US / GB style)
            d.rectangle([0.08 * w, 0.08 * h, 0.92 * w, 0.34 * h], fill=_rgba(inner_col))
            sheet.fonts.draw_line(d, std.get("language", {}).get("bus_stop_header", "BUS STOP"), (w / 2.0, 0.21 * h), h * 0.12, (242, 242, 238), max_width=w * 0.78)
            box_s = min(w * 0.82, h * 0.55)
            _draw_bus_icon(d, (w - box_s) / 2.0, 0.38 * h, box_s, sym_col, spec.get("fill_colour", [242, 242, 238]))

    sheet.add(cell_name, _finish(im, cw * 3 // 4, ch * 3 // 4))
    return cell_name


def draw_street_name(sheet, street_name):
    """Draw a street nameplate using the country's street_name sign spec and language prefixes."""
    cell_name = "name " + street_name
    if sheet.has(cell_name):
        return cell_name
    std = sheet.standard
    spec = std["signs"]["street_name"]
    cw, ch = 512, max(128, int(round(512 * float(spec["height_m"]) / max(float(spec["width_m"]), 0.1))))
    im, d = _blank(cw, ch)
    w, h = im.size
    _draw_shape_base(d, spec, w, h)

    prefixes = std.get("language", {}).get("street_prefixes", {})
    prefix_label, rest = "", street_name
    for raw_prefix, upper_label in prefixes.items():
        if street_name.startswith(raw_prefix):
            prefix_label, rest = upper_label, street_name[len(raw_prefix):]
            break
    text_col = spec.get("text_colour", [240, 240, 236])
    if prefix_label:
        sheet.fonts.draw_line(d, prefix_label, (w / 2.0, 0.26 * h), 0.22 * h, text_col, max_width=0.86 * w)
        sheet.fonts.draw_line(d, rest.upper(), (w / 2.0, 0.65 * h), 0.44 * h, text_col, max_width=0.88 * w)
    else:
        sheet.fonts.draw_line(d, rest.upper(), (w / 2.0, 0.50 * h), 0.48 * h, text_col, max_width=0.88 * w)

    sheet.add(cell_name, _finish(im, cw * 3 // 4, ch * 3 // 4))
    return cell_name


def draw_bus_plate(sheet, stop_name, routes=""):
    """Draw a bus stop info plaque using the country's bus_plate spec and handed-in language/text."""
    key = f"stop {stop_name}|{routes}"
    if sheet.has(key):
        return key
    std = sheet.standard
    spec = std["signs"]["bus_plate"]
    cw, ch = 512, max(192, int(round(512 * float(spec["height_m"]) / max(float(spec["width_m"]), 0.1))))
    im, d = _blank(cw, ch, spec.get("fill_colour", [240, 240, 236]))
    w, h = im.size
    header_col = spec.get("header_colour", [16, 122, 84])
    header_txt_col = spec.get("header_text_colour", [240, 240, 236])
    txt_col = spec.get("text_colour", [22, 22, 24])
    accent_col = spec.get("accent_colour", header_col)

    d.rectangle([0, 0, w, int(0.32 * h)], fill=_rgba(header_col))
    header = std.get("language", {}).get("bus_stop_header", "BUS STOP")
    sheet.fonts.draw_line(d, header, (w / 2.0, 0.16 * h), 0.18 * h, header_txt_col, max_width=0.90 * w)
    label = stop_name or std.get("language", {}).get("default_stop_name", "BUS STOP")
    if routes:
        sheet.fonts.draw_line(d, label, (w / 2.0, 0.52 * h), 0.19 * h, txt_col, max_width=0.90 * w)
        sheet.fonts.draw_line(d, routes, (w / 2.0, 0.80 * h), 0.20 * h, accent_col, max_width=0.90 * w)
    else:
        sheet.fonts.draw_line(d, label, (w / 2.0, 0.64 * h), 0.22 * h, txt_col, max_width=0.90 * w)

    sheet.add(key, _finish(im, cw * 3 // 4, ch * 3 // 4))
    return key
