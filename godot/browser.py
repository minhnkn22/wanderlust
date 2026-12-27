"""Malibu for a browser, from the native build:  python3 godot/browser.py BUILD OUT [--template ZIP] [--only shaders|data|page]

BUILD is the folder that build.mjs made (it holds MalibuOne) and stays as it is. OUT gets `game`, a copy turned for the simple renderer, and `page`, what a web server hands out:

  data     like pieces of each section joined, models and pictures made smaller for the way
  parts    the sections of the road, and the music, beside the page: the game asks for them while somebody drives (onward/later.gd)
  shaders  turned by the engine's display/simple_files.gd
  page     exported by Godot's official web template without threads, with the engine's two corrections, and packed with Brotli

Needs GODOT, numpy, Pillow and node. docs/godot-browser.md says why each step is there and what it saved.
"""
import argparse
import json
import lzma
import os
import re
import shutil
import subprocess
import sys
from concurrent.futures import ThreadPoolExecutor
from io import BytesIO
from pathlib import Path

HERE = Path(__file__).resolve().parent
ENGINE = Path(os.environ.get("ATUM", HERE / "../../anka-world")).expanduser().resolve()


def run(*words, **more):
    done = subprocess.run([str(w) for w in words], text=True, capture_output=True, timeout=600, **more)
    said = done.stdout + done.stderr
    if done.returncode or "ERROR" in said:
        sys.exit("\n".join(line for line in said.splitlines() if "ERROR" in line or "at:" in line)[:3000] or said[-3000:])
    return said


def picture(raw):
    """A PNG as WebP, if that is smaller. What cannot be seen through stays as exact as its colours."""
    from PIL import Image
    im = Image.open(BytesIO(raw))
    im = im.convert("RGBA" if im.mode in ("RGBA", "LA", "P") else "RGB")
    out = BytesIO()
    im.save(out, "WEBP", quality=90, alpha_quality=100, method=5)
    return out.getvalue() if out.tell() < len(raw) else raw


def data(build, game, page):
    sys.path.insert(0, str(ENGINE / "tools/play"))
    from join import join
    from slim import slim
    here, there, parts = build / "data", game / "data", page / "parts/data"
    shutil.rmtree(there, ignore_errors=True)
    shutil.rmtree(page / "parts", ignore_errors=True)
    parts.mkdir(parents=True)
    there.mkdir(parents=True)
    world = json.loads((here / "world.json").read_text())
    # Only the full renderer opens these: skin, hair and cloth under the light of the place, and what the beach grows. Found by playing a copy and looking which files had been read.
    unread = re.compile(r"people-.*\.(shade|map\.webp)\.bin|(sand|beach_plants)/.*")
    sections = {row["id"] + ".glb.bin" for row in world["parts"]}
    # Counted by their corners (architecture records), or drawn by where they stand (cards).
    whole = [k for k, s in world["specs"].items() if s["kind"] in ("glass", "wall", "canopy")]
    pieces = [0, 0]
    # Nobody stands near the first stop. These come as one file a little later (onward/later.gd, bring).
    crowd = "people"
    # Stones and people are set down before the ground they lie on has come.
    print(run(os.environ["GODOT"], "--headless", "--path", build, "--", "--write-soil", (there / "soil.bin").resolve()).strip().splitlines()[-1])

    def one(path):
        name = path.relative_to(here)
        if unread.fullmatch(str(name)):
            return True, 0
        raw = path.read_bytes()
        if raw[:4] == b"glTF":
            if str(name) in sections:
                raw, before, after = join(raw, ["surface*"], whole)
                pieces[0] += before
                pieces[1] += after
            raw = slim(raw)
        elif raw[:4] == b"\x89PNG":
            raw = picture(raw)
        if name.parts[0] == crowd:
            to = page / "crowd" / name.relative_to(crowd)
            to.parent.mkdir(parents=True, exist_ok=True)
            to.write_bytes(raw)
            return True, len(raw)
        later = str(name) in sections or name.name in ("music1.bin", "music2.bin")
        to = (parts if later else there) / name
        to.parent.mkdir(parents=True, exist_ok=True)
        to.write_bytes(raw)
        return later, len(raw)

    with ThreadPoolExecutor(3) as many:
        sizes = list(many.map(one, sorted(p for p in here.rglob("*") if p.is_file())))
    # Pre-compress standalone textures to S3TC (DXT1/DXT5) + zstd so the browser uploads them directly at 4x-8x less VRAM without CPU decoding or mipmap generation.
    flip_names = [
        "coast_sand_02.webp.bin", "coast_sand_02_n.webp.bin", "coast_sand_04_diff.webp.bin",
        "coast_sand_04_nor_gl.webp.bin", "grass_path_3.webp.bin",
        "kiara_interior.webp.bin", "lythwood_lounge.webp.bin", "illovo_beach_balcony.webp.bin",
    ]
    pack_args = []
    for name in flip_names:
        pack_args += ["--flip", name]
    pack_args += ["--resize", "coast_sand_04_diff.webp.bin:1024:1024"]
    zstd_bin = shutil.which("zstd")
    if zstd_bin:
        pack_args += ["--zstd", zstd_bin]
    print(run(os.environ["GODOT"], "--headless", "--script", HERE / "malibu/addons/anka_world/pictures_pack.gd", "--", *pack_args, there.resolve(), (page / "crowd").resolve()).strip().splitlines()[-1])
    # A browser would make them anew at each start.
    print(run(os.environ["GODOT"], "--headless", "--path", build, "--script", "res://addons/anka_world/dressing/lighter_files.gd", "--", *(there.resolve() / one for one in ("cars", "cabin.glb.bin", "forecourt")), (page / "crowd").resolve()).strip().splitlines()[-1])
    print(run(os.environ["GODOT"], "--headless", "--script", ENGINE / "tools/play/parcel.gd", "--", page / "crowd", f"res://data/{crowd}", parts / f"{crowd}.pck").strip().splitlines()[-1])
    shutil.rmtree(page / "crowd")
    print(f"Sections: {pieces[0]} pieces to {pieces[1]}. With the game {sum(p.stat().st_size for p in there.rglob('*') if p.is_file()) / 1e6:.0f} MB, on the way {sum(p.stat().st_size for p in parts.rglob('*') if p.is_file()) / 1e6:.0f} MB, unpacked")


