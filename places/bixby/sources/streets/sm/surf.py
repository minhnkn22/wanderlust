"""Where the bay breaks, to be heard: python3 surf.py ATUM. One second: the game's sm_sea/shore.json, out of the seabed that sea.py wrote beside it (measured, USGS CoNED 2016, 16 m).

For audio/coast_sound.gd. The way of the swell is that of story/places/sm_coast.gd.
"""
import json
import sys
import zlib
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(sys.argv[1]).resolve()))
from tools.landscape.shore import shore

HERE = Path(__file__).resolve().parents[3] / "game/data/story/sm_sea"
told = json.loads((HERE / "sea.json").read_text())
bed = np.frombuffer(zlib.decompress((HERE / "bed.bin").read_bytes()), "<f2").reshape(told["rows"], told["columns"]).astype(float)
found = shore(bed, told["at"], told["cell"], {"level": told["level"], "way": [.9, -.45], "step": 16, "piece": 48})
(HERE / "shore.json").write_text(json.dumps({"level": told["level"], "shore": found}, separators=(",", ":")) + "\n")
print(len(found), "pieces,", round(sum(p[2] for p in found) / 1000, 1), "km")
