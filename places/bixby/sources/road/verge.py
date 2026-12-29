"""Build an edge and its local tones together. Run from sources/rebuild.sh."""
import json
import sys
from pathlib import Path
from tempfile import TemporaryDirectory

from tools.streets import roadside, verge_tone


def rebuild(source: Path, out: Path):
    destination = out / "roadside.json"
    plan_file = source / "colour.json"
    plan = json.loads(plan_file.read_text()) if plan_file.exists() else {}
    photo = source / plan.get("photo", "")
    ground = out / "ground.webp"
    with TemporaryDirectory(dir=out) as work:
        sheet = Path(work) / destination.name
        roadside.main(out / "town/network.json", out / "town", sheet, "sources/road/roadside.json")
        if photo.is_file() and ground.is_file():
            # Bixby's cropped grid starts 640 m east of a centred one. Use the actual corner.
            request = Path(work) / "tones.json"
            request.write_text(json.dumps(dict(photo=str(photo.resolve()), ground=str(ground.resolve()),
                                               area=plan["area"], step=plan["step"])))
            verge_tone.main(sheet, request)
        elif destination.exists():
            # An offline rebuild can reuse samples: their coordinates are absolute within the stretch.
            old = json.loads(destination.read_text())
            if "tints" in old:
                data = json.loads(sheet.read_text())
                data["tints"] = old["tints"]
                sheet.write_text(json.dumps(data, separators=(",", ":")))
                print(f"{source.name}: kept existing verge samples. Rebuild photo and colour to resample.")
        sheet.replace(destination)


if __name__ == "__main__":
    rebuild(*map(Path, sys.argv[1:]))
