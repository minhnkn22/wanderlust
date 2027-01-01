"""A car that differs from another one in a few parts, as a folder that builds on it: a taxi with its sign, the same car with other wheels.

    python3 -m tools.vehicles.variant WHOLE BASE OUT NODE [NODE ...] [--without NODE,NODE]

WHOLE is a finished folder of the variant with a body of its own, BASE the folder of the car that it is built on, OUT the new folder, which must lie beside BASE.
NODE names what the variant brings, such as body_sign or wheel-*_cover, taken from WHOLE's body.glb.bin with their traced shade. Its light copies are its own and whole: make them with far.py afterwards. `--without`
names nodes of BASE to leave out. Nodes that only one of the two has and that nobody named are an error, and so is a name that fits nothing: say what they are.
Nodes of one name that differ in size are told, since two builds of one body are never the same to the triangle, but a painted edge that moved is worth knowing.
For a variant-only export, give pack.write() the same NODE patterns as below:
    shade["targets"] = targets(groups, nodes, shade.get("clear", ()))
The intermediate body still supplies every shadow caster. Only the selected parts and the paint
needed to draw their seams get their own traced shade. Deliver variant.py's output and discard WHOLE.

The sheet keeps the keys that are not BASE's. addons/anka_world/vehicles/folder.gd puts the two together again.
"""
import argparse
import json
from fnmatch import fnmatchcase
from pathlib import Path

from .far import BY_ENTRY, rows
from .pack import glb
from .seams import FINISH, REACH

def fits(name, wanted): return any(fnmatchcase(name, w) for w in wanted)


def targets(groups, nodes, clear=()):
    """Ambient lighting targets for a temporary whole variant.

    Match the same patterns as main(). When a painted part is selected,
    retain the other paint too. The gap shader uses their facing edges.
    """
    names = {(p, m): p + "_" + m for p, m in groups}
    nodes = tuple(nodes)
    if not nodes:
        raise ValueError("Expected one or more variant node patterns")
    for pattern in nodes:
        if not any(fnmatchcase(name, pattern) for name in names.values()):
            raise ValueError(f"Unknown variant part {pattern}")
    selected = {key for key, name in names.items() if fits(name, nodes)}
    paint = {(p, m) for p, m in names if m in FINISH and not p.startswith("wheel")}
    if selected & paint:
        selected |= paint
    return sorted(f"{m}.{p}" for p, m in selected if m not in clear)


def differs(own, base):
    """What the variant's sheet has to say itself."""
    out = {}
    for key, value in own.items():
        if key in ("units", "version") or base.get(key) == value: continue
        out[key] = {k: v for k, v in value.items() if base[key].get(k) != v} if key in BY_ENTRY and key in base else value
    return {k: v for k, v in out.items() if v != {}}


def main(whole, base, out, nodes, without=()):
    whole, base, out = Path(whole), Path(base), Path(out)
    if out.resolve().parent != base.resolve().parent: raise SystemExit(f"{out} must lie beside {base}")
    a = {r[0] + "_" + r[1]: r for r in rows(whole / "body.glb.bin", packed=True)}
    b = {r[0] + "_" + r[1]: r for r in rows(base / "body.glb.bin")}
    for name in nodes:
        if not any(fnmatchcase(n, name) for n in a): raise SystemExit(f"{whole} has no {name}")
    for name in without:
        if not any(fnmatchcase(n, name) for n in b): raise SystemExit(f"{base} has no {name} to leave out")
    odd = [n for n in a if n not in b and not fits(n, nodes)] + [n for n in b if n not in a and not fits(n, without)]
    if odd: raise SystemExit("Name what the variant brings or leaves out: " + ", ".join(odd))
    for n in a:
        if n in b and not fits(n, nodes) and len(a[n][4]) != len(b[n][4]): print(f"{n}: {len(a[n][4])} triangles in {whole.name}, {len(b[n][4])} in {base.name}, whose own is taken")
    out.mkdir(exist_ok=True)
    without = list(without)
    picked = [row for name, row in a.items() if fits(name, nodes)]
    if picked:
        # The whole body already cut its paint beside the neighbours
        # inherited from the base. Keep both the distances and the marker.
        gaps = any(row[1] in FINISH and row[6] is not None and (row[6][:, 3] != 255).any() for row in picked)
        size = glb(picked, str(out / "extra.glb.bin"), extras={"gaps": REACH} if gaps else None)
        print(out / "extra.glb.bin", size // 1024, "KB")
    own, under = (json.loads((p / "sheet.json").read_text()) for p in (whole, base))
    worn = {r[1] for n, r in b.items() if not fits(n, without)} | {r[1] for n, r in a.items() if fits(n, nodes)}
    sheet = dict(version=own.get("version", 1), id=out.name, base=base.name)
    if without: sheet["without"] = without
    sheet.update({k: v for k, v in differs(own, under).items() if k != "id"})
    lacks = worn - {*under["finishes"], *sheet.get("finishes", {})}
    if lacks: raise SystemExit(f"No finish called {sorted(lacks)}")
    (out / "sheet.json").write_text(json.dumps(sheet, indent=1) + "\n")
    print(out, "says itself:", ", ".join(sheet))


if __name__ == "__main__":
    a = argparse.ArgumentParser()
    for name in ("whole", "base", "out"): a.add_argument(name)
    a.add_argument("nodes", nargs="+")
    a.add_argument("--without", type=lambda q: q.split(","), default=[])
    a = a.parse_args()
    main(a.whole, a.base, a.out, a.nodes, a.without)
