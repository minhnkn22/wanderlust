"""Private people in a build of one's own, and nowhere else (CAST.md).

    python3 tools/cast.py check          nothing that belongs to them is in this repository, or about to be added to it
    python3 tools/cast.py page PAGE      nothing of them is in a page that others are to see

Their packs lie outside the repository in the folder that WANDERLUST_CAST names. story_web.py asks here what of it a page needs.
Both checks run without packs. With them every file is also compared with every file of the packs, whatever it is called.
"""
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

BIXBY = Path(__file__).resolve().parents[1]
REPOSITORY = BIXBY.parents[1]
WORD = "packs.json"
# How a packed person, their clothes and their motions begin, here (people/performer.gd) and where they come from.
MAGIC = (b"ATP1", b"NVC1")
INSIDE = re.compile(rb"data/cast/(?:p\d{3}|clothes|weaves|motions|packs\.json)|(?:ATP1|NVC1)[\s\S]{8}\{\"")
NUMBER = re.compile(r"(?:^|/)p\d{3}(?:[._-][^/]*)?(?:/|\.(?:webp|png|jpe?g|glb|gltf|bin|mp4|obj|fbx|blend|npz)(?:\.\w+)?$)", re.I)


def folder() -> Path | None:
    """Where the packs are, if there are any. They may not lie in a repository that is public."""
    at = os.environ.get("WANDERLUST_CAST", "")
    if not at:
        return None
    packs = Path(at).expanduser().resolve()
    if not packs.is_dir():
        sys.exit(f"WANDERLUST_CAST names no folder: {packs}")
    if packs == REPOSITORY or REPOSITORY in packs.parents:
        sys.exit("WANDERLUST_CAST lies in this repository. The packs are private: keep them outside of it.")
    return packs


def needed(sheet: dict) -> dict[str, list[str]]:
    """Folder of the packs -> its files that data/cast.json asks for. The same as folders() and files() of people/performer.gd."""
    out: dict[str, set[str]] = {"weaves": {"skin.webp.bin"}}
    for plan in [*sheet["parts"].values(), *sheet["travellers"]]:
        out.setdefault(plan["who"], set()).update(("head.bin", "face.webp.bin", "relief.webp.bin"))
        if plan.get("wears"):
            out.setdefault("clothes/" + plan["wears"], set()).update(("body.bin", "picture.webp.bin", "relief.webp.bin"))
            for slot, usual in (("top", "fleece"), ("legs", "twill")):
                out["weaves"].add(plan.get("stuffs", {}).get(slot, usual) + ".webp.bin")
        if plan.get("moves"):
            out.setdefault("motions/" + plan["moves"], set()).update(("motion.bin", "motion.json"))
    return {at: sorted(files) for at, files in sorted(out.items())}


def stage(src: Path, game: Path, parts: Path, parcel) -> int:
    """The sheet into every build. With packs also the word that they are there, and a parcel for each folder that the sheet asks for, which
    parcel(FOLDER, NAME IN THE GAME, FILE) makes. Returns how many parcels."""
    sheet = src / "data/cast.json"
    if not sheet.is_file():
        return 0
    (game / "data").mkdir(parents=True, exist_ok=True)
    shutil.copy2(sheet, game / "data/cast.json")
    packs = folder()
    if packs is None:
        return 0
    if not (src / "addons/anka_world/people/performer.gd").is_file():
        sys.exit("WANDERLUST_CAST is set, but this engine has no people/performer.gd to show them with.")
    wanted = needed(json.loads(sheet.read_text()))
    missing = [f"{at}/{file}" for at, files in wanted.items() for file in files if not (packs / at / file).is_file()]
    if missing:
        sys.exit("The packs of WANDERLUST_CAST lack " + ", ".join(missing[:8]))
    for at, files in wanted.items():
        half = game.parent / "_cast_stage"
        shutil.rmtree(half, ignore_errors=True)
        half.mkdir(parents=True)
        for file in files:
            shutil.copy2(packs / at / file, half / file)
        out = parts / "data/cast" / (at + ".pck")
        out.parent.mkdir(parents=True, exist_ok=True)
        parcel(half, "res://data/cast/" + at, out)
        shutil.rmtree(half)
    (game / "data/cast").mkdir(parents=True, exist_ok=True)
    (game / "data/cast" / WORD).write_text('{"private": true}\n')
    return len(wanted)


def _prints(packs: Path | None) -> dict[int, set[str]]:
    out: dict[int, set[str]] = {}
    for path in packs.rglob("*") if packs else []:
        if path.is_file() and path.stat().st_size > 256:
            out.setdefault(path.stat().st_size, set()).add(hashlib.sha256(path.read_bytes()).hexdigest())
    return out


def _same(path: Path, prints: dict[int, set[str]]) -> bool:
    return path.stat().st_size in prints and hashlib.sha256(path.read_bytes()).hexdigest() in prints[path.stat().st_size]


def in_repository(root: Path = REPOSITORY, packs: Path | None = None) -> list[str]:
    """What is tracked, or lies there and is not ignored, and belongs to somebody private."""
    listed = subprocess.run(["git", "-C", str(root), "ls-files", "-z", "--cached", "--others", "--exclude-standard"], check=True, capture_output=True).stdout
    prints, out = _prints(packs), []
    for name in sorted(set(listed.decode().split("\0")) - {""}):
        path = root / name
        if not path.is_file() or path.is_symlink():
            continue
        with path.open("rb") as file:
            begins = file.read(4)
        if begins in MAGIC or "/data/cast/" in "/" + name or NUMBER.search(name) or _same(path, prints):
            out.append(name)
    return out


def in_page(page: Path, packs: Path | None = None) -> list[str]:
    """Files of a page with anything of them inside. A .br beside its file is the same once more."""
    prints, out = _prints(packs), []
    for path in sorted(page.rglob("*")):
        if not path.is_file() or path.suffix == ".br" and path.with_suffix("").is_file():
            continue
        name = path.relative_to(page).as_posix()
        if "/data/cast/" in "/" + name or INSIDE.search(path.read_bytes()) or _same(path, prints):
            out.append(name)
    return out


def main() -> None:
    if len(sys.argv) == 2 and sys.argv[1] == "check":
        found, where = in_repository(packs=folder()), "this repository"
    elif len(sys.argv) == 3 and sys.argv[1] == "page":
        found, where = in_page(Path(sys.argv[2]), folder()), sys.argv[2]
    else:
        sys.exit(__doc__)
    if found:
        sys.exit(f"PRIVATE: {len(found)} files in {where} belong to private people and may not be published (places/bixby/CAST.md):\n  " + "\n  ".join(found[:20]))
    print(f"CAST PRIVATE OK: nothing of them in {where}")


if __name__ == "__main__":
    main()
