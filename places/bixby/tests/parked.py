"""Run with python3 tests/parked.py ATUM. Recreate the tight turns with longer cars.
The camera, the simulation and the build must all see the same parked cars.
"""
import json
import sys
from copy import deepcopy
from pathlib import Path

import numpy as np

here = Path(__file__).resolve().parents[1]
folder = here / "sources/streets/sm"
sys.path.insert(0, str(folder))
sys.argv.append(str(here / "build"))
import street
from solid import size
from tools.streets import envelope

beside = street.Beside()
known = envelope.read(folder / "solid.npz")[2]


def in_way(cars):
    boxes = envelope.boxes([(*r["at"], *size(r["car"])[1::-1], r["yaw"]) for r in cars])
    return set(beside.way.obstructions(np.round(boxes * 64) / 64, known) // 4)


for leg, at in (("", [107.73, -302.32]), ("shore", [-3513.69, 629.61]), ("olympic", None)):
    section = "sm_street" + ("_" + leg if leg else "")
    cars = json.loads((folder / leg / "street.json").read_text())["cars"]
    assert cars == json.loads((here / "game/data/story" / section / "block.json").read_text())["cars"]
    assert not in_way(cars), f"{leg}: a parked car still reduces clearance"
    assert not street.fit_parked(deepcopy(cars), beside), f"{leg}: changes a good layout"
    if at is None: continue
    i = next(n for n, car in enumerate(cars) if car["at"] == at)
    before = deepcopy(cars)
    before[i]["car"] = "volvo_s90"
    if leg:
        survey = json.loads((folder / leg / "stands.json").read_text())["cars"]
        before[i]["at"] = min((r["at"] for r in survey), key=lambda p: sum((x-y)**2 for x,y in zip(p, at)))
    assert in_way(before) == {i}, f"{leg}: missed a known obstruction"
    fixed = deepcopy(before)
    assert not street.fit_parked(fixed, beside, {i}) and fixed == before, "changed a measured car"
    assert len(street.fit_parked(before, beside)) == 1 and before == cars, f"{leg}: failed to recover the layout"
print("PARKED OK")
