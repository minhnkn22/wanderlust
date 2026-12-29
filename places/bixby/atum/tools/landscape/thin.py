#!/usr/bin/env python3
"""A survey of what grows (growth.py), kept only where somebody comes: python3 thin.py GROWTH.json --roadside ROADSIDE.json --keep 640 --out FOLDER

A survey has a byte for every cell of the whole ground, and a game holds all of it in memory although scrub and ferns are only ever drawn within some
hundred metres of the eye. For a road through a wide country that is twenty megabytes a stretch of which a fifth is ever read. This writes the same
survey as version 3: the ground in squares of `cells` cells, and only those squares within `keep` metres of the lines that somebody travels. The
trees stay, all of them: they are seen from far off and weigh little.

OUT.bin of version 3, deflated: one byte for every square, row by row, 1 where it is kept; then for every kept square in that order its scrub
(cells x cells bytes), its colours (cells/2 x cells/2 x 4) and, with `under`, its cover (cells/2 x cells/2); then the trees as before. The sheet
says {"blocks": {"cells", "across", "down", "kept"}} besides what it said. planting/growth.gd reads both versions.

`--roadside` takes the edges of a sheet of streets/roadside.gd; `--line` a JSON list of [x, z] in the survey's own metres. Needs numpy.
"""
import argparse
import json
import zlib
from pathlib import Path

import numpy as np

TREE = 6


def kept(lines, at, step, cells, across, down, keep):
    """Which squares lie within `keep` metres of a point of the lines: [down, across] of bool."""
    out = np.zeros((down, across), bool)
    wide = cells * step
    reach = int(np.ceil(keep / wide)) + 1
    seen = set()
    for x, z in lines:
        seen.add((int((x - at[0] + step * 0.5) // wide), int((z - at[1] + step * 0.5) // wide)))
    for bx, bz in seen:
        for j in range(max(bz - reach, 0), min(bz + reach + 1, down)):
            for i in range(max(bx - reach, 0), min(bx + reach + 1, across)):
                # From the square that has a point to this one: a little more than from the point itself.
                dx = max(abs(i - bx) - 1, 0) * wide
                dz = max(abs(j - bz) - 1, 0) * wide
                if dx * dx + dz * dz <= keep * keep: out[j, i] = True
    return out


def thin(sheet, data, lines, keep, cells=32):
    """The sheet and bytes of version 3 out of those of version 2 (not deflated)."""
    if sheet.get("version") != 2: raise SystemExit("Only a survey of version 2 can be thinned")
    if cells % 2: raise SystemExit("cells must be even")
    columns, rows = int(sheet["columns"]), int(sheet["rows"])
    if not columns: return sheet, data
    n = columns * rows
    hc, hr = columns // 2, rows // 2
    shaded = bool(sheet.get("under"))
    high = np.frombuffer(data, "u1", n).reshape(rows, columns)
    tone = np.frombuffer(data, "u1", hc * hr * 4, n).reshape(hr, hc, 4)
    trees_at = n + hc * hr * 4
    trees = data[trees_at:trees_at + int(sheet["trees"]) * TREE * 4]
    cover = np.frombuffer(data, "u1", hc * hr, trees_at + len(trees)).reshape(hr, hc) if shaded else None
    across, down = -(-columns // cells), -(-rows // cells)
    keeps = kept(lines, sheet["at"], float(sheet["step"]), cells, across, down, keep)
    # Up to whole squares: the scrub with none, the colours with those of the last cell that has any, as the game asked for them before.
    full = np.zeros((down * cells, across * cells), "u1")
    full[:rows, :columns] = high
    half = cells // 2
    jj = np.minimum(np.arange(down * half), hr - 1)
    ii = np.minimum(np.arange(across * half), hc - 1)
    tones = tone[jj][:, ii]
    covers = None
    if shaded:
        covers = np.zeros((down * half, across * half), "u1")
        covers[:hr, :hc] = cover
    parts = [keeps.astype("u1").tobytes()]
    a, b, c = [], [], []
    for j, i in zip(*np.nonzero(keeps)):
        a.append(full[j * cells:(j + 1) * cells, i * cells:(i + 1) * cells].tobytes())
        b.append(tones[j * half:(j + 1) * half, i * half:(i + 1) * half].tobytes())
        if shaded: c.append(covers[j * half:(j + 1) * half, i * half:(i + 1) * half].tobytes())
    # Kind by kind, as the game holds them, so that it cuts three times and copies nothing.
    out = b"".join(parts + a + b + c) + trees
    more = dict(sheet)
    more.update({"version": 3, "bytes": len(out), "blocks": {"cells": cells, "across": across, "down": down, "kept": int(keeps.sum())}})
    return more, out


def main():
    ask = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ask.add_argument("sheet")
    ask.add_argument("--roadside")
    ask.add_argument("--line")
    ask.add_argument("--keep", type=float, default=640.0)
    ask.add_argument("--cells", type=int, default=32)
    ask.add_argument("--out", required=True)
    args = ask.parse_args()
    path = Path(args.sheet)
    sheet = json.loads(path.read_text())
    lines = []
    if args.roadside:
        for edge in json.loads(Path(args.roadside).read_text()).get("edges", []):
            p = edge["points"]
            lines += [(p[k], p[k + 2]) for k in range(0, len(p), 4)]
    if args.line: lines += [tuple(p) for p in json.loads(Path(args.line).read_text())]
    if not lines: raise SystemExit("No line to keep the survey along: --roadside or --line")
    data = zlib.decompress(path.with_name(sheet["file"]).read_bytes())
    more, out = thin(sheet, data, lines, args.keep, args.cells)
    to = Path(args.out)
    to.mkdir(parents=True, exist_ok=True)
    (to / sheet["file"]).write_bytes(zlib.compress(out, 9))
    (to / path.name).write_text(json.dumps(more) + "\n")
    print("%s: %.1f MB to %.1f MB, %d of %d squares" % (path.parent.name, len(data) / 1e6, len(out) / 1e6, more.get("blocks", {}).get("kept", 0), more.get("blocks", {}).get("across", 0) * more.get("blocks", {}).get("down", 0)))


if __name__ == "__main__":
    main()
