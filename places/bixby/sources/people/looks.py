"""Makes what the traveller's colours are changed with: for each figure a few small masks and the mean colour of each part.

    python3 sources/people/looks.py            write game/story/traveller/*.png and parts.json (needs numpy, scipy and Pillow)
    python3 sources/people/looks.py --sheet F  also draw the masks over the pictures, to look at

A mask says for every spot of a picture which part it belongs to. Body: red skin, green top, blue bottoms, and shoes in the alpha. Head and loose hair:
red skin, green hair. Where all are 0 the picture stays as it is: eyes, teeth, belt, shirt. The patches of the figure's own skin (its UV islands) say what is
cloth and what is hand, and colour alone decides only within a patch, such as where a strap is painted on a shoulder.
"""
import json
import struct
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

HERE = Path(__file__).resolve().parents[2]
PLAYERS = HERE / "game/assets/people/players"
OUT = HERE / "game/story/traveller"
SKIN, TOP, BOTTOMS, SHOES = range(4)
HAIR = 1
CORNER = 2
NAMES = {"body": ["skin", "top", "bottoms", "shoes"], "head": ["skin", "hair", "skin"], "opacity": ["skin", "hair"]}
SIZE = {"body": 512, "head": 512, "opacity": 128}
# The patches of a body by where they begin in the picture (in 1024ths). A patch that is not named here belongs to the top.
PATCHES = {
    "pf": {
        SKIN: [(8, 8), (848, 8), (29, 276), (588, 276), (439, 434), (434, 278), (173, 184), (734, 184)],
        BOTTOMS: [(10, 625), (713, 625), (32, 938), (975, 938)],
        SHOES: [(190, 11), (717, 11), (234, 48), (751, 48), (225, 8), (789, 8)],
    },
    "pm": {
        SKIN: [(797, 877), (11, 877)],
        BOTTOMS: [(7, 6), (747, 6)],
        SHOES: [(626, 883), (216, 883), (725, 750), (256, 750)],
    },
}


def model(who):
    """The meshes of a figure: for each picture its corners in the picture (0 to 1) and its triangles."""
    raw = (PLAYERS / who / "rig.glb.bin").read_bytes()
    size = struct.unpack("<I", raw[12:16])[0]
    told, rest = json.loads(raw[20:20 + size]), raw[28 + size:]

    def rows(index):
        one = told["accessors"][index]
        view = told["bufferViews"][one["bufferView"]]
        kind = {5126: "f4", 5123: "u2", 5125: "u4"}[one["componentType"]]
        many = {"SCALAR": 1, "VEC2": 2}[one["type"]]
        wide = np.dtype(kind).itemsize * many
        step = view.get("byteStride", wide)
        start = view.get("byteOffset", 0) + one.get("byteOffset", 0)
        at = np.arange(one["count"])[:, None] * step + np.arange(wide)[None]
        return np.frombuffer(rest, np.uint8)[start:][at].copy().view(kind).reshape(-1, many)

    out = {}
    for mesh in told["meshes"]:
        for part in mesh["primitives"]:
            name = told["materials"][part["material"]]["name"].split("_")[1]
            out[name] = rows(part["attributes"]["TEXCOORD_0"]), rows(part["indices"]).reshape(-1, 3)
    return out


def patches(corners, triangles, wide):
    """A number for every spot, of the patch that is drawn there or nearest to it, and where each patch begins."""
    group = list(range(len(corners)))

    def top(a):
        while group[a] != a:
            group[a] = group[group[a]]
            a = group[a]
        return a

    seen = {}
    for i, spot in enumerate(map(tuple, np.round(corners * 4096).astype(int))):
        group[top(i)] = top(seen.setdefault(spot, i))
    for a, b, c in triangles:
        group[top(a)] = top(b)
        group[top(b)] = top(c)
    tops = np.array([top(i) for i in range(len(corners))])
    ids = {one: n + 1 for n, one in enumerate(sorted(set(tops)))}
    drawn = Image.new("I", (wide, wide))
    pen = ImageDraw.Draw(drawn)
    for triangle in triangles:
        pen.polygon([tuple(corners[k] * wide) for k in triangle], fill=ids[tops[triangle[0]]])
    drawn = np.asarray(drawn)
    near = ndimage.distance_transform_edt(drawn == 0, return_distances=False, return_indices=True)
    begins = {n: tuple(int(v) for v in corners[tops == one].min(0) * 1024) for one, n in ids.items()}
    return drawn[tuple(near)], drawn > 0, begins


