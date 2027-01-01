"""Private people stay private (CAST.md): what tools/cast.py finds and what it puts into a page, with packs that are made up. python3 tests/cast_private.py"""
import json
import os
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import cast

checks = 0


def check(good, what):
    global checks
    checks += 1
    if not good:
        sys.exit("CAST PRIVATE TEST FAIL: " + str(what))


def refuses(call):
    try:
        call()
    except SystemExit as end:
        return bool(end.code)
    return False


PACKED = b"ATP1" + (20).to_bytes(4, "little") + (9).to_bytes(4, "little") + b'{"kind":"person"}' + b"x" * 400
SHEET = json.loads((cast.BIXBY / "game/data/cast.json").read_text())

with TemporaryDirectory() as work:
    work = Path(work).resolve()
    wanted = cast.needed(SHEET)
    packs = work / "packs"
    for at, files in {**wanted, "p999": ["head.bin"], "clothes/unworn": ["body.bin"]}.items():
        (packs / at).mkdir(parents=True)
        for k, file in enumerate(files):
            (packs / at / file).write_bytes(PACKED + at.encode() if file in ("head.bin", "body.bin", "motion.bin") else b"RIFF" + bytes([k]) * 500 + at.encode())
    src = work / "src"
    (src / "data").mkdir(parents=True)
    (src / "data/cast.json").write_text(json.dumps(SHEET))
    made = {}

    def parcel(folder, name, out):
        made[name] = sorted(p.name for p in folder.iterdir())
        out.write_bytes(b"GDPC" + name.encode() + b"".join(p.read_bytes() for p in sorted(folder.iterdir())))

    # Nobody's packs: the sheet alone, and a page that anybody may see.
    with patch.dict(os.environ):
        os.environ.pop("WANDERLUST_CAST", None)
        check(cast.stage(src, work / "a/game", work / "a/parts", parcel) == 0 and not made, "no packs, no parcels")
        check([p.name for p in (work / "a").rglob("*") if p.is_file()] == ["cast.json"], "only the sheet")
        check(cast.in_page(work / "a") == [], "the sheet and its numbers are nobody")

    # One's own packs: what the sheet asks for and nothing else, each in a parcel of its own.
    with patch.dict(os.environ, WANDERLUST_CAST=str(packs)):
        check(refuses(lambda: cast.stage(src, work / "b/game", work / "b/parts", parcel)), "an engine without performer.gd")
        (src / "addons/anka_world/people").mkdir(parents=True)
        (src / "addons/anka_world/people/performer.gd").touch()
        check(cast.stage(src, work / "b/game", work / "b/parts", parcel) == len(wanted), "a parcel for each")
        check(made == {"res://data/cast/" + at: files for at, files in wanted.items()}, "under the names that the game asks for")
        check((work / "b/parts/data/cast/clothes").is_dir() and not list(work.glob("b/parts/data/cast/p999*")), "nobody who has no part")
        check((work / "b/game/data/cast/packs.json").is_file() and not list((work / "b").glob("_cast*")), "the word for story/cast.gd")
        found = cast.in_page(work / "b")
        check(len(found) == len(wanted) + 1, found)
        gone = packs / next(iter(wanted)) / wanted[next(iter(wanted))][0]
        kept = gone.read_bytes()
        gone.unlink()
        check(refuses(lambda: cast.stage(src, work / "c/game", work / "c/parts", parcel)), "a pack that is not whole")
        gone.write_bytes(kept)
    with patch.dict(os.environ, WANDERLUST_CAST=str(cast.BIXBY / "game")):
        check(refuses(cast.folder), "packs in the public repository")
    with patch.dict(os.environ, WANDERLUST_CAST=str(work / "nowhere")):
        check(refuses(cast.folder), "packs that are not there")

    # Found again inside a bigger file, and under another name.
    page = work / "page"
    page.mkdir()
    (page / "index.pck").write_bytes(b"\0" * 5000 + PACKED + b"\0" * 5000)
    (page / "index.html").write_text("res://data/cast.json res://data/cast")
    check(cast.in_page(page) == ["index.pck"], "inside a pack of the game")
    face = packs / "p042/face.webp.bin"
    (page / "picture.webp").write_bytes(face.read_bytes())
    check(cast.in_page(page) == ["index.pck"] and cast.in_page(page, packs) == ["index.pck", "picture.webp"], "a picture under another name")

    # In a repository, whether tracked or about to be.
    repository = work / "repository"
    repository.mkdir()
    subprocess.run(["git", "init", "-q", str(repository)], check=True)
    for name, holds in {"game/body.bin": PACKED, "notes/p013_near.jpg": b"jpg", "game/data/cast/packs.json": b"{}", "fine/p013.md": b"a number", "fine/step13.webp": b"RIFF", "fine/other.webp": face.read_bytes()}.items():
        (repository / name).parent.mkdir(parents=True, exist_ok=True)
        (repository / name).write_bytes(holds)
    bad = ["game/body.bin", "game/data/cast/packs.json", "notes/p013_near.jpg"]
    check(cast.in_repository(repository) == bad, cast.in_repository(repository))
    subprocess.run(["git", "-C", str(repository), "add", "."], check=True)
    (repository / ".gitignore").write_text("game/\n")
    check(cast.in_repository(repository, packs) == sorted([*bad, "fine/other.webp"]), "tracked, whatever is ignored since")

check("/game/data/cast/" in (cast.BIXBY / ".gitignore").read_text().splitlines(), "ignored by Git")
check(all(plan["who"][1:].isdigit() and plan["who"][0] == "p" for plan in [*SHEET["parts"].values(), *SHEET["travellers"]]), "numbers only")
check(cast.in_repository() == [], cast.in_repository())
print(f"CAST PRIVATE TEST OK ({checks} checks)")
