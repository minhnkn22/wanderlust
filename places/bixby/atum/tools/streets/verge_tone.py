"""The colour of a road's verge out of the aerial photograph, place by place: python3 -m tools.streets.verge_tone SHEET.json PLAN.json

The gravel and dirt beside a road is pale where the country is dry and dark where it is damp or red earth, and one tone for a whole road is a false
note in every picture. The photograph knows it: this reads the strip just beyond the asphalt's edge, every `each` metres along each edge of what
tools/streets/roadside.py wrote, and writes into the same sheet how the verge's tone is to be multiplied there. `streets/roadside.gd` gives each of
its squares the nearest of them: the same material and shader, other numbers.

PLAN.json, files from its folder:

  photo    the photograph that tools/measuring/aerial.py made, with infrared as its fourth band if it has one: plants are left out by it
  ground   what tools/landscape/colour.py made of the same photograph on the same grid. The verge is level, so the sun's slant that colour.py divides
           out is none there, and what is left is how bright that picture is beside the photograph: the middle of ground over photograph where
           colour.py changed nothing else, 6 to 14 m beyond the edge. Without it `gain`
  gain     how much brighter the ground is to be than the photograph, if there is no `ground`: 1
  area     {"at": [x, z]}: the metres of the photograph's first pixel's corner. step: metres a pixel
  looks    [150, 130, 100]: what the verge looks like with the tone that the place gives it, sRGB in even light. The tints are what the photograph
           has, over this
  beyond   [1.5, 4.0]: metres beyond the asphalt that are read. A photograph may lie a few metres off, and nearer than this it may be asphalt
  each     200: metres of edge that have a tint of their own. Less is the photograph's noise, cars and shadows
  least    40: pixels of bare, lit ground that a tint wants. With fewer the place has none, and takes its neighbour's
  green    [0.15, 0.35]: how much stronger infrared is than red, (infrared - red) / (infrared + red). Below the first a pixel is bare, and a place
           that has `least` of those takes its tone from them alone. Above the second it is leaves and never counts. Between them is dry grass and
           weeds in the gravel, which is what a verge is where nothing is bare
  bounds   [0.5, 1.7]: no verge darker or brighter than this, of how bright `looks` is. Its hue stays

The sheet gets "tints": {"looks": [...], "at": [x, z, r, g, b, ...]}, linear factors. Shadows of trees and banks, cars and what grows are left out
as far as they can be told: pixels darker than a third of the middle of their edge, those that are bluer than red, and those that infrared calls green. Under a closed wood
nothing is left, and the verge there has the tone of the nearest open place. Needs numpy, scipy and Pillow.
"""
import json
import sys
from pathlib import Path

import numpy as np
from scipy import ndimage

# How bright the eye finds red, green and blue.
LIGHT = np.array([0.2126, 0.7152, 0.0722])
USUAL = {"gain": 1.0, "step": 1.0, "looks": [150, 130, 100], "beyond": [1.5, 4.0], "each": 200.0, "least": 40, "green": [0.15, 0.35], "bounds": [0.5, 1.7]}


def linear(v): return np.where(v <= 0.04045, v / 12.92, ((v + 0.055) / 1.055) ** 2.4)


def _read(picture, at, step, x, z):
    """The pixels under metres x, z, and which of them the picture has."""
    column, row = np.floor((x - at[0]) / step).astype(int), np.floor((z - at[1]) / step).astype(int)
    inside = (column >= 0) & (row >= 0) & (column < picture.shape[1]) & (row < picture.shape[0])
    return picture[np.clip(row, 0, picture.shape[0] - 1), np.clip(column, 0, picture.shape[1] - 1)], inside


def _strip(points, near, far, step):
    """Metres beyond the edge, `near` to `far` from it at every point: x and z, [points, steps]. Beyond is to the right of the way the points run."""
    way = np.gradient(points[:, [0, 2]], axis=0)
    way /= np.maximum(np.linalg.norm(way, axis=1, keepdims=True), 1e-6)
    out = np.stack([-way[:, 1], way[:, 0]], 1)
    off = np.arange(near, far + 1e-6, step)
    return points[:, None, 0] + out[:, None, 0] * off, points[:, None, 2] + out[:, None, 1] * off


