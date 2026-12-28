"""The colours of a town's ground, read off an aerial photograph, one small picture for each section: python3 -m tools.streets.coloured TOWN PHOTOS [above.npz] [--pixels 256] [--known road=0.11 pavement=0.34]

TOWN is what build.py made with `"sheet": true`. PHOTOS is a folder of pictures named like its sections, I_J.webp, each of them exactly the ground of its section, any number of pixels. above.npz has `height` (metres over the
ground of whatever stands there, a row to the south), `at` (x, z of its first cell's middle) and `step`, as from a laser survey: where something is high, the photograph shows it and not the ground.

A photograph has cars, crowns, shadows and paint on the ground, and all of these are drawn as things of their own. So each kind of ground keeps only what can be its own: pixels that are far from another kind, neither darker nor
lighter nor greener than that kind is there. The rest is filled in from what is left around it. What comes out is how worn, patched or dry the ground is, half a metre at a time. Everything finer comes from a shader, streets/sheet.gdshader.

`--known` says how much light some kinds of ground throw back, over the whole town. A photograph was stretched for the eye, through haze, and its asphalt can be nearly as bright as its concrete, which then glares in the
sun of a renderer. Three numbers, road=0.113,0.122,0.125, say its colour as well: then the light of the photograph's hour goes out of all pictures, by what it did to that kind. White paint beside it, in a photograph fine enough
to show it, tells the colour. Else the pictures stay as they are, and `light` says by how much each kind is to be multiplied: that way the edge between two kinds is as sharp as their triangles.

A second kind with three numbers, pavement=0.32,0.295,0.255, is drawn in just that colour on the whole, and the photograph says where it is darker or lighter: `light` then has three factors for it.

The pictures' alpha is how far it is to the middle of the nearest lane, RUT metres and more for 255 and where nobody drives. streets/sheet.gdshader lays the tracks of wheels and the drip of oil by it.

Writes TOWN/colours.bin, one WebP after another, and TOWN/colours.json: { pixels, section, light: { kind: factor or [r, g, b] }, sections: { id: [from, bytes, turn] } }. `turn` is how the streets run there, in degrees from east to north and less than 90, for the joints of pavements.
"""
import argparse
import io
import json
import math
import struct
import sys
import zlib
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

import cv2
import numpy as np
from PIL import Image

if not __package__: sys.path.insert(0, str(Path(__file__).resolve().parents[2]))

CELL = 0.25         # metres a pixel while it is worked out
ROUND = 48          # pixels of the neighbours that every section sees, so that no seam shows
HARD = ("road", "concrete_road", "pavement", "path", "kerb")
# How much of the difference from the middle of its kind stays, and how far from another kind a pixel has to be, in metres.
KEEP = {"road": (0.85, 0.7), "concrete_road": (0.8, 0.7), "pavement": (0.55, 0.45), "path": (0.6, 0.4), "kerb": (0.5, 0.0)}
OTHER = (1.0, 0.3)
OPEN = ("ground", "grass", "wood", "sand", "dirt")


def sheet(path, packed=True):
    """Triangles of the ground of a section seen from above, (n, 3, 2), and which kind each one is."""
    raw = path.read_bytes()
    if packed: raw = zlib.decompress(raw)
    long = struct.unpack("<I", raw[12:16])[0]
    doc, blob = json.loads(raw[20:20 + long]), raw[28 + long:]
    def read(k):
        a = doc["accessors"][k]; v = doc["bufferViews"][a["bufferView"]]
        wide = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]
        return np.frombuffer(blob, {5126: "<f4", 5125: "<u4"}[a["componentType"]], a["count"] * wide, v["byteOffset"]).reshape(-1, wide)
    for part in doc["meshes"][0]["primitives"]:
        if doc["materials"][part["material"]]["name"] != "sheet": continue
        at, uv, index = (read(k) for k in (part["attributes"]["POSITION"], part["attributes"]["TEXCOORD_0"], part["indices"]))
        index = index.reshape(-1, 3)
        return at[index][:, :, [0, 2]], np.rint(uv[index[:, 0], 0]).astype(int)
    return np.zeros((0, 3, 2)), np.zeros(0, int)


def smooth(value, mask, sigma):
    """The mean of what the mask leaves, and how much that is. A wide one is worked out in a smaller picture, which nobody can tell."""
    less = max(1, int(sigma / 3))
    w, high = mask.astype("f4"), mask.shape
    both = np.dstack([value * w[..., None], w]).astype("f4")
    if less > 1: both = cv2.resize(both, (math.ceil(high[1] / less), math.ceil(high[0] / less)), interpolation=cv2.INTER_AREA)
    both = cv2.GaussianBlur(both, (0, 0), sigma / less, borderType=cv2.BORDER_REPLICATE)
    if less > 1: both = cv2.resize(both, high[::-1], interpolation=cv2.INTER_LINEAR)
    return both[..., :3] / np.maximum(both[..., 3:], 1e-5), both[..., 3]


