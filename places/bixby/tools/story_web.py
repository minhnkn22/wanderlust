"""Export the Slice 1 story scene to a Compatibility threadless web page.

Usage:
    . ~/Wanderlust-native/tools/build-1480c48.env; export GODOT
    ~/Wanderlust-native/tools/py/bin/python3 places/bixby/tools/story_web.py \
        --out ~/Wanderlust-native/work/story \
        --template ~/Wanderlust-native/work/web/tpl/web_nothreads_release.zip

Stages a lean copy of places/bixby/game in OUT/game (excluding Big Sur stretches, far hills,
plants, unused cars/people/sounds), switches main_scene to res://story.tscn, enables
gl_compatibility without threads, exports to OUT/page, strips renderViaOffscreenBackBuffer,
copies Atum World web scripts, and Brotli-packs with pack.mjs.
"""
import argparse
import json
import lzma
import math
import os
import re
import shutil
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
BIXBY_GAME = HERE.parent / "game"
PINNED_ATUM = HERE.parent / "atum"
ENGINE = Path(os.environ["ATUM"]).expanduser().resolve() if "ATUM" in os.environ else (
    PINNED_ATUM if (PINNED_ATUM / "tools/play/web/ahead.js").is_file() else (Path.home() / "anka-world")
)

# Those that data/story/*/block.json parks in a street.
PARKED = {car["car"] for block in (BIXBY_GAME / "data/story").glob("*/block.json") for car in json.loads(block.read_text()).get("cars", [])}
ROAD_STRETCHES = ("bixby", "little_sur", "point_sur")
# Individual scan channels needed on Highway 1:
#   surface scans (diff, nor_gl, arm), ground-only scans (diff, nor_gl), house scans (diff, nor_gl, keep_raw for Fronts Texture2DArray).
ROAD_SCANS_SURFACE = (
    "clean_asphalt", "gravel_road", "concrete_wall_008", "weathered_plank_siding",
    "rustic_stone_wall_02", "seaworn_stone_tiles",
)
# Ground scans (read via Scanned.image() into layered Texture2DArray by Ground.surface; rock_face_03 also uses arm on bridges).
ROAD_SCANS_GROUND = (
    "grass_ground", "dry_ground_rocks", "rock_face_03", "aerial_rocks_02", "forest_leaves_04",
)
ROAD_SCANS_HOUSE = (
    "weathered_planks", "weathered_brown_planks", "roof_slates_03", "sandstone_blocks_05",
)
# Dewey Street spawn coordinates in data/story/sm; sections beyond 180 m stream on the way via later.gd.
DEWEY_AT = (438.75, 1225.599)
DEWEY_NEAR = 180.0

PRESET = """[preset.0]
name="Web"
platform="Web"
runnable=true
export_filter="all_resources"
include_filter="data/story/*,data/story/town/*,data/journey.json,data/services.json,data/road.json,data/place.json,data/road_scans.json,data/stretches/manifest.json,data/venues/*.json,assets/story/*,assets/sounds/everyday/*,assets/scans/polyhaven.json,assets/cars/model_y/*,assets/cars/model_y/scans/*,assets/cars/*/far.glb.bin,assets/cars/*/plain.glb.bin,assets/cars/*/sheet.json"
exclude_filter=""
export_path=""
[preset.0.options]
custom_template/release="{template}"
variant/extensions_support=false
variant/thread_support=false
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=false
html/canvas_resize_policy=2
html/focus_canvas_on_start=true
html/custom_html_shell="res://shell.html"
"""


def run(*words, **more):
    done = subprocess.run([str(w) for w in words], text=True, capture_output=True, timeout=600, **more)
    said = done.stdout + done.stderr
    if done.returncode or "ERROR:" in said:
        lines = [line for line in said.splitlines() if "ERROR" in line or "SCRIPT ERROR" in line or "at:" in line]
        sys.exit("\n".join(lines)[:3000] or said[-3000:])
    return said