def is_near(a, b):
    return abs(a[0] - b[0]) <= 2 and abs(a[1] - b[1]) <= 2


def ramp(value, low, high):
    return np.clip((value - low) / (high - low), 0, 1)


def body(who, picture, patch, begins):
    of = np.zeros(max(begins) + 1, int) + TOP
    for part, all_ in PATCHES[who].items():
        for at in all_:
            found = [n for n, begin in begins.items() if is_near(begin, at)]
            assert found, f"{who} has no patch at {at}"
            of[found] = part
    red, green, blue = np.moveaxis(picture, -1, 0)
    at = of[patch]
    out = np.zeros(picture.shape[:2] + (4,))
    for part in range(4):
        out[..., part] = at == part
    if who == "pf":
        # Straps, a bangle and the edge of the top are painted on the skin. Skin is never bluer than it is green.
        cloth = ramp(blue - green, 0.01, 0.07) * out[..., SKIN]
        out[..., SKIN] -= cloth
        out[..., TOP] += cloth
        # Black lines and white flowers of the drawing on the arm are ink on any skin.
        y, x = np.mgrid[0:1024, 0:1024]
        ink = (x > 262) & (x < 332) & (y > 370) & (y < 454)
        bright = picture.max(-1)
        out[..., SKIN] *= 1 - ink * np.maximum(1 - ramp(bright, 0.42, 0.62), ramp(blue, 0.62, 0.72))
    else:
        # The shirt under the jacket is grey, and so is the lining of the collar. The belt is darker and redder than the trousers.
        out[..., TOP] *= ramp(blue - red, 0.03, 0.10)
        y = np.mgrid[0:1024, 0:1024][0]
        belt = (y < 34) * (1 - ramp(green, 0.34, 0.46))
        out[..., BOTTOMS] *= 1 - ndimage.gaussian_filter(ndimage.binary_closing(belt > 0.5, iterations=3).astype(float), 0.7)
    return out


def head(who, picture, patch, begins):
    main = [n for n, at in begins.items() if at[1] < 20]
    mouth = [n for n, at in begins.items() if at[1] > 600 and at[0] < 300 and not (who == "pf" and is_near(at, (134, 752)))]
    face = np.isin(patch, main)
    y, x = np.mgrid[0:768, 0:768] * 1024 / 768
    light = picture @ [0.30, 0.59, 0.11]
    out = np.zeros(picture.shape[:2] + (4,))
    # Hair is dark and grey. The shade under a chin is dark, and as warm as skin.
    warm = (picture[..., 0] - picture[..., 2]) / np.maximum(picture[..., 0], 0.05)
    dark = 1 - ramp(light, 0.16, 0.40)
    hair = np.maximum(dark, (1 - ramp(light, 0.3, 0.5)) * (1 - ramp(warm, 0.3, 0.5)))
    left, high = (425, 275) if who == "pf" else (385, 262)
    inner = ndimage.gaussian_filter(((x > left) & (x < 640) & (y > high) & (y < 470)).astype(float), 5)
    hair *= 1 - inner
    chin = ndimage.gaussian_filter(((x > (400 if who == "pf" else 330)) & (x < (680 if who == "pf" else 700)) & (y > 455) & (y < 620)).astype(float), 8)
    hair *= 1 - chin * (0.8 if who == "pm" else 0.9)
    if who == "pm":
        ears = ndimage.gaussian_filter(sum(((x - at) / 48) ** 2 + ((y - 362) / 68) ** 2 < 1 for at in (240, 787)).astype(float), 3)
        hair *= 1 - ears
    # Brows take a little of it: fair hair goes with brows that are a little darker.
    brows = {"pf": [(425, 236, 490, 266), (535, 236, 622, 268)], "pm": [(390, 240, 492, 276), (532, 240, 632, 274)]}[who]
    for x0, y0, x1, y1 in brows:
        box = ndimage.gaussian_filter(((x > x0) & (x < x1) & (y > y0) & (y < y1)).astype(float), 3)
        hair = np.maximum(hair, 0.2 * box * (1 - ramp(light, 0.34, 0.52)))
    out[..., HAIR] = np.where(face, hair, 1)
    out[..., SKIN] = np.where(face, 1 - hair, 0)
    # Lips go half the way with the skin, and the open eyes and the inside of the mouth none of it.
    lips = ndimage.gaussian_filter((((x - 511) / 54) ** 2 + ((y - 416) / 25) ** 2 < 1).astype(float), 4)
    out[..., SKIN] *= 1 - 0.25 * lips * ramp(picture[..., 0] - picture[..., 1], 0.16, 0.26)
    for middle in (440, 584):
        hole = ((x - middle) / 27) ** 2 + ((y - 291) / 12) ** 2 < 1
        out[..., :2] *= 1 - ndimage.gaussian_filter(hole.astype(float), 1.5)[..., None]
    if who == "pf":
        # One corner of the chest was scanned a shade darker than the rest, with a straight edge. It gets a middle of its own.
        corner = face & (x < 347) & (y > 614)
        out[..., CORNER] = out[..., SKIN] * corner
        out[..., SKIN] *= ~corner
    out[np.isin(patch, mouth)] = 0
    return out


