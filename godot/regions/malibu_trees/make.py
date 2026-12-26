"""The trees along Pacific Coast Highway where a laser saw them, from the surveys to the files in this folder:

    PATH=venv/bin:$PATH python3 make.py WORK ATUM_WORLD PROJECT/data

ATUM_WORLD is a checkout of the engine. WORK keeps what was downloaded and may be empty: 40 million laser points pass through and leave 6 MB, the aerial photograph 10.
PROJECT/data is that of a native build, whose hills they stand on. survey.json says what is asked for and which kind of tree stands for what.
Needs numpy, scipy, shapely, Pillow, rasterio and laspy. docs/godot-trees.md says what is measured and what is not.
"""
import json
import subprocess
import sys
import zlib
from pathlib import Path

import numpy as np
from PIL import Image

HERE = Path(__file__).resolve().parent
REGIONS = HERE.parent
FRAME = json.loads((REGIONS / "malibu_beach/photo.json").read_text())["frame"]


def hillside(atum):
    """The neighbour's make.py, which knows the photograph and reads the game's hills."""
    sys.path.insert(0, str(REGIONS / "malibu_hillside"))
    sys.path.insert(0, str(REGIONS / "malibu_fronts"))
    import importlib.util
    spec = importlib.util.spec_from_file_location("hillside", REGIONS / "malibu_hillside/make.py")
    module = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(module)
    return module


def photograph(neighbour, work, atum):
    """The aerial photograph of the neighbours, a metre a spot, with its infrared."""
    (work / "aerial.json").write_text(json.dumps({"photo": [neighbour.NAIP.format(k) for k in ("se", "sw")], "sign": "https://planetarycomputer.microsoft.com/api/sas/v1/token/naip", "frame": FRAME, "area": neighbour.AREA,
                                                  "step": 1, "bands": [1, 2, 3, 4]}))
    subprocess.run([sys.executable, str(atum / "tools/measuring/aerial.py"), "aerial.json", "aerial.png"], cwd=work, check=True)


def green(photo, out):
    """The photograph as growth.py wants it: colours, and in alpha how green it is there, out of the infrared."""
    raw = np.asarray(Image.open(photo))
    line = lambda v: np.where(v <= 0.04045, v / 12.92, ((v + 0.055) / 1.055) ** 2.4).astype("f4")
    red, infra = (line(raw[..., k].astype("f4") / 255) for k in (0, 3))
    alpha = np.clip(((infra - red) / (infra + red + 1e-4) - 0.0) / 0.5, 0, 1)
    Image.fromarray(np.dstack([raw[..., :3], np.rint(alpha * 255).astype("u1")])).save(out)


def main(work, atum, data):
    work, atum, data = Path(work).resolve(), Path(atum).resolve(), Path(data).resolve()
    work.mkdir(parents=True, exist_ok=True)
    sys.path.insert(0, str(atum))
    from tools.landscape import growth, heights, ways
    survey, neighbour = json.loads((HERE / "survey.json").read_text()), hillside(atum)
    line = json.loads((REGIONS / "malibu_highway/plan.json").read_text())["line"]
    run = lambda *words: subprocess.run([sys.executable, "-m", *map(str, words)], cwd=atum, check=True)
    if not (work / "high.npz").is_file():
        (work / "canopy.json").write_text(json.dumps({"frame": FRAME, "near": line, **survey["laser"]}))
        run("tools.measuring.canopy", work / "canopy.json", work / "high.npz")
    if not (work / "aerial.png").is_file(): photograph(neighbour, work, atum)
    green(work / "aerial.png", work / "seen.png")
    soil = neighbour.ground(data)
    high, at, step = soil["height"], soil["at"], soil["step"]
    np.savez_compressed(work / "ground.npz", height=high, at=at, step=step)
    houses = [one["ring"] for side in ("malibu_fronts", "malibu_hillside") for one in json.loads((REGIONS / side / "outlines.json").read_text())]
    ways.drawn(work / "map", work / "ground.npz", houses, [("primary", line)])
    plan = {**survey["growth"], "high": str(work / "high.npz"), "colour": str(work / "seen.png"), "map": str(work / "map")}
    plan["hedges"] = str(REGIONS / "malibu_fronts/houses.json")
    sheet, packed, trees, _, _ = growth.growth(plan)
    sheet["file"] = "trees.bin"
    (HERE / "trees.bin").write_bytes(zlib.compress(packed, 9))
    (HERE / "trees.json").write_text(json.dumps(sheet) + "\n")
    # The hills under them, for whoever asks how high a tree stands.
    y = heights.even(high)
    rows, columns = y.shape
    body, how = heights.pack(y, np.zeros((rows - 1, columns - 1), "u1"))
    (HERE / "ground.bin").write_bytes(body)
    (HERE / "ground.json").write_text(json.dumps({"file": "ground.bin", "cell": float(step), "x": float(at[0]), "z": float(at[1]), "columns": columns, "rows": rows, "bytes": len(zlib.decompress(body)), **how}) + "\n")
    print(len(trees), "trees:", {name: int((trees[:, 4] == k).sum()) for k, name in enumerate(sheet["kinds"])}, "bytes", len((HERE / "trees.bin").read_bytes()), (HERE / "ground.bin").stat().st_size)


if __name__ == "__main__":
    if len(sys.argv) != 4: raise SystemExit(__doc__)
    main(*sys.argv[1:])