def spread(value, mask, sigmas=(2, 6, 18, 48)):
    """The picture where the mask is, and round it what is nearest, softer the farther away."""
    out, done = np.zeros_like(value), np.zeros(mask.shape, "f4")
    for sigma in sigmas:
        near, w = smooth(value, mask, sigma)
        share = np.clip(w * 4, 0, 1) * (1 - done)
        out, done = out + near * share[..., None], done + share
    left = value[mask].mean(0) if mask.any() else np.ones(3)
    return out + left * (1 - done)[..., None]


def split(light, kind, names, high):
    """What each pixel is of, and which ones show their own kind and nothing that stands, lies or falls on it, as far as that can be told without knowing how bright the kind is there."""
    total = np.maximum(light.sum(-1), 1e-4)
    green, blue = (2 * light[..., 1] - light[..., 0] - light[..., 2]) / total, (light[..., 2] - light[..., 0]) / total
    paint = np.isin(kind, [k for k, name in enumerate(names) if name not in HARD and name not in OPEN])
    # Below the paint is the road.
    kind = np.where(paint, names.index("road") if "road" in names else -1, kind)
    near = cv2.dilate(paint.astype("u1"), np.ones((3, 3), "u1"), iterations=2) > 0
    clear = np.zeros(kind.shape, bool)
    for k, name in enumerate(names):
        here = kind == k
        if not here.any(): continue
        away = KEEP.get(name, OTHER)[1]
        ok = cv2.distanceTransform(here.astype("u1"), cv2.DIST_L2, 5) * CELL > away if away else here
        if high is not None: ok = ok & (high < (1.0 if name in HARD else 1.8))
        # What a crown shades is dark and blue. So are pools.
        clear |= ok & ((np.abs(green) < 0.055) & ~near if name in HARD else blue < 0.03)
    return kind, clear


def usual(light, kind, clear, names):
    """The middle colour of each kind, and how much of it there is."""
    out = np.zeros((len(names), 4), "f4")
    for k in range(len(names)):
        got = light[clear & (kind == k)]
        if len(got) > 50: out[k] = [*np.median(got, 0), min(len(got), 4000)]
    return out


def own(light, kind, clear, names, middle):
    """The ground alone, in linear light. `middle` tells for every kind what colour is usual there, as a picture."""
    out, bright = np.zeros_like(light), light.mean(-1)
    for k, name in enumerate(names):
        here = kind == k
        if not here.any(): continue
        base = middle(k)
        low, top = (0.72, 1.45) if name in HARD else (0.5, 9.0)
        sound = clear & here & (bright > base.mean(-1) * low) & (bright < base.mean(-1) * top)
        made = spread(light / base, sound)
        out[here] = (base * np.maximum(made, 1e-3) ** KEEP.get(name, OTHER)[0])[here]
    return out


def turns(town, lines, i, j, size):
    """How the longest street of a section runs, seen from above with north up."""
    x, z, found = (i + 0.5) * size, (j + 0.5) * size, np.zeros(2)
    for a, b in lines:
        m, d = (a + b) / 2, b - a
        far = np.hypot(m[:, 0] - x, m[:, 1] - z)
        w = np.hypot(*d.T) * np.exp(-(far / 45) ** 2)
        four = np.arctan2(-d[:, 1], d[:, 0]) * 4
        found += (w * np.cos(four)).sum(), (w * np.sin(four)).sum()
    return round(math.degrees(math.atan2(found[1], found[0])) / 4 % 90, 1)


RUT = 2.0           # metres from the middle of a lane that the pictures can tell


def driven(lanes, kind, names, i, j, size, pixels):
    """How far each pixel is from the middle of a lane, 0 to 255 for RUT metres. `kind`: what each pixel is of."""
    cell, pad = size / pixels / 2, 8
    n = pixels * 2 + 2 * pad
    at, img = (i * size - pad * cell, j * size - pad * cell), np.ones((n, n), "u1")
    for l in lanes:
        if l[:, 0].max() < at[0] or l[:, 0].min() > at[0] + n * cell or l[:, 1].max() < at[1] or l[:, 1].min() > at[1] + n * cell: continue
        cv2.polylines(img, [np.round((l - at) / cell * 16 - 8).astype("i4")], False, 0, 1, cv2.LINE_8, 4)
    far = cv2.distanceTransform(img, cv2.DIST_L2, 5) * cell
    far = cv2.resize(far[pad:-pad, pad:-pad], (pixels, pixels), interpolation=cv2.INTER_AREA)
    # Paint and steel lie on the road. A pixel more, or the edge of the asphalt would fade.
    road = np.isin(kind, [k for k, name in enumerate(names) if name not in OPEN and name not in ("pavement", "path", "kerb")])
    road = cv2.dilate(road.astype("u1"), np.ones((3, 3), "u1")) > 0
    # In steps of 6 cm, which pack to a third.
    return np.where(road, np.round(np.clip(far / RUT, 0, 1) * 32) / 32 * 255, 255).astype("u1")


