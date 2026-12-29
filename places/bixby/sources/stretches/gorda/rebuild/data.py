"""Measured source inputs for the optional Gorda section. Run from this directory."""
import sys
from pathlib import Path
from limited import run

Path("input").mkdir(exist_ok=True)
Path("build/gorda").mkdir(exist_ok=True, parents=True)
stages={"ground":["ground.py"],"image":["orthophoto.py"],"laser":["laser.py"],"crags":["-m","tools.landscape.crags","build/gorda/growth.npz","build/gorda/tops.npz","sources/stretches/gorda/map"]}
failed=[]
for name in sys.argv[1:] or stages:
    if name=="crags" and not Path("build/gorda/growth.npz").is_file():continue
    if run([sys.executable,"-u"]+stages[name]):failed.append(name)
print("failed steps",failed,flush=True)
sys.exit(bool(failed))
