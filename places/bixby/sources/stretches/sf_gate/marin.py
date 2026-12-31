"""Fit the far end of the landmark to the mapped highway and the hills the player actually sees.

The cable, towers and main span keep their laser frame. See README.md for the
distinction between highway observations, structural dimensions and estimates.
"""

import json
import os
from pathlib import Path
import sys
import zlib

import numpy as np

HERE = Path(__file__).resolve().parent
PLACE = HERE.parents[2]
FORT = PLACE / "game/data/story/sf_fort"
sys.path.insert(0, os.environ.get("ATUM", str(PLACE / "atum")))
from tools.landscape.heights import unpack  # noqa: E402
from tools.streets.suspension import Approach  # noqa: E402


def highway():
    """Mean of both carriageways in the laser frame. s points north, t east."""
    frame = json.loads((HERE / "frame.json").read_text())
    origin = np.asarray(frame["south_tower_lonlat"])
    north = np.asarray(frame["axis"])
    across = np.array([north[1], -north[0]])
    ways = json.loads(zlib.decompress((PLACE / "sources/through/lane_ways.bin").read_bytes()))["ways"]

    def way(key):
        path = ways[str(key)]["geometry"]
        points = np.array([[p["lon"], p["lat"]] for p in path])
        return (points - origin) * frame["metres"] @ np.column_stack([north, across])

    up = way(1557712986)
    down = np.vstack([way(1557712987)[::-1], way(1321812310)[::-1][1:]])
    if not all(np.all(np.diff(line[:, 0]) > 0) for line in (up, down)):
        raise ValueError("Check the north approach way directions")
    start = round(float((up[0, 0] + down[0, 0]) / 2), 3)
    end = round(float((up[-1, 0] + down[-1, 0]) / 2), 3)
    # Work from the straight portion to remove the lane centre's small bias
    # against the axis defined by the two measured towers.
    stations = np.r_[np.arange(1830.0, end - 5, 12.0), end]
    midpoint = sum(np.interp(stations, *path.T) for path in (up, down)) / 2
    return start, np.column_stack([stations, midpoint - midpoint[0]]).round(3)


def terrain_fit(sheet):
    """Sample the installed distant mesh, allowing either cell diagonal."""
    model = json.loads((FORT / "place.json").read_text())["bridge"]
    base = FORT / "fort_point"
    grid = json.loads((base / "far.json").read_text())
    heights, _ = unpack(grid, (base / grid["file"]).read_bytes())
    turn = Approach(sheet["deck"], np.asarray(sheet["cable"]["saddles"]))
    angle = np.deg2rad(model["bearing"])
    c, s = np.cos(angle), np.sin(angle)
    ox, _, oz = model["at"]

    def ground(lo, hi, half):
        station, side = np.meshgrid(np.linspace(lo, hi, 9), np.linspace(-half, half, 7))
        pts = np.column_stack([side.ravel(), np.zeros(side.size), -station.ravel()])
        turn.fit(pts)
        i = (ox + c * pts[:, 0] + s * pts[:, 2] - grid["x"]) / grid["cell"]
        j = (oz - s * pts[:, 0] + c * pts[:, 2] - grid["z"]) / grid["cell"]
        x, z = np.floor(i).astype(int), np.floor(j).astype(int)
        u, v = i - x, j - z
        a, b = heights[z, x], heights[z, x + 1]
        d, e = heights[z + 1, x], heights[z + 1, x + 1]
        crease = a - b - d + e
        plane = a + u * (b - a) + v * (d - a)
        return plane + np.minimum(crease * np.minimum(u, v), crease * np.maximum(u + v - 1, 0))

    return ground


def land(sheet):
    """Replace the provisional north supports. Keep the foreground unchanged."""
    start, trace = highway()
    deck = sheet["deck"]
    end = float(trace[-1, 0])
    deck["ends"][1] = end
    deck["approach_offsets"] = [[deck["ends"][0], 0.0]] + trace.tolist()
    # The laser line ends on the approach, at 71.14 m. The road reaches
    # the upper bench at about 74 m in the finer elevation survey.
    bench = json.loads((HERE / "marin_elevation.json").read_text())["samples"]
    height = float(round(np.median(np.asarray(bench)[2:5, 2])))
    deck["line"].append([end, height])
    terrain = terrain_fit(sheet)

    def foot(lo, hi, half):
        return float(np.floor(terrain(lo, hi, half).min() - 1.0))

    def level(s):
        return float(np.interp(s, *np.array(deck["line"]).T))

    first = sheet["pylons"][-1]
    first["foot"] = foot(*first["s"], first["half"])
    last = dict(first, s=[start - 4.5, start + 4.5], top=74.5)
    last["foot"] = foot(*last["s"], last["half"])
    sheet["pylons"].append(last)
    lo, hi = first["s"][1], last["s"][0]
    sheet["anchorages"].append(dict(s=[lo, hi], foot=foot(lo, hi, 19.8),
                                    top=65.0, half=19.8, lifts=3.0))
    sheet["cable"]["tails"][-1] = [hi - 14.0, 40.0]

    # The District records five truss spans and four steel support frames.
    # Space them by length around the bend, using the old axis for stations.
    path = np.vstack([[start, 0.0], trace])
    metres = np.r_[0.0, np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]
    supports = np.interp(np.arange(1, 6) * (175 * .3048), metres, path[:, 0]).round(3)
    for s in supports[:4].tolist():
        bottom = foot(s - 1.5, s + 1.5, deck["truss"]["half"] + 1.5)
        sheet["bents"].append(dict(s=s, foot=bottom))
    # The last joint and the transition onto the highway fill are inferred.
    joint = float(supports[-1])
    for a, b, high in [(joint - 2, joint + 2, level(joint) - 6.7), (end - 12, end, height - .8)]:
        sheet["anchorages"].append(dict(s=[a, b], half=14.4, foot=foot(a, b, 14.4), top=round(high, 2)))