def exposure(middles, known):
    """How much of a photograph's brightness each kind of ground is to have, so that those whose own is known get it. The rest get what the known ones need on the whole."""
    need = {k: v / max(middles[k], 1e-3) for k, v in (known or {}).items() if k in middles}
    rest = math.exp(float(np.mean([math.log(v) for v in need.values()]))) if need else 1.0
    return {k: round(need.get(k, rest), 3) for k in middles}


def balance(middles, known):
    """What brings the colours of a photograph to those that a kind is known to have, for red, green and blue: 1 on the whole."""
    out = np.ones(3)
    for kind, own_ in (known or {}).items():
        if np.size(own_) == 3 and kind in middles:
            out = np.asarray(own_, float) / np.maximum(middles[kind], 1e-3)
            break
    return out / out.mean()


def coloured(town, photos, above=None, pixels=256, known=None):
    town, photos = Path(town), Path(photos)
    plan, net = (json.loads((town / n).read_text()) for n in ("town.json", "network.json"))
    if "sheet" not in plan: raise SystemExit("This town was built without \"sheet\"")
    size, names, n = plan["section"], plan["sheet"], round(plan["section"] / CELL)
    lanes = [np.array(l["points"]).reshape(-1, 3)[:, [0, 2]] for l in net["lanes"] if "junction" not in l and len(l["points"]) > 3]
    every_lane = [np.array(l["points"]).reshape(-1, 3)[:, [0, 2]] for l in net["lanes"]]
    # Across a junction only those who go straight on wear a track. Everybody who turns takes a line of their own.
    straight = [l for l, row in zip(every_lane, net["lanes"]) if "junction" not in row or len(l) > 1 and np.dot(l[1] - l[0], l[-1] - l[-2]) > 0.85 * np.linalg.norm(l[1] - l[0]) * np.linalg.norm(l[-1] - l[-2])]
    lines = [(np.concatenate([l[:-1] for l in lanes]), np.concatenate([l[1:] for l in lanes]))]
    rows = plan["sections"]
    high = None
    if above:
        with np.load(above) as got: high = got["height"], got["at"], float(got["step"])
    where = [tuple(round(v / size) for v in row["at"]) for row in rows]
    def raw(at):
        """The photograph and the kinds of one section."""
        kind, file = np.full((n, n), -1, "i4"), photos / f"{at[0]}_{at[1]}.webp"
        for tri, k in zip(*sheet(town / f"s_{at[0]}_{at[1]}.glb.bin")): cv2.fillConvexPoly(kind, np.round((tri - (at[0] * size, at[1] * size)) / CELL * 16 - 8).astype("i4"), int(k), cv2.LINE_8, 4)
        return cv2.resize(np.asarray(Image.open(file).convert("RGB")), (n, n), interpolation=cv2.INTER_CUBIC) if file.is_file() else None, kind.astype("i1")
    def window(at):
        """A section with a rim of its neighbours."""
        wide, (i, j) = n + 2 * ROUND, at
        light, kind, have = np.zeros((wide, wide, 3), "u1"), np.full((wide, wide), -1, "i4"), np.zeros((wide, wide), bool)
        for a in (-1, 0, 1):
            for b in (-1, 0, 1):
                got = seen.get((i + a, j + b))
                if got is None: continue
                u, v = ROUND + a * n, ROUND + b * n
                to = tuple(slice(max(q, 0), min(q + n, wide)) for q in (v, u))
                of = tuple(slice(t.start - q, t.stop - q) for t, q in zip(to, (v, u)))
                kind[to] = got[1][of]
                if got[0] is not None: light[to], have[to] = got[0][of], True
        lin = (light / 255.0).astype("f4") ** 2.2
        if have.any() and not have.all(): lin[~have] = lin[have].mean(0)
        up = None
        if high:
            q = np.meshgrid(*(((o * size - ROUND * CELL + (np.arange(wide) + 0.5) * CELL) - high[1][k]) / high[2] for k, o in ((0, i), (1, j))))
            up = cv2.remap(high[0], q[0].astype("f4"), q[1].astype("f4"), cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)
        kind, clear = split(lin, kind, names, up)
        return lin, kind, clear & have
    def look(at): return usual(*window(at), names) if seen[at][0] is not None else np.zeros((len(names), 4), "f4")
    def one(row, at):
        if seen[at][0] is None: return row["id"], None
        lin, kind, clear = window(at)
        wide = len(kind)
        def middle(k):
            # What is usual changes from section to section without a step: each has its say in its middle.
            grid = np.zeros((5, 5, 4), "f4")
            for a in range(-2, 3):
                for b in range(-2, 3):
                    r = found.get((at[0] + a, at[1] + b))
                    if r is not None: grid[b + 2, a + 2] = [*r[k, :3] * r[k, 3], r[k, 3]]
            grid += np.array([*whole[k, :3] * 5, 5])
            t = ((np.arange(wide) + 0.5 - ROUND) / n + 1.5).astype("f4")
            q = cv2.remap(grid, *np.meshgrid(t, t), cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)
            return np.maximum(q[..., :3] / q[..., 3:], 0.01)
        made = own(lin, kind, clear, names, middle)
        # What no triangle covers is a house, and lies below it.
        none = kind < 0
        if none.any() and not none.all(): made[none] = spread(made, ~none, (2, 8))[none]
        made = made[ROUND:-ROUND, ROUND:-ROUND]
        made = cv2.resize(made, (pixels, pixels), interpolation=cv2.INTER_AREA)
        inner = kind[ROUND:-ROUND, ROUND:-ROUND]
        inner = inner[inner.shape[0] // pixels // 2::inner.shape[0] // pixels, inner.shape[1] // pixels // 2::inner.shape[1] // pixels] if inner.shape[0] >= pixels else cv2.resize(inner, (pixels, pixels), interpolation=cv2.INTER_NEAREST)
        # A sixteenth of it tells how bright each kind is.
        return row["id"], (made.astype("f2"), inner[::4, ::4], made[::4, ::4], driven(straight, inner, names, *at, size, pixels))
    def written(made, far):
        out = io.BytesIO()
        rgb = (np.clip(made.astype("f4"), 0, 1) ** (1 / 2.2) * 255 + 0.5).astype("u1")
        Image.fromarray(rgb if far.min() == 255 else np.dstack([rgb, far])).save(out, "WEBP", quality=72, method=6, exact=True)
        return out.getvalue()
    blob, index = b"", {}
    cv2.setNumThreads(1)
    with ThreadPoolExecutor(4) as pool:
        seen = dict(zip(where, pool.map(raw, where)))
        found = dict(zip(where, pool.map(look, where)))
        every = np.array(list(found.values()))
        whole = np.concatenate([(every[..., :3] * every[..., 3:]).sum(0) / np.maximum(every[..., 3:].sum(0), 1), every[..., 3].sum(0)[:, None]], -1)
        whole[whole[:, 3] < 1, :3] = 0.2
        got = [(row, name, data) for row, (name, data) in zip(rows, pool.map(one, rows, where)) if data]
        kind, light = np.concatenate([data[1].ravel() for _, _, data in got]), np.concatenate([data[2].reshape(-1, 3) for _, _, data in got])
        white = balance({name: np.median(light[kind == k], 0) for k, name in enumerate(names) if (kind == k).sum() > 20}, known).astype("f4")
        tones = {name: np.median((light * white)[kind == k], 0) for k, name in enumerate(names) if (kind == k).sum() > 20}
        light = (light * white).mean(-1)
        middles = {name: float(np.median(light[kind == k])) for k, name in enumerate(names) if (kind == k).sum() > 20}
        light = exposure(middles, {k: float(np.mean(v)) for k, v in (known or {}).items()})
        first = next((k for k, v in (known or {}).items() if np.size(v) == 3 and k in middles), None)
        for k, v in (known or {}).items():
            if np.size(v) == 3 and k != first and k in tones: light[k] = [round(float(x), 3) for x in np.asarray(v, float) / np.maximum(tones[k], 1e-3)]
        for row, name, data in zip(*zip(*[(r, n) for r, n, _ in got]), pool.map(lambda d: written(d[0] * white, d[3]), [d for _, _, d in got])):
            index[name] = [len(blob), len(data), turns(town, lines, *(round(v / size) for v in row["at"]), size)]
            blob += data
    (town / "colours.bin").write_bytes(blob)
    (town / "colours.json").write_text(json.dumps(dict(pixels=pixels, section=size, light=light, sections=index), separators=(",", ":")) + "\n")
    return dict(sections=len(index), bytes=len(blob), middles={k: round(v, 3) for k, v in middles.items()}, light=light)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("town"); parser.add_argument("photos"); parser.add_argument("above", nargs="?"); parser.add_argument("--pixels", type=int, default=256)
    parser.add_argument("--known", nargs="*", default=[], metavar="KIND=LIGHT")
    args = parser.parse_args()
    print(json.dumps(coloured(args.town, args.photos, args.above, args.pixels, {k: [float(n) for n in v.split(",")] for k, v in (one.split("=") for one in args.known)})))