def required_parts(src: Path, scans_dir: Path | None) -> Path:
    # Later retries missing files forever. Reject incomplete exports before replacing a working page.
    if not (src / "assets/cars/model_y/sheet.json").is_file():
        sys.exit("Missing player car. Use --no-car only for the room check.")
    scan_source = scans_dir
    if scan_source is None:
        for candidate in (src / "assets/scans", Path.home() / "wanderlust/places/bixby/game/assets/scans"):
            if (candidate / "clean_asphalt/clean_asphalt_diff.jpg").is_file():
                scan_source = candidate
                break
    if scan_source is None or not (scan_source / "polyhaven.json").is_file():
        sys.exit("Missing Highway 1 scans. Supply --scans with the Poly Haven folder.")
    rows = json.loads((scan_source / "polyhaven.json").read_text())
    for name in (*ROAD_SCANS_SURFACE, *ROAD_SCANS_GROUND, *ROAD_SCANS_HOUSE):
        if name not in rows:
            sys.exit(f"Missing road scan in polyhaven.json: {name}")
        for file in rows[name]["files"]:
            if not (scan_source / name / file).is_file():
                sys.exit(f"Missing road scan: {name}/{file}")
    for folder in ("people/lookout", "story/sm_bubueys/plants", "story/sm_bubueys/guests", "story/sm_bubueys/scans", "sounds/cafe"):
        if not (src / "assets" / folder).is_dir():
            sys.exit(f"Missing café parcel: {folder}")
    for town in [src / "data/story/sm", *(src / "data/stretches" / sid / "town" for sid in ROAD_STRETCHES)]:
        for file in ("town.json", "levels.bin", "network.json", *(("land.bin", "../ground.webp") if town.name == "town" else ())):
            if not (town / file).is_file():
                sys.exit(f"Missing town file: {town / file}")
        for row in json.loads((town / "town.json").read_text())["sections"]:
            section = town / (row["id"] + ".glb.bin")
            if not section.is_file():
                sys.exit(f"Missing street section: {section}")
    return scan_source


