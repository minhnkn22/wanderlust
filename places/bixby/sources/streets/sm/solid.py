"""What is solid in the town besides its houses, for the build of the town and for whoever sets something into it: solid.npz.

    python3 solid.py ATUM            # after plants.py place, street.py and homes.py draw, which end with it. A few seconds. Fails, and names them, if lanes have less room for a car than they had
    python3 solid.py ATUM accept     # that is how it is now

rules.json names the file (`stands`): the build of the town then says which lanes run into something after a street moved. `tests/solids.gd` writes down what the running game tells the ground, and
`tests/envelope.py` holds the two against each other.
"""
import json
import os
import sys
import zlib
from pathlib import Path

import numpy as np

HERE = Path(__file__).resolve().parent
GAME = Path(os.environ.get("GAME", HERE.parents[2] / "game/data/story"))
CARS = HERE.parents[2] / "game/assets/cars"
LEGS = ("", "_olympic", "_shore")


def trunks():
    """x, z and how thick, as sm_streets.gd has it (`_root`): a thirty-fourth of the height. And how many of them, the last, are the shrubs of homes.py."""
    said = json.loads((GAME / "sm_plants/trees.json").read_text())
    rows = np.frombuffer(zlib.decompress((GAME / "sm_plants/trees.bin").read_bytes(), 15), "<f4").reshape(-1, 6).astype(float)
    return thick(rows), said.get("beds", 0)


def thick(rows): return np.column_stack([rows[:, 0], rows[:, 1], (rows[:, 2] * .029).clip(.12, .75)])


def parts(envelope):
    """Walls by what they are: what sm_streets.gd tells the ground."""
    out, (stems, beds) = {}, trunks()
    out["trunk"], out["shrub"] = envelope.posts(stems[:len(stems) - beds]), envelope.posts(stems[len(stems) - beds:])
    hedges = [envelope.ribbon(h["line"], h["wide"]) for h in json.loads((GAME / "sm_plants/hedges.json").read_text())]
    out["hedge"] = np.concatenate(hedges or [np.zeros((0, 4))])
    mast = json.loads((Path(envelope.__file__).resolve().parents[2] / "addons/anka_world/streets/signal_standards.json").read_text())["caltrans"]["mast"]["foot"]
    things, poles, garden, masts, cars, houses = [], [], [], [], [], []
    for leg in LEGS:
        # A railing overhead stands in nobody's way.
        told = json.loads((GAME / f"sm_street{leg}/street.json").read_text())
        things += [w[:4] for w in told["walls"] if len(w) < 6 or w[5] - low(*np.add(w[:2], w[2:4]) / 2) < 2.0]
        poles += [p[:3] for p in told["posts"] if len(p) < 5 or p[4] - low(*p[:2]) < 2.0]
        block = json.loads((GAME / f"sm_street{leg}/block.json").read_text())
        garden += [w[:4] for w in block["walls"]]
        masts += [[*m["at"], mast] for m in block["signals"]]
        cars += [[*c["at"], *size(c["car"])[1::-1], c["yaw"]] for c in block["cars"]]
    bank = [w[:4] for w in json.loads((GAME / "sm_bluff/bank.json").read_text())["walls"]]
    for name in json.loads((GAME / "sm_streets/homes.json").read_text()): houses += [w[:4] for w in json.loads((GAME / f"sm_homes{name}/homes.json").read_text())["walls"]]
    out.update({"pole": envelope.posts(poles), "wall of a bridge": np.array(things, float).reshape(-1, 4), "garden wall": np.array(garden, float).reshape(-1, 4), "bank": np.array(bank, float).reshape(-1, 4), "mast": envelope.posts(masts), "parked car": envelope.boxes(cars), "wall of a parcel": np.array(houses, float).reshape(-1, 4)})
    return out


def size(car): return json.loads((CARS / car / "sheet.json").read_text())["size"]


def low(x, z, _of={}):
    if not _of:
        from tools.streets.ground import Slope
        _of[0] = Slope(json.loads((GAME / "sm/town.json").read_text())["slope"])
    return float(_of[0](x, z))


def rows(): return json.loads((GAME / "sm/network.json").read_text())["lanes"]


def check(accept=False):
    """Writes solid.npz. A lane that had room for a car must keep it, and one that had not may not lose more: the file remembers which those are. `accept` writes down how it is now, after a look at each."""
    from tools.streets import envelope
    file, lanes, some = HERE / "solid.npz", rows(), parts(envelope)
    known = envelope.read(file)[2] if file.is_file() else None
    envelope.save(file, some, known)
    walls, kinds, _ = envelope.read(file)
    bad = envelope.blocked(lanes, walls, known)
    print(len(walls), "walls stand beside the lanes,", len(bad), "lanes have less room for a car than they had", *envelope.sentences(lanes, walls, kinds, bad), sep="\n  " if bad else " ")
    if accept: envelope.save(file, some, envelope.tight(lanes, walls))
    elif bad: raise SystemExit(1)


if __name__ == "__main__":
    sys.path.insert(0, str(Path(sys.argv[1]).resolve()))
    check("accept" in sys.argv)
