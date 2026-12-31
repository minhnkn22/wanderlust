"""Everything in game/data/story/malibu_landing from the game's source meshes and scans. Run python3 make.py   (needs node 22 and Pillow; NODE_ROOT is a folder with three and Inter in node_modules)"""
import subprocess, sys, tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
OUT = Path(sys.argv[1]) if len(sys.argv) > 1 else HERE.parents[2] / "game/data/story/malibu_landing"
with tempfile.TemporaryDirectory() as work:
    subprocess.run(["node", HERE / "bake.mjs", OUT, work], check=True)
    subprocess.run([sys.executable, HERE / "art.py", work, OUT], check=True)