def stage_game(src: Path, dst: Path, parts: Path, include_car: bool, scans_dir: Path | None = None, ground_format: str = "s3tc") -> None:
    scan_source = required_parts(src, scans_dir) if include_car else scans_dir
    if dst.exists():
        shutil.rmtree(dst)
    if parts.exists():
        shutil.rmtree(parts)
    dst.mkdir(parents=True)
    parts.mkdir(parents=True)

    # Copy only what the story scene needs — stretches, café crowd/plants, distant SM sections, and Big Sur scans go into parts/.
    keep_top = [
        "project.godot",
        "story.tscn",
        "story.gd",
        "journey.gd",
        "older.gd",
        "story",
        "addons",
    ]
    for name in keep_top:
        s = src / name
        if not s.exists():
            continue
        if s.is_dir():
            shutil.copytree(s, dst / name, ignore=shutil.ignore_patterns("*.uid", "__pycache__"))
        else:
            shutil.copy2(s, dst / name)

    # Copy story data, moving Santa Monica town sections beyond 180 m of Dewey Street to parts/ so they stream on the way.
    (dst / "data").mkdir(parents=True, exist_ok=True)
    for sub in ("story", "venues"):
        s = src / "data" / sub
        if s.exists():
            shutil.copytree(s, dst / "data" / sub)
    # Defer Bubuey's heavy baked models (room.glb, yard.glb) and room_light/ into parts/data/story/sm_bubueys/room_light.pck
    # without .import files so Furnished loads them directly via GLTFDocument / Image once the player approaches Bubuey's.
    bdir = dst / "data/story/sm_bubueys"
    if (bdir / "room_light").is_dir():
        bstage = dst.parent / "_bubueys_baked_stage"
        shutil.rmtree(bstage, ignore_errors=True)
        bstage.mkdir(parents=True)
        for name in ("room.glb", "yard.glb"):
            f = bdir / name
            if f.is_file():
                shutil.move(str(f), str(bstage / name))
            imp = bdir / (name + ".import")
            if imp.is_file():
                imp.unlink()
        shutil.copytree(bdir / "room_light", bstage / "room_light", ignore=shutil.ignore_patterns("*.import", "*.uid", ".DS_Store"))
        shutil.rmtree(bdir / "room_light")
        out_pck = parts / "data/story/sm_bubueys/room_light.pck"
        out_pck.parent.mkdir(parents=True, exist_ok=True)
        print(run(os.environ["GODOT"], "--headless", "--script", ENGINE / "tools/play/parcel.gd", "--", bstage.resolve(), "res://data/story/sm_bubueys", out_pck.resolve()).strip().splitlines()[-1])
        shutil.rmtree(bstage, ignore_errors=True)
    sm_dir = dst / "data/story/sm"
    if (sm_dir / "town.json").is_file():
        sm_plan = json.loads((sm_dir / "town.json").read_text())
        sm_parts = parts / "data/story/sm"
        sm_parts.mkdir(parents=True, exist_ok=True)
        moved_sm = 0
        for row in sm_plan.get("sections", []):
            lo, hi = row["low"], row["high"]
            dx = max(lo[0] - DEWEY_AT[0], DEWEY_AT[0] - hi[0], 0.0)
            dz = max(lo[2] - DEWEY_AT[1], DEWEY_AT[1] - hi[2], 0.0)
            if math.hypot(dx, dz) >= DEWEY_NEAR:
                f = sm_dir / (row["id"] + ".glb.bin")
                if f.is_file():
                    shutil.move(str(f), str(sm_parts / f.name))
                    moved_sm += 1
        print(f"Santa Monica sections moved to parts/: {moved_sm}")

    for f in ("journey.json", "services.json", "road.json", "place.json"):
        s = src / "data" / f
        if s.exists():
            shutil.copy2(s, dst / "data" / f)

    # What one hears belongs to the first minute.
    shutil.copytree(src / "assets/sounds/everyday", dst / "assets/sounds/everyday")

    # Parcel Bubuey's scans, plants, guests, and the café crowd into parts/ (3.7 km from start).

    # Stage the 3 neighbouring Big Sur stretches into parts/data/stretches/ and write a tiny manifest.json for index.pck.
    manifest = {}
    stretches_src = src / "data/stretches"
    zstd_bin = shutil.which("zstd")
    zstd_args = ["--zstd", zstd_bin] if zstd_bin else []
    ground_targets = []
    for sid in ROAD_STRETCHES:
        sdir = stretches_src / sid
        if not (sdir / "town/town.json").is_file():
            continue
        pdir = parts / "data/stretches" / sid
        core_files = []
        for path in sorted(sdir.rglob("*")):
            if not path.is_file():
                continue
            rel = path.relative_to(sdir)
            if rel.parts[0].startswith("town2") or path.suffix in (".import", ".uid") or path.name in (".DS_Store", "growth.bin"):
                continue
            out = pdir / rel
            out.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(path, out)
            if rel.as_posix() in ("ground.webp", "floor.webp"):
                ground_targets.append((sid, out))
            # Town section .glb.bin files stream on demand via town.later; everything else is in the stretch manifest.
            if not (rel.parts[0] == "town" and path.name.endswith(".glb.bin")):
                core_files.append(rel.as_posix())
        manifest[sid] = core_files
    if ground_targets and ground_format in ("s3tc", "bptc"):
        # Store raw GPU-compressed blocks inside ATEX so HTTP .br handles wire compression and WASM avoids holding zstd+raw simultaneously.
        pack_opts = ["--pad4", "--raw"]
        if ground_format == "bptc":
            pack_opts += ["--bptc", "--out-ext", ".atex"]
        print(run(os.environ["GODOT"], "--headless", "--script", dst / "addons/anka_world/pictures_pack.gd", "--", *pack_opts, *[p.resolve() for _, p in ground_targets]).strip().splitlines()[-1])
        if ground_format == "bptc":
            for sid, p in ground_targets:
                atex = p.with_suffix(".atex")
                if atex.is_file():
                    manifest[sid].append(atex.name)
    if manifest:
        (dst / "data/stretches").mkdir(parents=True, exist_ok=True)
        (dst / "data/stretches/manifest.json").write_text(json.dumps(manifest, indent=1) + "\n")
        print(f"Big Sur stretches staged to parts/ ({ground_format}): {', '.join(f'{k} ({len(v)} core files)' for k, v in manifest.items())}")

    # Copy polyhaven.json into game/assets/scans so native/fallback open works; parcel the 11 Big Sur scans into parts/assets/road_scans.pck.
    (dst / "assets/scans").mkdir(parents=True, exist_ok=True)
    if (src / "assets/scans/polyhaven.json").is_file():
        shutil.copy2(src / "assets/scans/polyhaven.json", dst / "assets/scans/polyhaven.json")

    # Copy player car if requested (for driving steps).
    if include_car and (src / "assets/cars/model_y").exists():
        car_dst = dst / "assets/cars/model_y"
        shutil.copytree(src / "assets/cars/model_y", car_dst)
        # Slim GLBs for smaller browser download using Atum World's slim.py.
        sys.path.insert(0, str(ENGINE / "tools/play"))
        from slim import slim
        for glb in sorted(car_dst.glob("*.glb.bin")):
            raw = glb.read_bytes()
            if raw[:4] == b"glTF":
                glb.write_bytes(slim(raw))

    # Of cars that only stand about, the light copy is enough.
    for far in sorted((src / "assets/cars").glob("*/far.glb.bin")):
        if far.parent.name in PARKED:
            to = dst / "assets/cars" / far.parent.name
            to.mkdir(parents=True, exist_ok=True)
            for one in (far, far.with_name("plain.glb.bin"), far.with_name("sheet.json")):
                if one.is_file():
                    shutil.copy2(one, to / one.name)

    # A city further on travels as parcels of its own: `parcels` of its scene in journey.json. Raw files, without Godot's word beside them.
    parcel_script = ENGINE / "tools/play/parcel.gd"
    for scene in json.loads((src / "data/journey.json").read_text())["scenes"].values():
        for at in scene.get("parcels", []):
            rel = at.removeprefix("res://")
            if not (src / rel).is_dir():
                sys.exit(f"Missing parcel of a scene: {rel}")
            # The light copy of a car that also stands near the start stays in the first download; the rest comes with the parcel.
            car = rel.startswith("assets/cars/")
            if not (car and Path(rel).name in PARKED):
                shutil.rmtree(dst / rel, ignore_errors=True)
            only = None
            if car:
                only = {"body.glb.bin", "far.glb.bin", "plain.glb.bin", "sheet.json"}
                only = {name for name in only if not (dst / rel / name).is_file()}
            stage = dst.parent / "_parcel_stage"
            shutil.rmtree(stage, ignore_errors=True)
            shutil.copytree(src / rel, stage, ignore=lambda folder, names: [n for n in names if n.endswith((".import", ".uid")) or n.startswith(".") or (only and n not in only)])
            if car:
                sys.path.insert(0, str(ENGINE / "tools/play"))
                from slim import slim
                body = stage / "body.glb.bin"
                body.write_bytes(slim(body.read_bytes()))
            # Pictures of stones, plants and walls that are read at run time, packed for the graphics card: a quarter of the memory or less.
            # The picture of far plants at half its size, which nobody sees and which is 8 MB.
            raw = [stage] if rel.startswith(("assets/stones/", "assets/plants/")) else sorted(stage.rglob("*.jpg.bin"))
            if raw and not car:
                halved = ["--resize", "far.bin:768:1280", "--resize", "far_n.bin:768:1280"] if rel == "assets/plants/big_sur" else []
                print(run(os.environ["GODOT"], "--headless", "--script", dst / "addons/anka_world/pictures_pack.gd", "--", "--pad4", *halved, *zstd_args, *[p.resolve() for p in raw]).strip().splitlines()[-1])
            out_pck = parts / (rel + ".pck")
            out_pck.parent.mkdir(parents=True, exist_ok=True)
            print(run(os.environ["GODOT"], "--headless", "--script", parcel_script, "--", stage.resolve(), at, out_pck.resolve()).strip().splitlines()[-1])
            shutil.rmtree(stage)

    # Build deferred parcels (café crowd, café plants, and Big Sur road scans) into parts/.
    if (src / "assets/people/lookout").is_dir():
        out_pck = parts / "assets/people/lookout.pck"
        out_pck.parent.mkdir(parents=True, exist_ok=True)
        print(run(os.environ["GODOT"], "--headless", "--script", parcel_script, "--", (src / "assets/people/lookout").resolve(), "res://assets/people/lookout", out_pck.resolve()).strip().splitlines()[-1])
    if (src / "assets/sounds/cafe").is_dir():
        out_pck = parts / "assets/sounds/cafe.pck"
        out_pck.parent.mkdir(parents=True, exist_ok=True)
        print(run(os.environ["GODOT"], "--headless", "--script", parcel_script, "--", (src / "assets/sounds/cafe").resolve(), "res://assets/sounds/cafe", out_pck.resolve()).strip().splitlines()[-1])
    for kind in ("plants", "guests", "scans"):
        at = src / "assets/story/sm_bubueys" / kind
        if at.is_dir():
            out_pck = parts / f"assets/story/sm_bubueys/{kind}.pck"
            out_pck.parent.mkdir(parents=True, exist_ok=True)
            if kind == "scans":
                # Strip editor .import/.uid files so Scanned loads raw JPEGs cleanly via Pictures.load_texture() without missing .ctex errors.
                clean_scans = dst.parent / "_bubueys_scans_stage"
                shutil.rmtree(clean_scans, ignore_errors=True)
                shutil.copytree(at, clean_scans, ignore=shutil.ignore_patterns("*.import", "*.uid", ".DS_Store"))
                print(run(os.environ["GODOT"], "--headless", "--script", parcel_script, "--", clean_scans.resolve(), f"res://assets/story/sm_bubueys/{kind}", out_pck.resolve()).strip().splitlines()[-1])
                shutil.rmtree(clean_scans, ignore_errors=True)
            else:
                print(run(os.environ["GODOT"], "--headless", "--script", parcel_script, "--", at.resolve(), f"res://assets/story/sm_bubueys/{kind}", out_pck.resolve()).strip().splitlines()[-1])
    if scan_source is not None and (scan_source / "polyhaven.json").is_file():
        # Stage individual ATEX scan channels under parts/assets/road_scans/ (no giant .pck in MEMFS, no unused arm maps).
        scan_out = parts / "assets/road_scans"
        scan_out.mkdir(parents=True, exist_ok=True)
        scan_manifest = {"base": "res://assets/road_scans", "files": []}
        plan = (
            [(n, ("diff", "nor_gl", "arm"), False) for n in ROAD_SCANS_SURFACE]
            + [(n, ("diff", "nor_gl"), True) for n in ROAD_SCANS_GROUND]
            + [("rock_face_03", ("arm",), False)]
            + [(n, ("diff", "nor_gl"), True) for n in ROAD_SCANS_HOUSE]
        )
        for name, channels, keep_raw in plan:
            sdir = scan_source / name
            if not sdir.is_dir():
                continue
            for part in channels:
                fname = f"{name}_{part}.jpg"
                src_file = sdir / fname
                if not src_file.is_file():
                    continue
                dst_file = scan_out / name / fname
                dst_file.parent.mkdir(parents=True, exist_ok=True)
                shutil.copy2(src_file, dst_file)
                scan_manifest["files"].append({
                    "scan": name,
                    "part": part,
                    "file": f"{name}/{fname}",
                    "keep_raw": keep_raw,
                })
        print(run(os.environ["GODOT"], "--headless", "--script", dst / "addons/anka_world/pictures_pack.gd", "--", *zstd_args, scan_out.resolve()).strip().splitlines()[-1])
        (dst / "data/road_scans.json").write_text(json.dumps(scan_manifest, indent=1) + "\n")
        print(f"Road scans staged individually to parts/assets/road_scans/: {len(scan_manifest['files'])} files")

    # Configure project.godot for story start scene + gl_compatibility web renderer.
    proj = dst / "project.godot"
    text = proj.read_text()
    text = text.replace('config/name="Bixby Creek"', 'config/name="Wanderlust"')
    text = text.replace('run/main_scene="res://main.tscn"', 'run/main_scene="res://story.tscn"')
    text = text.replace("anti_aliasing/quality/screen_space_aa=2", "anti_aliasing/quality/screen_space_aa=0")
    if 'renderer/rendering_method.web=' not in text:
        text = text.replace(
            "[rendering]\n",
            '[rendering]\nrenderer/rendering_method.web="gl_compatibility"\nreflections/reflection_atlas/reflection_count=2\n',
            1,
        )
    text += "\n[audio]\ngeneral/default_playback_type.web=0\ndriver/output_latency.web=130\n"
    proj.write_text(text)


