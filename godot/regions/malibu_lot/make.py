"""Malibu's car park beside the pier: Atum World's tools/streets/lot.py measures and cuts what plan.json says.

    python3 godot/regions/malibu_lot/make.py ROUTE ATUM [fit]        ROUTE is a build's data/route.json, ATUM a checkout of Atum World

`along` is the road's station less 17505, `out` the metres from its middle toward the sea. Read off the photographs and the laser survey named in plan.json.
"""
import json
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).parent
route, atum = Path(sys.argv[1]), Path(sys.argv[2])
FIRST, LAST = 2405, 2630  # samples of the route, a metre apart
line = [[round(row[0], 3), round(row[1], 3)] for row in json.loads(route.read_text())["samples"][FIRST:LAST]]
json.dump(line, open(HERE / "line.json", "w"), separators=(",", ":"))
plan = json.loads((HERE / "plan.json").read_text())
tool = [sys.executable, "-m", "tools.streets.lot"]
if "fit" in sys.argv[3:]:
    subprocess.run([*tool, "fit", str((HERE / "plan.json").resolve()), str((HERE / "sheets.json").resolve())], cwd=atum, check=True)
subprocess.run([*tool, "make", str((HERE / "plan.json").resolve()), str((HERE / "sheets.json").resolve()), str((HERE / "lot.json").resolve())], cwd=atum, check=True)
