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
import os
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

PRESET = """[preset.0]
name="Web"
platform="Web"
runnable=true
export_filter="all_resources"
include_filter="data/story/*,data/story/town/*,data/journey.json,data/venues/*.json,assets/story/*,assets/people/lookout/*,assets/cars/model_y/*,assets/cars/model_y/scans/*,assets/cars/*/far.glb.bin,assets/cars/*/sheet.json"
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
    done = subprocess.run([str(w) for w in words], text=True, capture_output=True, timeout=180, **more)
    said = done.stdout + done.stderr
    if done.returncode or "ERROR:" in said:
        lines = [line for line in said.splitlines() if "ERROR" in line or "SCRIPT ERROR" in line or "at:" in line]
        sys.exit("\n".join(lines)[:3000] or said[-3000:])
    return said


def stage_game(src: Path, dst: Path, include_car: bool) -> None:
    if dst.exists():
        shutil.rmtree(dst)
    dst.mkdir(parents=True)

    # Copy only what the story scene needs — exclude Bixby's 127 MB stretches, hills, plants, extra cars/people/sounds.
    keep_top = [
        "project.godot",
        "story.tscn",
        "story.gd",
        "journey.gd",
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

    # Copy story data only (not stretches, not far hills).
    (dst / "data").mkdir(parents=True, exist_ok=True)
    for sub in ("story", "venues"):
        s = src / "data" / sub
        if s.exists():
            shutil.copytree(s, dst / "data" / sub)
    for f in ("journey.json",):
        s = src / "data" / f
        if s.exists():
            shutil.copy2(s, dst / "data" / f)

    # What the real places bring with them, and those who stand about in them.
    for sub in ("assets/story", "assets/people/lookout"):
        shutil.copytree(src / sub, dst / sub)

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
            for one in (far, far.with_name("sheet.json")):
                shutil.copy2(one, to / one.name)

    # Configure project.godot for story start scene + gl_compatibility web renderer.
    proj = dst / "project.godot"
    text = proj.read_text()
    text = text.replace('config/name="Bixby Creek"', 'config/name="Wanderlust Story Slice 1"')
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


def export_web(game: Path, page: Path, template: Path, programs: Path | None = None, no_programs: bool = False) -> None:
    if page.exists():
        shutil.rmtree(page)
    page.mkdir(parents=True)
    (game / "export_presets.cfg").write_text(PRESET.format(template=template.resolve()))
    shutil.copy2(ENGINE / "tools/play/web/shell.html", game / "shell.html")
    # Pre-build lighter meshes for the player's car so a browser never computes LODs on the main thread at start.
    car_dir = game / "assets/cars/model_y"
    if car_dir.is_dir():
        print(run(os.environ["GODOT"], "--headless", "--path", game, "--script", "res://addons/anka_world/dressing/lighter_files.gd", "--", car_dir.resolve()).strip().splitlines()[-1])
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
    args = parser.parse_args()

    if "GODOT" not in os.environ:
        sys.exit("GODOT is not set. Source ~/Wanderlust-native/tools/build-1480c48.env first.")
    if not args.template.is_file():
        sys.exit(f"Missing web export template: {args.template}")

    out = args.out.expanduser().resolve()
    game = out / "game"
    page = out / "page"
    stage_game(BIXBY_GAME, game, include_car=not args.no_car)
    export_web(game, page, args.template, programs=args.programs, no_programs=args.no_programs)


if __name__ == "__main__":
    main()
