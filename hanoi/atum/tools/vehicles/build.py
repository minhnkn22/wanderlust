"""Run a measured vehicle recipe in a private workspace, with verified intermediate results."""
import argparse
import importlib.metadata
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import time

from .stages import digest, run_step, write_json


TOOLS = Path(__file__).resolve().parent
ROOT = TOOLS.parents[1]


def audit(folder, limits, *, assembled=None):
    """Inspect the saved data, including the actual materials on distance copies."""
    from . import far, traffic_contact
    import numpy as np

    whole, sheet, _ = assembled if assembled is not None else far.folder(folder)
    if sheet["id"] != folder.name:
        raise ValueError("Wrong vehicle in sheet")
    result = {}
    for level, limit in limits.items():
        path = folder / (level + ".glb.bin")
        rows = whole if level == "body" else list(far.rows(path))
        triangles = 0
        for part, material, points, normals, faces, _ in rows:
            if material not in sheet["finishes"]:
                raise ValueError(f"Missing finish in {level}/{part}/{material}")
            triangles += len(faces)
            if not faces.size or np.min(faces) < 0 or np.max(faces) >= len(points):
                raise ValueError(f"Invalid indices in {level}/{part}/{material}")
            a, b, c = points[faces].transpose(1, 0, 2)
            if (np.linalg.norm(np.cross(b - a, c - a), axis=1) <= 2e-11).any():
                raise ValueError(f"Degenerate face in {level}/{part}/{material}")
            if not np.isfinite(points).all() or not np.allclose(np.linalg.norm(normals, axis=1), 1, atol=.0001):
                raise ValueError(f"Invalid vertices in {level}/{part}/{material}")
        if not 0 < triangles <= limit:
            raise ValueError(f"{level} has {triangles} triangles, budget {limit}")
        if level in ("mid", "far") and far.missing_lamps(whole, rows, sheet):
            raise ValueError(f"Missing lamps on {level}")
        result[level] = dict(triangles=triangles, bytes=path.stat().st_size)
        if level in ("mid", "far"):
            result[level]["contact_mm"] = traffic_contact.gaps(whole, rows, sheet)
            result[level]["stray_lamps"] = far.stray_lamps(whole, rows, sheet)
    return result