def tints(sheet, photo, plan, ground=None):
    """[x, z, r, g, b, ...] for the sheet's edges. `photo` and `ground` are arrays of bytes, rows by columns by bands."""
    plan = {**USUAL, **plan}
    at, step = plan["area"]["at"], plan["step"]
    looks = linear(np.array(plan["looks"], float) / 255)
    edges = [np.array(e["points"], float).reshape(-1, 4) for e in sheet.get("edges", [])]
    edges = [e for e in edges if len(e) >= 3]
    gain = plan["gain"]
    if ground is not None:
        # Where colour.py only divided the light out and scaled, far enough from the road that it did not fill the place from elsewhere.
        ratios = []
        for e in edges:
            x, z = _strip(e, 6.0 + plan["beyond"][1], 14.0 + plan["beyond"][1], 2 * step)
            seen, inside = _read(photo, at, step, x, z)
            made, _ = _read(ground, at, step, x, z)
            a, b = linear(seen[..., :3] / 255).mean(-1), linear(made[..., :3] / 255).mean(-1)
            ok = inside & (a > 0.02) & (b > 0.02)
            ratios.append((b / np.maximum(a, 1e-4))[ok])
        ratios = np.concatenate(ratios) if ratios else np.array([])
        if len(ratios) >= 100: gain = float(np.median(ratios))
    out, lost = [], 0
    for e in edges:
        x, z = _strip(e, plan["beyond"][0], plan["beyond"][1], step)
        # No verge, no tone: where a bridge or a side road begins the sheet has none.
        there = e[:, 3:4] >= plan["beyond"][0] + 0.5
        seen, inside = _read(photo, at, step, x, z)
        colour = linear(seen[..., :3] / 255)
        bright = colour.mean(-1)
        ok = inside & there
        if ok.any(): ok &= bright > max(float(np.median(bright[ok])) / 3, 0.01)
        # What is burnt out has no hue, and what is bluer than it is red is shade, water or asphalt: earth never is.
        ok &= (seen[..., :3].max(-1) < 250) & (colour[..., 2] < colour[..., 0])
        if seen.shape[-1] > 3:
            infra = linear(seen[..., 3] / 255)
            leaves = (infra - colour[..., 0]) / (infra + colour[..., 0] + 1e-4)
            ok &= leaves < plan["green"][1]
            bare = ok & (leaves < plan["green"][0])
        else: bare = ok
        # Points lie some two metres apart: so many of them are `each` metres.
        apart = float(np.median(np.linalg.norm(np.diff(e[:, [0, 2]], axis=0), axis=1))) or 1.0
        many = max(2, round(plan["each"] / apart))
        for first in range(0, len(e), many):
            part = slice(first, min(first + many, len(e)))
            mid = e[part][len(e[part]) // 2]
            good = bare[part] if bare[part].sum() >= plan["least"] else ok[part]
            if good.sum() < plan["least"]:
                lost += 1
                continue
            tone = np.median(colour[part][good], axis=0) * gain
            # As bright as the bounds allow, in its own hue: a photograph of the air is stretched most where it is brightest.
            tone *= np.clip(tone @ LIGHT, plan["bounds"][0] * (looks @ LIGHT), plan["bounds"][1] * (looks @ LIGHT)) / max(float(tone @ LIGHT), 1e-4)
            out += [round(float(mid[0]), 1), round(float(mid[2]), 1)] + [round(float(v), 3) for v in tone / looks]
    return out, gain, lost


def main(sheet_file, plan_file):
    from PIL import Image
    Image.MAX_IMAGE_PIXELS = None
    plan = json.loads(Path(plan_file).read_text())
    folder = Path(plan_file).parent
    sheet = json.loads(Path(sheet_file).read_text())
    photo = np.asarray(Image.open(folder / plan["photo"]))
    ground = np.asarray(Image.open(folder / plan["ground"])) if plan.get("ground") else None
    found, gain, lost = tints(sheet, photo, plan, ground)
    sheet["tints"] = {"looks": plan.get("looks", USUAL["looks"]), "at": found}
    Path(sheet_file).write_text(json.dumps(sheet, separators=(",", ":")))
    rows = np.array(found).reshape(-1, 5)
    middle = np.median(rows[:, 2:], axis=0) if len(rows) else np.ones(3)
    print(f"{sheet_file}: {len(rows)} tints, {lost} places without one, the ground {gain:.2f} of the photograph, in the middle {middle.round(2).tolist()}, "
          f"from {rows[:, 2:].min(0).round(2).tolist() if len(rows) else []} to {rows[:, 2:].max(0).round(2).tolist() if len(rows) else []}")


if __name__ == "__main__":
    if len(sys.argv) != 3: raise SystemExit(__doc__)
    main(*sys.argv[1:])
