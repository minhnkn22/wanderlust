"""The surface of Malibu's highway, off NOAA's photograph of 28 January 2025, 7.4 cm a pixel.

    python3 make.py WORK ATUM_WORLD [--look]

WORK keeps the photograph laid out straight, 12 MB, and with --look pictures to compare. worn.json and worn.webp go here. Atum World's tools/streets/worn.py does the work.
"""
import json
import shutil
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
REGIONS = HERE.parent
NOAA = "https://noaa-eri-pds.s3.amazonaws.com/2025_California_Fires/20250128a_RGB/20250128aC{}w{}n.tif"

if __name__ == "__main__":
    work, engine = (Path(a).resolve() for a in sys.argv[1:3])
    work.mkdir(parents=True, exist_ok=True)
    rules = json.loads((HERE / "road.json").read_text())
    rules["photo"] = {"photo": [NOAA.format(w, n) for n in ("340300", "340215") for w in ("1183900", "1183945", "1184030", "1184115")], "frame": json.loads((REGIONS / "malibu_beach/photo.json").read_text())["frame"]}
    rules["line"] = json.loads((REGIONS / "malibu_highway/plan.json").read_text())["line"]
    (work / "plan.json").write_text(json.dumps(rules))
    subprocess.run([sys.executable, "-m", "tools.streets.worn", str(work / "plan.json"), str(work), *sys.argv[3:]], cwd=engine, check=True)
    for name in ("worn.json", "worn.webp"): shutil.copyfile(work / name, HERE / name)
