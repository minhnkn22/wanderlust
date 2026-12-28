"""Exercise the story staging code on miniature car folders without an import or export."""
import json
import sys
from pathlib import Path
from tempfile import TemporaryDirectory
from types import SimpleNamespace
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import story_web as web

with TemporaryDirectory() as work:
    src, dst, parts = [Path(work) / name for name in ("src", "game", "parts")]
    (src / "assets/sounds/everyday").mkdir(parents=True)
    (src / "assets/people/players").mkdir(parents=True)
    (src / "project.godot").touch()
    (src / "data").mkdir()
    parked = sorted(web.PARKED)[0]
    cars = [f"assets/cars/{name}" for name in (parked, "other")]
    files = {"body.glb.bin", "far.glb.bin", "plain.glb.bin", "sheet.json"}
    for folder in cars:
        (src / folder).mkdir(parents=True)
        for name in files:
            (src / folder / name).touch()
    (src / "data/journey.json").write_text(json.dumps({"scenes": {"next": {"parcels": ["res://" + c for c in cars]}}}))

    def parcel(*args):
        stage, folder, _ = args[-3:]
        initial = {p.name for p in (dst / folder.removeprefix("res://")).glob("*")}
        later = {p.name for p in stage.iterdir()}
        assert initial | later == files and "body.glb.bin" in later
        assert not initial & later, (folder, initial & later)
        return "CAR PARCEL OK " + folder

    with patch.object(web, "run", parcel), patch.dict(web.os.environ, GODOT="unused"), patch.dict(sys.modules, slim=SimpleNamespace(slim=bytes)):
        web.stage_game(src, dst, parts, False)