def shaders(build, game, overlay=(), beside=None):
    """Everything but the data, turned for the simple renderer. `overlay` lies newer scripts over it, for work in progress."""
    game.mkdir(parents=True, exist_ok=True)
    subprocess.run(["rsync", "-a", "--delete", "--exclude", "/data", "--exclude", "/.godot", f"{build}/", f"{game}/"], check=True)
    for folder in overlay:
        shutil.copytree(folder, game / "addons/anka_world" if folder.name == "anka_world" else game, dirs_exist_ok=True, ignore=shutil.ignore_patterns("*.uid", "ground.gdshader", "apron.gdshader", "facade.gdshader", "addons"))
    settings = game / "project.godot"
    text = settings.read_text()
    if beside:
        shutil.copy(beside, game / "beside.gd")
        text += '\n[autoload]\nBeside="*res://beside.gd"\n'
    if "[rendering]" not in text or "rendering_method.web" in text:
        sys.exit("project.godot is not as expected")
    # A browser would play each sound by itself, past the game's filters and its mixing desk. The game mixes, as everywhere else.
    text += "\n[audio]\ngeneral/default_playback_type.web=0\ndriver/output_latency.web=130\n"
    # Godot's default 64-slot reflection atlas allocates 128 cubemaps (256 MB) in GLES3 even when only one ReflectionProbe exists.
    settings.write_text(text.replace("[rendering]\n", '[rendering]\nrenderer/rendering_method.web="gl_compatibility"\nreflections/reflection_atlas/reflection_count=2\n', 1))
    print(run(os.environ["GODOT"], "--headless", "--path", game, "--script", "res://addons/anka_world/display/simple_files.gd").strip().splitlines()[-1])


