"""The yards before the shops on the hill side: yards.json fitted to the measured houses, the game's ground and the surveyed trees, and cut by Atum World's tools/streets.

    python3 make.py WORK ATUM_WORLD        WORK holds ground.npz as ../malibu_hillside/make.py leaves it there: the hills of a build

ATUM_WORLD is a checkout of the engine with its tools/streets/yards.py. docs/godot-yards.md says what is read off the photograph and what is not.
"""
import json
import subprocess
import sys
import zlib
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
REGIONS = HERE.parent
# As godot/trees.mjs gives them to the walls: who is too low to have a trunk has none.
SHRUB = "laurel_sumac"


def fronts(folder, kinds):
    """The feet of the shop fronts, from the records that draw them."""
    index = json.loads((folder / "index.json").read_text())
    rows = np.fromfile(folder / "records.bin", "<f4").reshape(-1, index["fields"])
    some = rows[np.isin(rows[:, 12].astype(int), [index["kinds"].index(k) for k in kinds])]
    ends = np.c_[some[:, 3], some[:, 11], some[:, 3] + some[:, 0] * some[:, 16], some[:, 11] + some[:, 8] * some[:, 16]]
    return ends[some[:, 7] < 1.5].round(3).tolist()


def boxes(folder):
    """What the houses take up: their parts, not the outlines of the county, which the game's walls do not follow to the centimetre."""
    out = []
    for one in json.loads((folder / "houses.json").read_text())["houses"]:
        c, s = np.cos(one["yaw"]), np.sin(one["yaw"])
        for part in one["parts"]:
            x0, z0, x1, z1 = part["box"]
            out.append([[round(one["at"][0] + x * c + z * s, 3), round(one["at"][1] - x * s + z * c, 3)] for x, z in ((x0, z0), (x1, z0), (x1, z1), (x0, z1))])
    return out


def trunks(folder):
    sheet = json.loads((folder / "trees.json").read_text())
    rows = np.frombuffer(zlib.decompress((folder / sheet["file"]).read_bytes()), "<f4").reshape(sheet["trees"], -1)
    rows = rows[rows[:, 4].astype(int) != sheet["kinds"].index(SHRUB)]
    return np.c_[rows[:, :2], np.minimum(0.14 + 0.014 * rows[:, 2], 0.45)].round(3).tolist()


def main(work, engine):
    work, engine = Path(work).resolve(), Path(engine).resolve()
    plan = json.loads((HERE / "yards.json").read_text())
    # Where there is a kerb, the pavement that a way in goes over is drawn with it: ../malibu_kerbs. yards.gd draws none of that, and one may drive there. Elsewhere it draws a ramp of its own.
    kerbs = json.loads((REGIONS / "malibu_kerbs/runs.json").read_text())["runs"]["right"]
    start = json.loads((REGIONS / "malibu_highway/markings.json").read_text())["first"]
    for one in plan["yards"]:
        if all(any(a < start + way[0] and start + way[1] < b for a, b in kerbs) for way in one["entrances"]): one["ramp"] = "apron"
    hill = REGIONS / "malibu_hillside"
    plan |= {"line": json.loads((REGIONS / "malibu_highway/plan.json").read_text())["line"], "side": -1, "ground": str(work / "ground.npz"), "rings": boxes(hill), "trunks": trunks(REGIONS / "malibu_trees"),
             "fronts": {"finish": "paving", "deep": 6, "of": fronts(hill, ("store", "shop", "shop door"))}}
    (work / "yards.json").write_text(json.dumps(plan))
    (work / "none.json").write_text('{"sheets": {}}')
    for step in (["yards", work / "yards.json", work / "yards_plan.json"], ["lot", "make", work / "yards_plan.json", work / "none.json", HERE / "lot.json"]):
        subprocess.run([sys.executable, "-m", f"tools.streets.{step[0]}", *map(str, step[1:])], cwd=engine, check=True)


if __name__ == "__main__":
    if len(sys.argv) != 3: raise SystemExit(__doc__)
    main(*sys.argv[1:])
