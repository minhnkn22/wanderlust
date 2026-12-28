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

    # Verify _compress_imports only touches >=1 MB mode=0 textures when texture_format != raw.
    import struct
    def _png(w: int, h: int) -> bytes:
        return b"\x89PNG\r\n\x1a\n" + struct.pack(">I4sII", 13, b"IHDR", w, h) + b"\x00" * 16
    dewey = dst / "story/places/sm_dewey"
    dewey.mkdir(parents=True, exist_ok=True)
    big, small = dewey / "light0.png", dewey / "tiny.png"
    big.write_bytes(_png(1024, 1024))
    small.write_bytes(_png(128, 128))
    imp_body = "[params]\ncompress/mode=0\ncompress/high_quality=false\ncompress/normal_map=0\ndetect_3d/compress_to=1\n"
    (dewey / "light0.png.import").write_text(imp_body)
    (dewey / "tiny.png.import").write_text(imp_body)
    web._compress_imports(dst, "raw")
    assert "compress/mode=0" in (dewey / "light0.png.import").read_text()
    web._compress_imports(dst, "bptc")
    big_imp = (dewey / "light0.png.import").read_text()
    assert "compress/mode=2" in big_imp and "compress/high_quality=true" in big_imp and "compress/normal_map=2" in big_imp
    assert "compress/mode=0" in (dewey / "tiny.png.import").read_text()
    print("STORY PARCELS OK")
