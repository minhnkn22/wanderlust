"""Exercise the story staging code on miniature car, town, sound, and player folders without an import or export."""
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
    (src / "assets/sounds/everyday/sounds.bin").write_bytes(b"ABCD123456")
    (src / "assets/sounds/everyday/sounds.json").write_text(json.dumps({
        "name": "everyday",
        "clips": {"wind": [{"at": 0, "bytes": 4}], "step": [{"at": 4, "bytes": 6}]},
        "credits": {},
    }))
    for who in ("pf", "pm"):
        (src / f"assets/people/players/{who}").mkdir(parents=True)
        (src / f"assets/people/players/{who}/rig.glb.bin").write_bytes(b"RIG")
    (src / "data/story/sm").mkdir(parents=True)
    (src / "data/story/sm/town.json").write_text(json.dumps({"version": 1, "sections": [{"id": "s_0_0", "low": [430, 0, 1220], "high": [450, 0, 1230]}]}))
    for fn in ("levels.bin", "walls.bin", "network.json", "colours.json", "colours.bin", "buildings.json", "s_0_0.glb.bin"):
        (src / "data/story/sm" / fn).write_bytes(b"X")
    (src / "data/story/sm_dewey/plants").mkdir(parents=True)
    (src / "data/story/sm_dewey/block.glb.bin").write_bytes(b"BLK")
    (src / "data/story/sm_dewey/plants/planting.json").write_text("{}")
    (src / "data/story/sm_dewey/block.json").write_text("{}")
    (src / "project.godot").touch()
    parked = sorted(web.PARKED)[0]
    cars = [f"assets/cars/{name}" for name in (parked, "other")]
    files = {"body.glb.bin", "far.glb.bin", "plain.glb.bin", "sheet.json"}
    for folder in cars:
        (src / folder).mkdir(parents=True)
        for name in files:
            (src / folder / name).touch()
    (src / "data/journey.json").write_text(json.dumps({"scenes": {"next": {"parcels": ["res://" + c for c in cars]}}}))

    parceled = []
    def parcel(*args):
        stage, folder, out_pck = args[-3:]
        parceled.append(folder)
        if folder.startswith("res://assets/cars/") and not folder.endswith("/model_y"):
            initial = {p.name for p in (dst / folder.removeprefix("res://")).glob("*")}
            later = {p.name for p in stage.iterdir()}
            assert initial | later == files and "body.glb.bin" in later
            assert not initial & later, (folder, initial & later)
        return "PARCEL OK " + folder

    with patch.object(web, "run", parcel), patch.dict(web.os.environ, GODOT="unused"), patch.dict(sys.modules, slim=SimpleNamespace(slim=bytes)):
        web.stage_game(src, dst, parts, False)

    # Row 4 MEMFS invariants: sm town, everyday sounds.bin, players, and sm_dewey outside leave index.pck.
    assert not (dst / "data/story/sm").exists(), "data/story/sm stayed in index.pck"
    for fn in ("town.json", "levels.bin", "walls.bin", "network.json", "colours.json", "colours.bin", "s_0_0.glb.bin"):
        assert (parts / "data/story/sm" / fn).is_file(), f"missing parts/data/story/sm/{fn}"
    assert not (parts / "data/story/sm/buildings.json").exists(), "unused buildings.json should be omitted"
    assert (dst / "assets/sounds/everyday/sounds.json").is_file(), "sounds.json index stays small in index.pck"
    assert not (dst / "assets/sounds/everyday/sounds.bin").exists(), "sounds.bin stayed in index.pck"
    assert (parts / "assets/sounds/everyday/clips/wind_0.bin").read_bytes() == b"ABCD"
    assert (parts / "assets/sounds/everyday/clips/step_0.bin").read_bytes() == b"123456"
    assert "res://assets/people/players/pf" in parceled and "res://assets/people/players/pm" in parceled
    assert not (dst / "assets/people/players/pf").exists() and not (dst / "assets/people/players/pm").exists()
    assert "res://data/story/sm_dewey_outside" in parceled
    assert not (dst / "data/story/sm_dewey/block.glb.bin").exists() and not (dst / "data/story/sm_dewey/plants").exists()
    assert (dst / "data/story/sm_dewey/block.json").is_file(), "small sm_dewey metadata stays"
print("STORY PARCELS OK")