def export_web(game: Path, page: Path, parts_stage: Path, template: Path, programs: Path | None = None, no_programs: bool = False) -> None:
    if page.exists():
        shutil.rmtree(page)
    page.mkdir(parents=True)
    if parts_stage.exists():
        shutil.move(str(parts_stage), str(page / "parts"))
    (game / "export_presets.cfg").write_text(PRESET.format(template=template.resolve()))
    shutil.copy2(ENGINE / "tools/play/web/shell.html", game / "shell.html")
    # Compatibility (WebGL2) does not render mesh LODs, so pre-built .lighter.bin files are omitted to save ~5.8 MB in index.pck / MEMFS.
    # A browser's simple renderer reckons in the screen's own colours: without this, sky, car and leaves are too dark and too blue.
    run(os.environ["GODOT"], "--headless", "--path", game, "--import")
    print(run(os.environ["GODOT"], "--headless", "--path", game, "--script", "res://addons/anka_world/display/simple_files.gd").strip().splitlines()[-1])
    run(os.environ["GODOT"], "--headless", "--path", game, "--export-release", "Web", page / "index.html")

    script = page / "index.js"
    text = script.read_text()
    for wordy in (
        "webGLContextAttributes.renderViaOffscreenBackBuffer=true;webGLContextAttributes.preserveDrawingBuffer=true",
        "contextAttributes.renderViaOffscreenBackBuffer=true}",
    ):
        if text.count(wordy) == 1:
            text = text.replace(wordy, "}" if wordy.endswith("}") else "")
    old_copy = "FS.writeFile(path,new Uint8Array(buffer))"
    if text.count(old_copy) == 1:
        text = text.replace(old_copy, "try{FS.unlink(path)}catch(e){}FS.createDataFile(dir,path.slice(idx+1),new Uint8Array(buffer),true,true,true)")
    script.write_text(text)

    for fname in ("ahead.js", "renderer.js", "courier.js", "steady.js"):
        shutil.copy2(ENGINE / "tools/play/web" / fname, page / fname)
    default_programs = HERE / "story_programs.json.xz"
    src_programs = programs or (default_programs if default_programs.is_file() else None)
    if no_programs or src_programs is None:
        (page / "programs.json").write_text("[]\n")
    elif src_programs.suffix == ".xz":
        (page / "programs.json").write_bytes(lzma.decompress(src_programs.read_bytes()))
    else:
        shutil.copy2(src_programs, page / "programs.json")

    print(run("node", ENGINE / "tools/play/web/pack.mjs", page).strip())


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--template", type=Path, required=True)
    parser.add_argument("--no-car", action="store_true", help="Exclude player car for room-only first proof")
    parser.add_argument("--programs", type=Path, help="Pre-recorded programs.json (.json or .json.xz)")
    parser.add_argument("--no-programs", action="store_true", help="Write an empty programs.json (for fresh recording)")
    parser.add_argument("--scans", type=Path, help="Folder of Poly Haven scans for Big Sur road scans")
    parser.add_argument("--ground-format", choices=("s3tc", "bptc", "raw"), default="s3tc", help="GPU texture packing for Big Sur ground/floor (default: s3tc)")
    args = parser.parse_args()

    if "GODOT" not in os.environ:
        sys.exit("GODOT is not set. Source ~/Wanderlust-native/tools/build-1480c48.env first.")
    if not args.template.is_file():
        sys.exit(f"Missing web export template: {args.template}")

    out = args.out.expanduser().resolve()
    game = out / "game"
    parts_stage = out / "_parts_stage"
    page = out / "page"
    stage_game(BIXBY_GAME, game, parts_stage, include_car=not args.no_car, scans_dir=args.scans, ground_format=args.ground_format)
    export_web(game, page, parts_stage, args.template, programs=args.programs, no_programs=args.no_programs)


if __name__ == "__main__":
    main()
