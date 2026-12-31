"""Atum's ground reader with sequential source requests. Heights in metres NAVD88."""
from pathlib import Path
import json,numpy as np
from functools import partial
from concurrent.futures import ThreadPoolExecutor
from tools.measuring import ground
ground.ThreadPoolExecutor=lambda *_: ThreadPoolExecutor(1)
folder=Path("sources/stretches/gorda")
plan=json.loads((folder/"ground.json").read_text())
out=folder/"map/heights.npz"
if out.exists(): print("using",out)
else:
    got=ground.ground(plan)
    assert np.all(np.isfinite(got["height"]))
    print(got["height"].shape,np.min(got["height"]),np.max(got["height"]))
    np.savez_compressed(out,**got)
