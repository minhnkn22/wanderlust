"""How many of everything stand in Ocean Park, against what somebody has looked at and found right: research/counts.json.

    python3 tools/counts.py          after a build whose numbers are meant so: writes them down

A build only reads that file. It writes what it has counted into build/counts.json, which Git ignores, so whoever builds a clone changes nothing in it.
"""
import json
from pathlib import Path

HERE = Path(__file__).resolve().parent.parent
NOW, KEPT = HERE / "build/counts.json", HERE / "research/counts.json"


def read(path): return json.loads(path.read_text()) if path.exists() else {}


def compare(part, now):
    """Names every kind of thing of which there is 3 percent less than was written down."""
    for kind, n in sorted(read(KEPT).get(part, {}).items()):
        if now.get(kind, 0) < n * 0.97: print(f"FEWER: {kind}, {now.get(kind, 0)} where research/counts.json has {n}")
    NOW.parent.mkdir(exist_ok=True)
    NOW.write_text(json.dumps({**read(NOW), part: dict(sorted(now.items()))}, ensure_ascii=False, indent=1) + "\n")


if __name__ == "__main__":
    had, now = read(KEPT), read(NOW)
    if not {"set", "dressed"} <= set(now): raise SystemExit("Nothing was counted yet: tools/all.sh")
    KEPT.write_text(json.dumps({"about": "Written by tools/counts.py after somebody has looked. tools/furniture.py and tools/dress.py warn of what has become fewer.", "set": now["set"], "dressed": now["dressed"]}, ensure_ascii=False, indent=1) + "\n")
    for part in ("set", "dressed"):
        for kind in sorted({*had.get(part, {}), *now[part]}):
            a, b = had.get(part, {}).get(kind, 0), now[part].get(kind, 0)
            if a != b: print(f"{kind}: {a} to {b}")
