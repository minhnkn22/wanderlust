"""The fronts of Bush Street between Mason and Powell, and half a block on: row.py ATUM THIS_FOLDER TOWN OUT

Takes the fronts that the built town knows (TOWN/buildings.json), the pavement's height from heights.npz and the region's
style.json, and has Atum World's tools/houses/row.py draw every house: OUT/row.glb.gz.bin (a GLB, gzipped), OUT/row.png (the palettes) and OUT/row.json (which windows are
lit, the colours). The fronts stand 0.32 m before the town's boxes, which outlines.py cut back by as much.
"""
import json
import sys
from pathlib import Path

import numpy as np

atum, folder, town, out = (Path(p) for p in sys.argv[1:5])
sys.path.insert(0, str(atum))
from tools.houses import row
from tools.kerbside.mesh import Mesh, write

REACH = 175.0       # metres east and west of the town's middle: the block, the two crossings and a few houses beyond
style = json.loads((folder / "style.json").read_text())
got = np.load(folder / "heights.npz")
grid, (gx, gz), step = got["height"], got["at"], float(got["step"])


def ground(x, z):
    u, v = (x - gx) / step, (z - gz) / step
    i, j = int(np.clip(np.floor(u), 0, grid.shape[1] - 2)), int(np.clip(np.floor(v), 0, grid.shape[0] - 2))
    s, t = u - i, v - j
    return float(grid[j, i] * (1 - s) * (1 - t) + grid[j, i + 1] * s * (1 - t) + grid[j + 1, i] * (1 - s) * t + grid[j + 1, i + 1] * s * t)


fronts = []
for b in json.loads((town / "buildings.json").read_text()):
    for i, (ax, az, bx, bz, street) in enumerate(b["fronts"]):
        if street != "Bush Street" or max(abs(ax), abs(bx)) > REACH: continue
        a, c = np.array([ax, az]), np.array([bx, bz])
        along = (c - a) / np.linalg.norm(c - a)
        n = np.array([-along[1], along[0]])           # towards the street
        # The pavement 1.6 m before the wall, a kerb's height above the road's survey.
        ya, yb = (ground(*(p + n * 1.6)) + 0.1 for p in (a, c))
        fronts.append(dict(id=f"{b['id']}#{i}", a=[ax, az], b=[bx, bz], height=b["top"] - max(ya, yb) if b.get("top") else b["height"], use=b.get("use"), ya=ya, yb=yb))
style["fixed"] = {k: v for k, v in style.get("fixed", {}).items() if k != "about"}
houses = row.plans(fronts, {k: v for k, v in style.items() if k not in ("about", "colours", "plain")}, seed=775)
mesh, near = Mesh(), Mesh()
palettes = [k for k in style["colours"] if k != "about"]
marks = row.build(mesh, houses, palettes=palettes, near=near)
out.mkdir(parents=True, exist_ok=True)
import gzip
plain = out / "row.glb"
from tools.kerbside.mesh import plain as fold
flat = {k: v for k, v in style.get("plain", {}).items() if k != "about"}
write(plain, {name: [(k, *v, None) for k, v in fold(one.merged(), flat).items()] for name, one in (("row", mesh), ("near", near)) if one.triangles()})
# Flat faces repeat their normals and corners: packed, the file is a sixth. The scene unpacks it.
(out / "row.glb.gz.bin").write_bytes(gzip.compress(plain.read_bytes(), 9, mtime=0))
plain.unlink()
size = (out / "row.glb.gz.bin").stat().st_size
# The picture that "paint" points into: a column for each part of row.PAINTED, a row for each palette.
from PIL import Image


def rgb(text): return tuple(int(text[i:i + 2], 16) for i in (1, 3, 5))
def toned(c, by): return tuple(int(v * by) for v in c)


picture = Image.new("RGB", (len(row.PAINTED), len(palettes)))
for j, name in enumerate(palettes):
    wall, trim, band, roof, *more = (rgb(c) for c in style["colours"][name])
    parts = {"wall": wall, "trim": trim, "band": band, "roof.bay": roof, "door": toned(band, 0.7), "shop.frame": band, "garage": toned(trim, 0.72),
             "window.frame": more[0] if more else trim, "awning": more[1] if len(more) > 1 else band}
    for i, part in enumerate(row.PAINTED): picture.putpixel((i, j), parts[part])
picture.save(out / "row.png")
(out / "row.json").write_text(json.dumps(dict(
    about="The fronts of Bush Street, written by sources/streets/sf_bush/row.py: in the town's metres. The finish `paint` points into row.png: a column for each of `parts`, a row for each of `palettes`.",
    palettes=palettes, parts=list(row.PAINTED),
    houses={h["id"]: dict(palette=h["palette"], door=np.round(marks[h["id"]]["door"], 2).tolist() if "door" in marks[h["id"]] else None, floors=len(h["plan"]["floors"])) for h in houses},
    garages=[g for m in marks.values() for g in m.get("garages", [])],
    lit=[w[:5] for m in marks.values() for w in m["windows"] if w[5]]), separators=(",", ":")))
print(f"{len(houses)} fronts, {mesh.triangles()} triangles far and {near.triangles()} near, {size // 1024} KB")