def build(recipe, work, mode):
    start = time.perf_counter()
    if mode == "layout" and recipe.is_file():
        bundle = json.loads(recipe.read_text())
        spec, layout = bundle["recipe"], bundle["layout"]
    else:
        spec = json.loads((recipe / "recipe.json").read_text())
        layout = json.loads((recipe / "layout.json").read_text())
    name = spec["id"]
    if not name or Path(name).name != name or name == "..":
        raise ValueError("Expected a single vehicle name")
    output = work / mode / name
    receipt = output.parent / (name + ".json")
    # Never leave a previous pass beside interrupted or rejected outputs.
    if mode != "layout":
        receipt.unlink(missing_ok=True)
    output.mkdir(parents=True, exist_ok=True)
    if mode == "layout":
        from .layout import blockout
        return blockout(spec, layout, output)

    plan = json.loads((recipe / "pipeline.json").read_text())
    if (mode == "fit" or plan.get("quality")) and not plan.get("outline"):
        raise ValueError("A shape check needs an outline script")
    scratch = work / ".build" / name
    scratch.mkdir(parents=True, exist_ok=True)
    measured = recipe / "measured"
    for required in plan.get("measurements", []):
        if not (measured / required).is_file():
            raise FileNotFoundError(measured / required)
    for source in measured.glob("*.json"):
        destination = plan.get("aliases", {}).get(source.name, source.name)
        if Path(destination).name != destination:
            raise ValueError("Expected a local measurement file name")
        shutil.copyfile(source, scratch / destination)
    common = [recipe / f for f in ("pipeline.json", "recipe.json", "layout.json")]
    # The reduced tyre fit is only used when writing and validating traffic copies.
    # Do not relight the vehicle after a change to this step alone.
    common += [p for p in TOOLS.glob("*.py") if p.name not in ("layout.py", "visibility.py", "inspection.py", "traffic_contact.py")]
    common += list((recipe / "measure").glob("*.py"))
    common += [p for p in measured.glob("*.json") if p.name != "paints.json"]
    py = sys.executable
    packages = ("numpy", "scipy", "shapely", "meshoptimizer", "mapbox-earcut")
    runtime = dict(python=sys.version, packages={p: importlib.metadata.version(p) for p in packages})
    steps = []
    # Read the executable identity once, even for a warm multi-pass build.
    blender = None
    if mode == "release":
        binary = shutil.which(os.environ.get("BLENDER", "blender"))
        if not binary:
            raise FileNotFoundError("Release lighting needs Blender")
        blender = digest(binary)
    env = dict(os.environ, ATUM=str(ROOT), WORK=str(scratch), MEASURED=str(measured),
               PYTHONPATH=os.pathsep.join(map(str, [recipe / "measure", ROOT / "tools", ROOT, *sys.path])),
               ATUM_BAKE_CACHE="1", PYTHONDONTWRITEBYTECODE="1")

    env.pop("ATUM_CONTOURS", None)
    env.pop("ATUM_QUALITY", None)

    def command(*args, target=output, **settings):
        subprocess.run([py, *args], cwd=scratch, env=dict(env, ASSET=str(target), **settings), check=True)

    def stage(tag, inputs, outputs, action, *, lights=False):
        before = time.perf_counter()
        settings = dict(runtime)
        files = common + list(inputs)
        if lights and mode == "release":
            settings["occlusion"] = env.get("ATUM_OCCLUSION", "")
            if settings["occlusion"] == "cpu":
                files += list(TOOLS.glob("occlude_cpu*.c"))
            settings["blender"] = blender
            settings["samples"] = env.get("SAMPLES", "recipe default")
        ran = run_step(scratch / (tag + ".stamp.json"), files, outputs, settings, action)
        elapsed = round(time.perf_counter() - before, 3)
        print(f"{tag} {'built' if ran else 'reused'} in {elapsed} s", flush=True)
        steps.append(dict(stage=tag, reused=not ran, seconds=elapsed))

    def sources(section):
        return [recipe / f for f in plan[section]]

    sheets = []
    if plan.get("surfaces"):
        sheets = [scratch / "skins.pkl"]
        stage("surfaces", sources("surfaces") + [TOOLS / "visibility.py"], sheets, lambda: command(recipe / "skins.py"))
    body = [scratch / "body.pkl", scratch / "body.json"]
    stage("body", sources("body") + sheets, body, lambda: command(recipe / "body.py"))
    raw = scratch / "outline.json"
    packed = scratch / (mode + "-contours.json")
    survey = []
    if plan.get("outline"):
        survey = [recipe / plan["outline"]]
        if plan.get("quality"):
            survey += [recipe / plan["quality"], TOOLS / "inspection.py"]

        def outline(report, *mesh):
            report.unlink(missing_ok=True)
            if plan.get("quality"):
                from .inspection import score
                quality = recipe / plan["quality"]
                command(survey[0], *mesh, ATUM_CONTOURS=str(report), ATUM_QUALITY=str(quality))
                data = json.loads(report.read_text())
                result = score(data.get("traces", {}), json.loads(quality.read_text()))
                if result["failed"] or any(data.get(k) != v for k, v in result.items()):
                    raise ValueError("Incomplete or failed outline inspection")
            else:
                command(survey[0], *mesh)
                write_json(report, dict(passed=True))

        stage("outline", body + sources("body") + survey, [raw], lambda: outline(raw))

    def finish(files, meshes):
        summary = dict(id=name, mode=mode, stages=steps, meshes=meshes,
                       files={str(p.relative_to(output)): digest(p) for p in files},
                       seconds=round(time.perf_counter() - start, 3))
        if survey:
            summary["raw"] = json.loads(raw.read_text())
            if mode != "fit":
                summary["packed"] = json.loads(packed.read_text())
        write_json(receipt, summary)
        print(f"Verified {receipt} in {summary['seconds']} s")
        return summary

    if mode == "fit":
        return finish([], {})

    args = ["fast"] if mode == "preview" else []
    shell = scratch / mode / "outside"
    shell.mkdir(parents=True, exist_ok=True)
    outside = [shell / "body.glb.bin", shell / "sheet.json"]
    paints = measured / "paints.json"

    def export():
        # A previous assembly may have added interior settings to its sheet.
        (shell / "sheet.json").unlink(missing_ok=True)
        command(recipe / "export.py", *args, target=shell)

    stage(mode + "-exterior", body + [recipe / "export.py", recipe / "kit.py", TOOLS / "visibility.py"] +
          ([paints] if paints.exists() else []), outside, export, lights=True)
    ready = [output / p.name for p in outside]
    reads = outside.copy()
    if plan.get("cabin"):
        reads += body + sources("cabin") + sheets
        if plan.get("scans"):
            reads += list((ROOT / plan["scans"]).glob("*.scan.bin"))
        ready += [output / "cabin.glb.bin"]
        ready += [output / "scans" / (s + ".scan.bin") for s in plan.get("fabrics", [])]

    def assemble():
        for source in outside:
            shutil.copyfile(source, output / source.name)
        if plan.get("cabin"):
            command(recipe / "lines_cab.py")
            command(recipe / "cabexport.py", *args)

    stage(mode + "-assembly", reads, ready, assemble, lights=bool(plan.get("cabin")))
    if mode == "release":
        copies = [output / (key + ".glb.bin") for key in ("mid", "far")]
        flags = ["--far-limit", str(plan["far_limit"])] if "far_limit" in plan else []

        if plan.get("match_contact"): flags.append("--match-contact")

        def traffic():
            # A release seam can add triangles after simplification. Reject
            # an oversized saved body before building either traffic copy.
            audit(output, {"body": plan["limits"]["body"]})
            command("-m", "tools.vehicles.far", output, *flags)

        stage("traffic", ready[:2] + [TOOLS / "thin.c", TOOLS / "traffic_contact.py"], copies, traffic)
        ready += copies

    limits = {key: value for key, value in plan["limits"].items()
              if mode == "release" or key not in ("mid", "far")}
    proof = scratch / (mode + "-checks.json")
    checks = [ROOT / plan["test"], TOOLS / "visibility.py"] + survey

    if mode == "release": checks += [TOOLS / "traffic_contact.py"]

    def verify():
        if survey:
            outline(packed, ready[0])
        command(ROOT / plan["test"], output)
        result = audit(output, limits)
        for level in ("mid", "far"):
            if level in result and result[level]["stray_lamps"]:
                raise ValueError(f"Unexpected {level} wheel lamps: {result[level]['stray_lamps']}")
        if mode == "release" and plan.get("match_contact"):
            for level in ("mid", "far"):
                for part, gap in result[level]["contact_mm"].items():
                    if abs(gap) > 1.501:
                        raise ValueError(f"Traffic tyre {level}/{part} moved {gap:.3f} mm")
        write_json(proof, result)

    reports = [proof, packed] if survey else [proof]
    stage(mode + "-verify", ready + checks + sources("body"), reports, verify)
    return finish(ready, json.loads(proof.read_text()))