PRESET = """[preset.0]
name="Web"
platform="Web"
runnable=true
export_filter="all_resources"
include_filter="data/*.bin,data/*.json,data/*.txt"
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


BOOT_DIRS = ("trees", "boulders", "walls", "drivers", "forecourt")
BOOT_FILES = (
    "pacific.bin", "footing.bin", "cabin.glb.bin", "cabin.lighter.bin",
    "vehicle.glb.bin", "sky-low.webp.bin", "sky-high.webp.bin", "ground-survey.webp.bin",
    "plates.png.bin", "lot.json", "yards.json", "kerb.json", "highway.json", "beaches.json",
    "beach_0.bin", "beach_1.bin",
)
BOOT_PREFIXES = (
    "people-f01", "people-f02", "people-f12", "people-m01", "people-m05", "people-pf",
    "coast_sand", "grass_path", "aerial_rocks", "rocky_terrain", "kiara_interior",
    "lythwood_lounge", "illovo_beach_balcony", "art_", "oak_", "linen_", "plaster_",
    "japanese_cedar",
)


def _boot_paths(data_dir):
    """Files read exclusively once during _ready(), packed into boot.pck so main.gd can unlink it from Emscripten MEMFS afterwards."""
    out = []
    for sub in BOOT_DIRS:
        p = data_dir / sub
        if p.is_dir():
            out.extend(f for f in p.rglob("*") if f.is_file())
    cars = data_dir / "cars"
    if cars.is_dir():
        for f in cars.rglob("*"):
            if f.is_file() and f.name in ("body.glb.bin", "body.lighter.bin", "far.glb.bin", "far.lighter.bin"):
                out.append(f)
    for f in data_dir.iterdir():
        if f.is_file() and (f.name in BOOT_FILES or f.name.startswith(BOOT_PREFIXES)):
            out.append(f)
    return sorted(set(out))


def export(game, page, template):
    (game / "export_presets.cfg").write_text(PRESET.format(template=template.resolve()))
    shutil.copy(ENGINE / "tools/play/web/shell.html", game)
    shell_patch = HERE.parent / "docs/proposals/shell-bootpack.patch"
    if shell_patch.exists() and "boot.pck" not in (game / "shell.html").read_text():
        run("patch", "-p0", str(game / "shell.html"), str(shell_patch))
    for old in list(page.glob("index.*")) + list(page.glob("boot.pck*")):
        old.unlink()
    data_dir = game / "data"
    boot_stage = game.parent / "_boot_stage"
    shutil.rmtree(boot_stage, ignore_errors=True)
    moved = []
    try:
        for src in _boot_paths(data_dir):
            rel = src.relative_to(data_dir)
            dst = boot_stage / rel
            dst.parent.mkdir(parents=True, exist_ok=True)
            shutil.move(str(src), str(dst))
            moved.append((src, dst))
        if moved:
            print(run(os.environ["GODOT"], "--headless", "--script", ENGINE / "tools/play/parcel.gd", "--", boot_stage.resolve(), "res://data", (page / "boot.pck").resolve()).strip().splitlines()[-1])
        run(os.environ["GODOT"], "--headless", "--path", game, "--export-release", "Web", page / "index.html")
    finally:
        for src, dst in moved:
            if dst.exists():
                src.parent.mkdir(parents=True, exist_ok=True)
                shutil.move(str(dst), str(src))
        shutil.rmtree(boot_stage, ignore_errors=True)
    # Emscripten draws into a picture of its own and copies it to the page each frame, asking the graphics card twice how it stands. Godot draws a whole window every time and needs none of it.
    script = page / "index.js"
    text = script.read_text()
    for wordy in ("webGLContextAttributes.renderViaOffscreenBackBuffer=true;webGLContextAttributes.preserveDrawingBuffer=true", "contextAttributes.renderViaOffscreenBackBuffer=true}"):
        if text.count(wordy) != 1:
            sys.exit("index.js: this template copies its picture to the page in another way")
        text = text.replace(wordy, "}" if wordy.endswith("}") else "")
    # Zero-copy handoff into Emscripten MEMFS: FS.writeFile copies index.pck into a 1.125x oversized Uint8Array, doubling peak memory.
    old_copy = "FS.writeFile(path,new Uint8Array(buffer))"
    if text.count(old_copy) != 1:
        sys.exit("index.js: unexpected copy_to_fs implementation")
    text = text.replace(old_copy, "try{FS.unlink(path)}catch(e){}FS.createDataFile(dir,path.slice(idx+1),new Uint8Array(buffer),true,true,true)")
    script.write_text(text)
    for script in ("ahead.js", "renderer.js", "courier.js", "steady.js"):
        shutil.copy(ENGINE / "tools/play/web" / script, page)
    ahead_patch = HERE.parent / "docs/proposals/ahead-memory.patch"
    if ahead_patch.exists() and "releaseSource" not in (page / "ahead.js").read_text():
        run("patch", "-p0", str(page / "ahead.js"), str(ahead_patch))
    # The shaders that a run of the game asked for (tests/browser/try.mjs with TOUR and PROGRAMS), made while the files travel.
    (page / "programs.json").write_bytes(lzma.decompress((HERE / "browser_programs.json.xz").read_bytes()))
    pack_script = ENGINE / "tools/play/web/pack.mjs"
    pack_patch = HERE.parent / "docs/proposals/pack-bootpack.patch"
    temp_pack = None
    if pack_patch.exists() and "boot.pck" not in pack_script.read_text():
        temp_pack = game.parent / "_pack.mjs"
        shutil.copy(pack_script, temp_pack)
        run("patch", "-p0", str(temp_pack), str(pack_patch))
        pack_script = temp_pack
    try:
        print(run("node", pack_script, page).strip())
    finally:
        if temp_pack and temp_pack.exists():
            temp_pack.unlink()


def main():
    ask = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ask.add_argument("build", type=Path)
    ask.add_argument("out", type=Path)
    ask.add_argument("--template", type=Path)
    ask.add_argument("--only", choices=["shaders", "data", "page"])
    ask.add_argument("--overlay", type=Path, nargs="*", default=[], help="folders of newer scripts: the game's, and an engine's addons/anka_world")
    ask.add_argument("--beside", type=Path, help="a script that runs beside the game, such as tests/browser/views.gd: never for players")
    a = ask.parse_args()
    build = a.build.resolve() / "MalibuOne"
    game, page = a.out.resolve() / "game", a.out.resolve() / "page"
    page.mkdir(parents=True, exist_ok=True)
    if a.only in (None, "data"):
        data(build, game, page)
    if a.only in (None, "shaders", "page"):
        shaders(build, game, a.overlay, a.beside)
    if a.only in (None, "page"):
        if not a.template:
            sys.exit("--template: web_nothreads_release.zip out of Godot's official export templates")
        export(game, page, a.template)


if __name__ == "__main__":
    main()