def beside(who):
    """How much light the darker corner has for what lies just across its edge."""
    picture = light(np.asarray(Image.open(PLAYERS / who / "head_map.webp.bin").convert("RGB")) / 255)
    return picture[470:560, 249:257].mean((0, 1)) / picture[470:560, 263:271].mean((0, 1))


def loose(who, picture, patch, begins):
    """Strands with holes between them. Lashes keep their black."""
    out = np.zeros(picture.shape[:2] + (4,))
    lashes = [(973, 619), (14, 122), (950, 743), (15, 2)] if who == "pf" else []
    out[..., HAIR] = ~np.isin(patch, [n for n, at in begins.items() if any(is_near(at, one) for one in lashes)])
    return out


def light(screen):
    return np.where(screen <= 0.04045, screen / 12.92, ((screen + 0.055) / 1.055) ** 2.4)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    told, pairs = {}, []
    for who in ("pf", "pm"):
        told[who] = {}
        for name, (corners, triangles) in model(who).items():
            picture = Image.open(PLAYERS / who / f"{name}_map.webp.bin")
            seen = np.asarray(picture.getchannel("A")) > 128 if picture.mode == "RGBA" else True
            picture = np.asarray(picture.convert("RGB")) / 255
            patch, drawn, begins = patches(corners, triangles, len(picture))
            mask = {"body": body, "head": head, "opacity": loose}[name](who, picture, patch, begins)
            means, folds = [], []
            for k in range(len(NAMES[name])):
                share = (mask[..., k] > 0.9) & drawn & seen
                # The middle of what is there, in light. A few black folds or a bright seam do not count.
                means.append([round(float(v), 5) for v in np.median(light(picture[share]), 0)] if share.sum() > 400 else [1, 1, 1])
                # From the dark of the folds to the bright of the seams, in stops: cloth with deep black folds takes a light colour badly.
                bright = np.log2(np.maximum(light(picture[share]) @ [0.3, 0.59, 0.11], 1e-4)) if share.sum() > 400 else np.zeros(2)
                folds.append(round(float(np.percentile(bright, 92) - np.percentile(bright, 4)), 2))
            told[who][name] = {"of": NAMES[name], "mean": means, "folds": folds}
            small = Image.fromarray(np.round(mask * 255).astype(np.uint8), "RGBA")
            channels = [band.resize((SIZE[name],) * 2, Image.Resampling.BOX) for band in small.split()]
            Image.merge("RGBA", channels).save(OUT / f"{who}_{name}.png", optimize=True)
            tint = np.stack([mask[..., 0], mask[..., 1], mask[..., 2]], -1) + mask[..., 3:] * [1, 1, 0]
            pairs.append(Image.fromarray(np.uint8(np.clip(picture * 0.45 + tint * 0.55, 0, 1) * 255)).resize((768, 768)))
        # One middle for all skin and one for all hair: where head and body meet, or the hair on it and the loose strands, they still fit.
        body_, head_, loose_ = (told[who][name]["mean"] for name in ("body", "head", "opacity"))
        body_[0] = head_[0] = [round((a + b) / 2, 5) for a, b in zip(body_[0], head_[0])]
        loose_[1] = head_[1]
        head_[CORNER] = [round(v * part, 5) for v, part in zip(head_[0], beside(who))]
    (OUT / "parts.json").write_text(json.dumps({"about": "Written by sources/people/looks.py", "figures": told}, indent=1) + "\n")
    if "--sheet" in sys.argv:
        sheet = Image.new("RGB", (768 * 3, 768 * 2))
        for n, one in enumerate(pairs):
            sheet.paste(one, (n % 3 * 768, n // 3 * 768))
        sheet.save(sys.argv[sys.argv.index("--sheet") + 1])
    for file in sorted(OUT.glob("*.png")):
        print(file.name, file.stat().st_size)
    print(json.dumps(told))


if __name__ == "__main__":
    main()