def install(work, mode, report, target):
    """Copy only verified outputs, leaving local notes and credits alone."""
    if mode not in ("preview", "release") or report["mode"] != mode:
        raise ValueError("Only a verified preview or release can be installed")
    if mode == "preview" and any((target / f"{level}.glb.bin").exists() for level in ("mid", "far")):
        raise ValueError("Use a separate directory for a preview, away from release traffic meshes")
    source = work / mode / report["id"]
    if source == target:
        return
    for name, expected in report["files"].items():
        dest = target / name
        dest.parent.mkdir(exist_ok=True, parents=True)
        draft = dest.with_name(dest.name + ".new")
        shutil.copyfile(source / name, draft)
        if digest(draft) != expected:
            raise RuntimeError(f"{name} changed before installation")
        os.replace(draft, dest)


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("recipe", type=Path)
    cli.add_argument("work", type=Path)
    cli.add_argument("mode", choices=("layout", "fit", "preview", "release"))
    cli.add_argument("--install", type=Path, help="Copy verified files into this asset folder")
    args = cli.parse_args()
    if args.install and args.mode in ("layout", "fit"):
        cli.error("Layout and fit do not produce a driveable vehicle")
    work = args.work.resolve()
    report = build(args.recipe.resolve(), work, args.mode)
    if args.install:
        install(work, args.mode, report, args.install.resolve())


if __name__ == "__main__":
    main()
