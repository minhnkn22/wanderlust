"""PYTHONPATH=atum python3 tests/verge.py. No writes to the installed road."""
import json
import sys
import tempfile
from pathlib import Path

sys.path.insert(0, str(Path.cwd()))
from sources.road.verge import rebuild
from tools.play import store

# A sheet with fresh tints lives in Git alongside the unchanged road packs.
# The store compares paths relative to the game directory, not the held folder.
for name, pack in json.loads(Path("store.json").read_text())["packs"].items():
    for held in pack["holds"]:
        if not held.startswith("game/data/stretches/"): continue
        assert store.left(held + "/roadside.json", pack["leave"]), name
        assert not store.left(held + "/town/town.json", pack["leave"]), name

folder = Path("game/data/stretches")
for edge in folder.glob("*/roadside.json"):
    samples = json.loads(edge.read_text())["tints"]["at"]
    assert samples and len(samples) % 5 == 0, edge
    assert all(0 < v < 4 for i, v in enumerate(samples) if i % 5 >= 2), edge

here = folder / "bixby"
with tempfile.TemporaryDirectory() as tmp:
    out = Path(tmp)
    (out / "town").symlink_to((here / "town").resolve(), target_is_directory=True)
    before = json.loads((here / "roadside.json").read_text())
    edge = out / "roadside.json"
    edge.write_text(json.dumps({"tints": before["tints"]}))
    rebuild(Path("sources/stretches/bixby"), out)
    after = json.loads(edge.read_text())
    assert after["edges"] == before["edges"] and after["rails"] == before["rails"]
    assert after["tints"] == before["tints"]
    # Reuse a real image on the same grid as the photo in this fixture, no network.
    # Its own tone must replace a stale marker and leave the rail geometry unchanged.
    (out / "ground.webp").symlink_to((here / "ground.webp").resolve())
    source = out / "source"
    source.mkdir()
    original = json.loads(Path("sources/stretches/bixby/colour.json").read_text())
    original["photo"] = "../ground.webp"
    (source / "colour.json").write_text(json.dumps(original))
    edge.write_text(json.dumps({"tints": {"at": []}}))
    rebuild(source, out)
    rebuilt = json.loads(edge.read_text())
    at = rebuilt["tints"]["at"]
    assert at and len(at) % 5 == 0 and rebuilt["rails"] == before["rails"]
    assert min(at[0::5]) >= original["area"]["at"][0]
    assert min(at[1::5]) >= original["area"]["at"][1]
print("VERGE OK")
