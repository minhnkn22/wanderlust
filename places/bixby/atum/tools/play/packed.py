"""Whether the pictures of a place are packed for graphics cards, and still made from what lies in its folders: python3 packed.py game

Prints one line. Leaves with 1 if tools/play/pack.gd should run, so that a script can say: packed.py game || godot ... pack.gd
"""
import hashlib
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

import place  # noqa: E402


def _check_places(game):
    """Check mounted places under game/places/: every texture .import must match manifest/default settings.
    Returns (problem_or_none, has_mounted_places, leaf_paths).
    """
    places_dir = game / "places"
    if not places_dir.is_dir():
        return None, False, []
    mounted = sorted(p for p in places_dir.iterdir() if p.is_dir() and (p / place.MANIFEST).is_file())
    if not mounted:
        return None, False, []
    leaves = []
    for mount in mounted:
        try:
            manifest = json.loads((mount / place.MANIFEST).read_text(encoding="utf-8"))
        except (OSError, ValueError):
            return f"places/{mount.name}/{place.MANIFEST} cannot be read.", True, leaves
        pictures = manifest.get("pictures") if isinstance(manifest, dict) else None
        for file in sorted(mount.rglob("*")):
            if not file.is_file():
                continue
            rel = file.relative_to(mount).as_posix()
            low = file.name.lower()
            if low.endswith(".leaf.bin"):
                leaves.append(file)
                continue
            if low.endswith(place.PICTURE_EXTS):
                sidecar = file.with_name(file.name + ".import")
                if not sidecar.is_file():
                    return f"places/{mount.name}/{rel} has no .import sidecar.", True, leaves
                want = place.picture_import_params(place.picture_settings(rel, pictures))
                have = place.read_import_params(sidecar)
                for key, val in want.items():
                    if have.get(key) != val:
                        return f"places/{mount.name}/{rel} is not packed for the graphics card ({key}={have.get(key)!r}, want {val!r}).", True, leaves
                raw_text = sidecar.read_text(encoding="utf-8", errors="replace")
                if want["compress/mode"] == "2" and '"vram_texture": false' in raw_text:
                    return f"places/{mount.name}/{rel} needs Godot --import to build its VRAM texture.", True, leaves
                if want["compress/mode"] == "0" and '"vram_texture": true' in raw_text:
                    return f"places/{mount.name}/{rel} needs Godot --import to rebuild its lossless texture.", True, leaves
    return None, True, leaves


def told(game):
    """What is wrong, or nothing."""
    game = Path(game)
    place_problem, has_places, place_leaves = _check_places(game)
    if place_problem:
        return place_problem
    book = game / "data/pictures/packed.json"
    if not book.exists():
        if has_places and not place_leaves:
            return None
        return "The pictures are not packed: the graphics card holds four times as much of them."
    made = json.loads(book.read_text())["from"]
    here = lambda path: game / path[6:] if path.startswith("res://") else Path(path)
    for path, md5 in made.items():
        file = here(path)
        if not file.exists(): return f"{path} is gone since the pictures were packed."
        if hashlib.md5(file.read_bytes()).hexdigest() != md5: return f"{path} has changed since the pictures were packed."
    # Something new beside them, such as another person or another shelf of goods.
    known, kinds = {here(p) for p in made}, (".page.bin", ".shelves.bin", ".leaf.bin")
    for folder in {p.parent for p in known if p.name.endswith(kinds)}:
        for file in sorted(folder.iterdir()):
            # The same picture under two names is packed once and noted under one of them.
            if file.name.endswith(kinds) and file not in known and hashlib.md5(file.read_bytes()).hexdigest() not in made.values(): return f"{file.relative_to(game)} is new since the pictures were packed."
    for leaf in place_leaves:
        if leaf not in known and hashlib.md5(leaf.read_bytes()).hexdigest() not in made.values():
            return f"{leaf.relative_to(game)} is new since the pictures were packed."
    return None


if __name__ == "__main__":
    if len(sys.argv) != 2: raise SystemExit(__doc__)
    wrong = told(sys.argv[1])
    print(wrong or "The pictures are packed.")
    raise SystemExit(bool(wrong))
