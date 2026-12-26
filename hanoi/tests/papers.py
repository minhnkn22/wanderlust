"""No file of this place names a folder of the computer it was made on: python3 tests/papers.py

Such a path means nothing to anybody else, least of all as the source of a number. A source is an address, or the name of a data set and its date.
"""
import re
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent.parent
PATH = re.compile(r"(?<![\w.])/(?:tmp|home|root|Users|private/(?:tmp|var))/[\w.-]+")
WORDS = (".md", ".json", ".py", ".gd", ".gdshader", ".gdshaderinc", ".sh", ".txt", ".godot", ".tscn")
# Folders that a program itself looks into, or a place in an example.
MAY = ("/tmp/atum-check-",)


def odd(text): return [m[0] for m in PATH.finditer(text) if not m[0].startswith(MAY)]


def files():
    said = subprocess.run(["git", "-C", str(HERE), "ls-files", "--cached", "--others", "--exclude-standard"], capture_output=True, text=True)
    if said.returncode: raise SystemExit("This looks at what Git holds, and here is no Git")
    # The engine's copy has checks of its own.
    return [HERE / n for n in said.stdout.splitlines() if n.endswith(WORDS) and not n.startswith(("atum/", "game/addons/anka_world/"))]


if __name__ == "__main__":
    assert odd("in " + "/tm" + "p/work/geo") and odd('"' + "/hom" + 'e/user/x"') and not odd("https://a.example/home/user") and not odd("game/tmp/x")
    said = [f"{p.relative_to(HERE)}: {one}" for p in files() if p.is_file() for one in sorted(set(odd(p.read_text(errors="replace"))))]
    if said: sys.exit("PAPERS FAILED folders of somebody's computer\n  " + "\n  ".join(said))
    print("PAPERS OK")
