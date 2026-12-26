"""The kerbs of Malibu's highway: the paint on them measured in NOAA's photograph of 28 January 2025 where marks.json says that there is some.

    python3 make.py WORK ATUM_WORLD [--look]

WORK keeps the photograph laid out straight, 34 MB, fetched the first time (0.6 GB, a minute and a half), and with --look pictures to mark. kerbs.json goes here. Atum World's tools/streets/kerbs.py does the work.
"""
import json
import shutil
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
REGIONS = HERE.parent
sys.path.insert(0, str(REGIONS / "malibu_road"))
from make import NOAA  # noqa: E402

if __name__ == "__main__":
    work, engine = (Path(a).resolve() for a in sys.argv[1:3])
    work.mkdir(parents=True, exist_ok=True)
    road = json.loads((REGIONS / "malibu_road/road.json").read_text())
    plan = {**{k: road[k] for k in ("paint", "reach")}, **json.loads((HERE / "marks.json").read_text())}
    plan["photo"] = {"photo": [NOAA.format(w, n) for n in ("340300", "340215") for w in ("1183900", "1183945", "1184030", "1184115")], "frame": json.loads((REGIONS / "malibu_beach/photo.json").read_text())["frame"]}
    plan["line"] = json.loads((REGIONS / "malibu_highway/plan.json").read_text())["line"]
    (work / "plan.json").write_text(json.dumps(plan))
    subprocess.run([sys.executable, "-m", "tools.streets.kerbs", str(work / "plan.json"), str(work), *sys.argv[3:]], cwd=engine, check=True)
    shutil.copyfile(work / "kerbs.json", HERE / "kerbs.json")
