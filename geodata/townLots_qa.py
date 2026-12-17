"""Verify the bake at a shifted world origin and across shuffled windows."""

import argparse
import json
from pathlib import Path
import subprocess

import numpy as np
from townLots import ROOT, ROUTE, Window, compile_pack
from townTenants import compile_hints

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("folder", type=Path)
args = parser.parse_args()
manifest = json.loads((ROOT / "geodata/townLots.json").read_text())
pack = json.loads((ROOT / "src/data/townLots.json").read_text())
hints = json.loads((ROOT / "src/data/townTenants.json").read_text())
route = np.asarray(
    json.loads(
        subprocess.check_output(["node", "--input-type=module", "-e", ROUTE], cwd=ROOT)
    )
)
# The same fictional roof at three widely separated world anchors.
for record in manifest["regions"][:3]:
    base = Window(record, route, manifest["halfLength"], manifest["radius"])
    shifted = Window(
        record,
        route + [470000.0, -6900.0, 0.0, 0.0, 0.0],
        manifest["halfLength"],
        manifest["radius"],
    )
    ring = [
        (base.lon + x / base.scale, base.lat - z / 110980)
        for x, z in ((10, 20), (10.14, 20), (29, 20), (29, 40), (10, 40), (10, 20))
    ]
    one = base.lot(ring, dict(height=-1), "sample")[0]
    two = shifted.lot(list(reversed(ring)), dict(height=None), "sample")[0]
    assert np.allclose(
        [two["x"] - one["x"], two["z"] - one["z"]],
        [470000.0, -6900.0],
        atol=1e-5,
        rtol=0,
    )
    assert one["height"] is None and two["height"] is None
    assert len(one["ring"]) == len(two["ring"]) == 4
    assert sorted(one["ring"]) == sorted(two["ring"])
    assert one["s"] == two["s"]
# Expanding out to the next neighbourhood must not silently move the old
# front row or change which storefront was paired with a point of interest.
narrow = {**manifest, "radius": 95}
original = compile_pack(narrow, args.folder)
old_hints = compile_hints(original, narrow, route)
index = {lot["id"]: lot for lot in pack["lots"]}
for lot in original["lots"]:
    assert index[lot["id"]] == lot, lot["id"]
    assert old_hints["byId"].get(lot["id"]) == hints["byId"].get(lot["id"]), lot["id"]
print(
    "Retained",
    len(original["lots"]),
    "original roofs and",
    len(old_hints["byId"]),
    "tenant assignments",
)
manifest["regions"].reverse()
assert compile_pack(manifest, args.folder) == pack
pack["lots"].reverse()
assert compile_hints(pack, manifest, route) == hints
print(
    "Relocation, short edge repair, winding, unknown heights and shuffled imports passed"
)
