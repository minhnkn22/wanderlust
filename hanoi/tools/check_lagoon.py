"""Measure the packed salt lagoon and optionally a rendered lagoon-posts view.

    python3 tools/check_lagoon.py [--game game] [--frame build/views/lagoon-posts.png]

The shader calculation here stops before lighting, reflections and tone mapping.
The optional frame test uses wide bands around the photographed colours.
"""
import argparse
import colorsys
import json
from pathlib import Path
import sys

import numpy as np

HERE = Path(__file__).resolve().parents[1]
ZONES = ("shallow", "shelf_mid", "deep")


def read(path):
    return json.loads(path.read_text())


def triangles(path):
    """The lagoon surface with its water depths, in the ground writer's packed layout."""
    data = path.read_bytes()
    size = int.from_bytes(data[12:16], "little")
    book = json.loads(data[20:20+size])

    def array(i):
        a = book["accessors"][i]
        view = book["bufferViews"][a["bufferView"]]
        kind = {5126: "<f4", 5125: "<u4", 5123: "<u2"}[a["componentType"]]
        width = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[a["type"]]
        start = 28 + size + view.get("byteOffset", 0) + a.get("byteOffset", 0)
        return np.frombuffer(data, kind, a["count"]*width, start).reshape(-1, width)

    parts = []
    for mesh in book["meshes"]:
        for part in mesh["primitives"]:
            if book["materials"][part["material"]]["name"] != "lagoon": continue
            at = part["attributes"]
            rows = np.c_[array(at["POSITION"]), array(at["TEXCOORD_0"])[:, 1]]
            parts.append(rows[array(part["indices"]).reshape(-1, 3)])
    return np.vstack(parts).astype(float)


def distance(camera, faces, zone, level):
    """Median optical path in metres, Snell's law on a flat surface as in still.gdshader."""
    x, y, x1, y1 = zone["box"]
    grid = (np.arange(9) + .5) / 9
    rays = camera.sight(np.stack(np.meshgrid(x + (x1-x)*grid, y + (y1-y)*grid), -1).reshape(-1, 2))
    if np.any(rays[:, 1] >= 0) or not np.allclose(faces[:, :, 1], level, atol=.001):
        raise ValueError("Expected lagoon under camera and a level surface")
    points = camera.place + rays * ((level - camera.place[1]) / rays[:, 1:2])
    a, b, c = faces.transpose(1, 0, 2)
    u, v = (b-a)[:, ::2], (c-a)[:, ::2]
    w = points[:, None, ::2] - a[None, :, ::2]

    def cross(r, s):
        return r[..., 0]*s[..., 1] - r[..., 1]*s[..., 0]

    det = cross(u, v)
    det[abs(det) < 1e-10] = np.nan
    beta, gamma = cross(w, v)/det, cross(u, w)/det
    covers = (beta >= -1e-6) & (gamma >= -1e-6) & (beta+gamma <= 1.000001)
    if not covers.any(1).all(): raise ValueError("Lagoon missing at a measurement point")
    i = covers.argmax(1)
    j = np.arange(len(i))
    deep = a[i, 3] + beta[j, i]*(b-a)[i, 3] + gamma[j, i]*(c-a)[i, 3]
    if np.min(deep) <= 0: raise ValueError("Dry lagoon at a measurement point")
    downward = np.sqrt(1 - .75**2 * (1-rays[:, 1]**2))
    return np.median(deep * (1/downward + 1.25))


def colour(record, length):
    """Linear bed and body colours. A neutral sand sample with no caustic."""
    def linear(key):
        v = np.asarray(key)
        if v.shape != (3,) or not np.all((0 <= v) & (v <= 1)):
            raise ValueError("Water colour outside sRGB")
        return np.where(v <= .04045, v/12.92, ((v+.055)/1.055)**2.4)

    loss = np.asarray(record["loss"])
    if not np.isfinite(loss).all() or not loss[0] > loss[1] > loss[2] > 0:
        raise ValueError("Check lagoon attenuation from red to blue")
    through = np.exp(-length[:, None] * loss)
    lit = .8 * linear(record["bed"]["tone"]) * through + linear(record["body"]) * (1 - through)
    return np.where(lit <= .0031308, 12.92*lit, 1.055*lit**(1/2.4) - .055) * 255


def pixels(path, measured):
    from PIL import Image
    image = np.asarray(Image.open(path).convert("RGB"))
    ratio = np.array(image.shape[1::-1]) / measured["size"]
    if abs(ratio[0] - ratio[1]) > .002: raise ValueError("Use the lagoon-posts camera and aspect")
    rgb = []
    for name in ZONES:
        x, y, x1, y1 = np.rint(np.tile(ratio, 2)*measured["tones"][name]["box"]).astype(int)
        rgb.append(np.median(image[y:y1, x:x1], axis=(0, 1)))
    return np.asarray(rgb)


def inspect(rgb, source, bands, tag):
    def hue(values):
        return np.array([colorsys.rgb_to_hsv(*row)[0]*360 for row in values])
    error = abs(rgb-source).mean()
    contrast = rgb[0, 1]-rgb[-1, 1]
    print(tag, np.rint(rgb).astype(int).tolist(), "hue", np.rint(hue(rgb)).astype(int),
          "mean absolute channel error", round(error, 2))
    if not np.isfinite(rgb).all() or abs(hue(rgb)-hue(source)).max() > bands["hue_degrees"]:
        raise ValueError("Check the hue of the salt lagoon")
    if contrast < bands["green_fall"] or error > bands["mean_rgb"]:
        raise ValueError("Check the shelf and the darker blue beyond")


def check(game, frame=None):
    sys.path.insert(0, str(game.resolve().parent / "atum"))
    from tools.vehicles.photos import Camera
    study = read(HERE / "research/lagoon_optics.json")
    measured = read(HERE / "research/lagoon.json")
    water = read(game / "data/surfaces.json")["water"]["lagoon"]
    faces = triangles(game / "data/ground/shores.glb.bin")
    camera = Camera.from_view(measured["camera"], measured["size"])
    samples = [measured["tones"][name] for name in ZONES]
    source = np.asarray([row["rgb"] for row in samples])
    lengths = np.array([distance(camera, faces, zone, water["level"]) for zone in samples])
    print("water paths", lengths.round(2), "m")
    if not np.allclose(lengths, study["path_m"], atol=study["path_tolerance_m"]):
        raise ValueError("Recheck the three zones against the built shelf")
    inspect(colour(water, lengths), source, study["neutral"], "neutral bed")
    if frame: inspect(pixels(frame, measured), source, study["frame"], "render")
    print("Lagoon optics OK")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--game", type=Path, default=HERE / "game")
    parser.add_argument("--frame", type=Path)
    args = parser.parse_args()
    check(args.game, args.frame)
