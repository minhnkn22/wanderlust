"""Check a fleet, or rebuild selected vehicles into a separate tree and check it.

    python3 -m tools.vehicles.fleet --report report.json
    python3 -m tools.vehicles.fleet --build WORK --jobs 2 ID OTHER_ID

Runs trusted local recipes only. One invocation per work directory. See PIPELINE.md.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import importlib.metadata
import json
import math
import os
from pathlib import Path
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory
import time

from . import build, far, rolling
from .stages import digest, run_step, write_json


def files(path):
    return sorted(p for p in path.rglob("*") if p.is_file() and "__pycache__" not in p.parts)


def read(path):
    return json.loads(path.read_text())


def check(folder, formats=None):
    """Validate and count the actual packed parts, including the inherited tyre geometry."""
    assembled = far.folder(folder)
    rows, sheet, _ = assembled
    group = "bike" if "rider" in sheet else "bus" if sheet["size"][0] > 6 else "car"
    targets = far.LEVELS[group][1]
    limits = {p.name.split(".")[0]: float("inf") for p in folder.glob("*.glb.bin")}
    required = {"extra" if "base" in sheet else "body", "mid", "far"}
    if "cabin" in sheet and "base" not in sheet:
        required.add("cabin")
    if not required.issubset(limits):
        raise ValueError(f"Missing meshes: {sorted(required - limits.keys())}")
    levels = build.audit(folder, limits, assembled=assembled)
    contact = rolling.measure(sheet, rows)
    failed = [f"rolling {key}" for key in rolling.failures(contact)]
    plates = None
    if group != "bike" and sheet.get("plates"):
        from .common_cars import plate_fit
        peak, gap = plate_fit(rows, sheet, **(formats or {}))
        if not math.isfinite(peak) or not math.isfinite(gap):
            failed.append("missing plate support")
        else:
            plates = dict(peak_mm=float(peak), gap_mm=float(gap))
            if peak >= 1.8:
                failed.append(f"body covers plate ({peak:.3f} mm from centre plane)")
            if gap >= 8.0:
                failed.append(f"unsupported plate ({gap:.3f} mm from centre plane)")
    for level, target in targets.items():
        for name in levels[level]["stray_lamps"]:
            failed.append(f"{level} lamp on {name}")
        for part, gap in levels[level]["contact_mm"].items():
            if abs(gap) > 1.501:
                failed.append(f"{level} contact {part} moved {gap:.3f} mm")
        if levels[level]["triangles"] > target:
            failed.append(f"{level} exceeds {target}")
    return dict(files={str(p.relative_to(folder)): digest(p) for p in files(folder)},
                meshes=levels, body_triangles=sum(len(r[4]) for r in rows), wheels=contact, plates=plates, failed=failed)


def schedule(source, names, pairs):
    """Order base cars before variants. A single script can also deliver both."""
    assets = {}
    for group in ("bikes", "cars"):
        for path in sorted((source / group).glob("*/sheet.json")):
            name = path.parent.name
            if name in assets or read(path)["id"] != name:
                raise ValueError(f"Duplicate or wrong vehicle: {name}")
            assets[name] = path.parent
    jobs = {}
    owners = {other: base for base, other in pairs.items()}

    def add(name, chain):
        if name not in assets:
            raise ValueError(f"No such vehicle: {name}")
        owner = owners.get(name, name)
        if owner in chain:
            raise ValueError(f"Circular base: {owner}")
        if owner in jobs:
            return
        outputs = [assets[owner]]
        base = read(outputs[0] / "sheet.json").get("base")
        if base:
            add(base, chain + [owner])
            if assets[base].parent != outputs[0].parent:
                raise ValueError(f"Base must be beside {owner}")
        if owner in pairs:
            other = assets[pairs[owner]]
            if read(other / "sheet.json").get("base") != owner or other.parent != outputs[0].parent:
                raise ValueError(f"Wrong companion for {owner}")
            outputs.append(other)
        jobs[owner] = (base, outputs)

    for name in names or assets:
        add(name, [])
    if not jobs:
        raise ValueError(f"No vehicles in {source}")
    return jobs


def release(root, work, config, source, settings, base, products):
    """Build privately. Only verified products leave the temporary directory."""
    name = products[0].name
    group = products[0].parent.name
    recipe = root / "recipes" / group / name
    target = work / "assets" / group
    cache = work / ".jobs" / name
    if any(p.is_symlink() for p in (cache, cache.parent, target, target.parent)):
        raise ValueError(f"Need a private work tree under {work}")
    cache.mkdir(parents=True, exist_ok=True)
    target.mkdir(parents=True, exist_ok=True)
    log = cache / "build.log"
    refit = name in config.get("refit", [])
    ownership = cache / "paths.json"
    owned = read(ownership) if ownership.is_file() else {}
    for item in products:
        dest = target / item.name
        if dest.is_symlink() or any(p.is_symlink() for p in dest.rglob("*")):
            raise ValueError(f"Linked destination: {dest}")
        if dest.exists() and (item.name not in owned or not dest.is_dir()):
            raise FileExistsError(f"Unmanaged destination {dest}")
        existing = {str(p.relative_to(dest)) for p in dest.rglob("*") if p.is_file()}
        if existing.difference(owned.get(item.name, [])):
            raise FileExistsError(f"Unmanaged files in {dest}, use another WORK")
    inputs = [root / "recipes/fleet.json"] + files(recipe)
    inputs.extend(p for p in files(root / "tools/vehicles") if p.suffix in (".py", ".c"))
    for item in products:
        inputs.extend(files(item))  # Includes credits, saved paint sheets and any source textures.
    if base:
        inputs += files(recipe.parent / base) + files(target / base)
    # A cabin may share a fabric scan with another car.
    inputs.extend(source.glob("cars/*/scans/*.scan.bin"))
    outputs = [p for item in products for p in files(target / item.name)]

    def run():
        env = dict(os.environ, PYTHON=sys.executable, PYTHONDONTWRITEBYTECODE="1",
                   PYTHONPATH=os.pathsep.join(map(str, [root, root / "tools", *sys.path])))
        # A previous single-model build often leaves a survey, paint or output path exported.
        for key in ("ASSET BASE CAR CELL DARKRIMS FAR FINE KEEP MEASURED NOCORNER PAINT PHOTOS PICS "
                    "SAMPLES SCRATCH SM SMOOTH TAXI TMP_BAKE WIDE WORK ATUM_CONTOURS ATUM_QUALITY").split():
            env.pop(key, None)
        env.update(ATUM=str(root), ENGINE=str(root), ATUM_WORLD=str(root))
        if not env.get("ATUM_OCCLUSION") and name in config.get("occlusion", {}):
            env["ATUM_OCCLUSION"] = config["occlusion"][name]
        if name in config.get("samples", {}):
            env["SAMPLES"] = str(config["samples"][name])
        with log.open("w") as out:
            if base:
                shutil.copytree(target / base, stage / base)
                env["BASE"] = str(stage / base)
            asset = stage / name
            env["ASSET"] = str(asset)

            def call(*args):
                subprocess.run(args, env=env, cwd=root, stdout=out, stderr=subprocess.STDOUT, check=True)

            if refit:
                call(sys.executable, "-m", "tools.vehicles.special_rolling", products[0], "--out", asset)
            else:
                joint = len(products) > 1
                if not joint:
                    asset.mkdir()
                scratch = stage if joint else stage / "work"
                if (recipe / "pipeline.json").is_file():
                    scratch = cache / "measured"  # The stage runner checks individual hashes.
                call("sh", recipe / "build.sh", scratch)
                for item in products:
                    here = stage / item.name
                    for doc in item.glob("*.md"):
                        shutil.copyfile(doc, here / doc.name)
                    if not all((here / (level + ".glb.bin")).exists() for level in ("mid", "far")):
                        call(sys.executable, "-m", "tools.vehicles.far", here)
            for item in products:
                here = stage / item.name
                tests = check(here, config.get("plates"))
                paths[item.name] = sorted(tests["files"])
                if tests["failed"]:
                    raise ValueError(f"{item.name}: {tests['failed']}")
                expected = {str(p.relative_to(item)) for p in files(item)}
                produced = tests["files"].keys()
                if expected - produced:
                    raise ValueError(f"Incomplete release: {item.name} missing {sorted(expected - produced)}")
                extra = [f for f in produced - expected if not f.endswith((".md", ".bin"))]
                if extra:
                    raise ValueError(f"Unexpected files in {item.name}: {sorted(extra)}")
    def publish():
        # A recipe can release a car and its taxi together. Roll back both
        # on an ordinary move failure. WORK remains disposable if interrupted.
        moved = []
        try:
            for item in products:
                dest = target / item.name
                old = stage / ("old-" + item.name)
                if dest.exists():
                    dest.rename(old)
                moved.append((dest, old))
                (stage / item.name).rename(dest)
            outputs[:] = [p for item in products for p in files(target / item.name)]
            write_json(ownership, paths)
        except OSError:
            for dest, old in reversed(moved):
                if dest.exists():
                    dest.rename(stage / dest.name)
                if old.exists():
                    old.rename(dest)
            raise

    with TemporaryDirectory(dir=cache) as d:
        stage = Path(d)
        paths = {}
        ran = run_step(cache / "done.json", inputs, outputs, settings, run, publish=publish)
    return "built" if ran else "reused"


def batch(root, source, names, count, work=None):
    config = read(root / "recipes/fleet.json")
    jobs = schedule(source, names, config.get("together", {}))
    settings = {}
    if work:
        if (work / "assets").resolve() in (source, root / "assets") or work.is_relative_to(source):
            raise ValueError("Build into a separate WORK directory")
        packages = ["numpy", "scipy", "shapely", "meshoptimizer", "mapbox-earcut"]
        blender = shutil.which(os.environ.get("BLENDER", "blender"))
        compiler = shutil.which("cc")
        versions = {p: importlib.metadata.version(p) for p in packages}
        for package in ("embreex", "pillow", "opencv-python-headless", "opencv-python", "opencv-contrib-python"):
            try:
                versions[package] = importlib.metadata.version(package)
            except importlib.metadata.PackageNotFoundError:
                pass
        settings = dict(python=sys.version, packages=versions, compiler_hash=digest(compiler) if compiler else None,
                        occlusion=os.environ.get("ATUM_OCCLUSION", ""),
                        explicit_blender=bool(os.environ.get("BLENDER")),
                        blender=blender, blender_hash=digest(blender) if blender else None)
    report = {}
    pending = {}

    def execute(name, base, products):
        if base:
            pending[base].result()
        start = time.perf_counter()
        action = release(root, work, config, source, settings, base, products) if work else "checked"
        bundle = {}
        for item in products:
            here = work / "assets" / item.parent.name / item.name if work else item
            bundle[item.name] = check(here, config.get("plates"))
        elapsed = round(time.perf_counter() - start, 3)
        failed = [k for k, v in bundle.items() if v["failed"]]
        print(f"{action} {name} in {elapsed}s" + (f", failed {failed}" if failed else ""), flush=True)
        return dict(action=action, seconds=elapsed, assets=bundle)

    with ThreadPoolExecutor(max_workers=count) as pool:
        # Submit independent work before any worker can wait on a variant.
        for name, (base, products) in sorted(jobs.items(), key=lambda item: bool(item[1][0])):
            job = pool.submit(execute, name, base, products)
            for product in products:
                pending[product.name] = job
        for name in jobs:
            try:
                report[name] = pending[name].result()
            except Exception as exc:
                report[name] = {"error": str(exc)}
                print(f"{name}: {exc}", file=sys.stderr)
    return report


def main():
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("ids", nargs="*", help="Folder names. Default: every car and bike")
    cli.add_argument("--jobs", type=int, default=1, help="Concurrent recipes")
    cli.add_argument("--report", type=Path, help="Write file hashes, timings, wheel and triangle data")
    mode = cli.add_mutually_exclusive_group()
    mode.add_argument("--assets", type=Path, help="Check a copy of the assets directory")
    mode.add_argument("--build", type=Path, help="Release into WORK/assets, leaving installed vehicles alone")
    args = cli.parse_args()
    if args.jobs < 1:
        cli.error("Need at least one job")
    root = build.ROOT
    result = batch(root, (args.assets or root / "assets").resolve(), args.ids, args.jobs,
                   args.build.resolve() if args.build else None)
    if args.report:
        write_json(args.report, result)
    return int(any("error" in job or any(v["failed"] for v in job["assets"].values()) for job in result.values()))


if __name__ == "__main__":
    raise SystemExit(main())
