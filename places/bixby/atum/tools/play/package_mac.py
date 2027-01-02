"""Make a signed Mac app from a built project, and refuse one that would lack its files or start with Godot's picture.

    GODOT=... python3 package_mac.py PROJECT OUT --version 0.1.0 [--template macos.zip]
    python3 package_mac.py PROJECT --check Web [--notices EXPORT/NOTICES.txt]

PROJECT needs a macOS preset in export_presets.cfg (or PRESET for --check). OUT must be new or empty.
The app is signed ad hoc: it opens on your own Macs, and elsewhere only after right click, Open.
NOTICES.txt lies beside it, in the archive too: everybody's credits and licences, for a player to read.
Test the app that comes out, not the project: a file that the preset leaves out is missing only here.
"""
import argparse
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
from fnmatch import fnmatch
from pathlib import Path

HERE = Path(__file__).resolve().parent
# What Godot packs by itself, and what never belongs in an app.
OWN = {".gd", ".json", ".tscn", ".tres", ".gdshader", ".gdshaderinc", ".gdextension", ".import", ".uid", ".cfg", ".godot", ".res"}
QUIET = {".md", ".DS_Store", ".gitignore", ".gdignore"}


def _preset_block(preset, preset_name=None):
    if not preset_name:
        return preset
    blocks = re.split(r"(?m)^(?=\[preset\.\d+\]\s*$)", preset)
    for block in blocks:
        m = re.search(r'^name="(.*)"$', block, re.M)
        if m and m.group(1) == preset_name:
            return block
    raise ValueError(f"export_presets.cfg has no preset named {preset_name!r}")


def _place_credits(project):
    """Relative paths of credits files declared by mounted place packages under res://places/<id>/."""
    found = set()
    places = project / "places"
    if not places.is_dir():
        return found
    for manifest in sorted(places.glob("*/place.package.json")):
        if not manifest.is_file():
            continue
        try:
            said = json.loads(manifest.read_text())
        except ValueError:
            continue
        rel = said.get("credits")
        if isinstance(rel, str) and rel and not rel.startswith("/") and ".." not in Path(rel).parts:
            credit = manifest.parent / rel
            if credit.is_file():
                found.add(credit.relative_to(project).as_posix())
    return found


def left_out(project, preset, preset_name=None):
    # Data files that neither Godot's import nor the preset's filter takes along.
    block = _preset_block(preset, preset_name)
    found = re.search(r'^include_filter="(.*)"$', block, re.M)
    filters = [f.strip() for f in (found.group(1) if found else "").split(",") if f.strip()]
    credits_files = _place_credits(project)
    lost = []
    for path in sorted(project.rglob("*")):
        name = path.relative_to(project).as_posix()
        if not path.is_file() or name.startswith((".godot/", "tests/")): continue
        # Licences ask that the credits come along.
        is_credit = path.name == "CREDITS.md" or name in credits_files
        if (path.suffix in OWN | QUIET and not is_credit) or path.name in QUIET or path.name == "LICENSE": continue
        if path.with_name(path.name + ".import").exists(): continue
        # Godot's star also crosses folders.
        if not any(fnmatch(name, f) for f in filters): lost.append(name)
    return lost


def borrowed(project, block=""):
    """What of Godot's own face a player would still see: its picture while the game starts, and its icon."""
    said = dict(re.findall(r'(?m)^([\w./]+)=(.*)$', (project / "project.godot").read_text().partition("[application]")[2].partition("\n[")[0]))
    def there(key): return said.get(key, '""').strip('"') != ""
    splash = said.get("boot_splash/show_image", "true") != "false" and not there("boot_splash/image")
    return splash, not there("config/icon") and not re.search(r'(?m)^application/icon="[^"]+"$', block)


def own_face(project, preset, name):
    splash, icon = borrowed(project, _preset_block(preset, name))
    if splash:
        sys.exit("The game would start with Godot's picture. In project.godot, under [application], set boot_splash/show_image=false, or boot_splash/image to a picture of your own")
    if not re.search(r'(?m)^boot_splash/image="[^"]+"', (project / "project.godot").read_text()):
        print("Note: the window stays empty until the first frame. start_picture.gd puts the name of the game there")
    if icon: print("Note: no config/icon in project.godot, so the game wears Godot's icon")


def notices(project):
    """Whose work is in the game: the place's own list of sources beside the project, then each credit and licence inside it."""
    credits_files = _place_credits(project)
    found = [p for p in sorted(project.rglob("*")) if p.is_file()
             and not p.relative_to(project).as_posix().startswith((".godot/", "tests/"))
             and ((p.stem.upper() in ("CREDITS", "LICENSE", "LICENCE", "NOTICES", "NOTICE") and p.suffix in ("", ".md", ".txt"))
                  or p.relative_to(project).as_posix() in credits_files)]
    if (project.parent / "CREDITS.md").is_file(): found.insert(0, project.parent / "CREDITS.md")
    parts = [f"==== {p.relative_to(project.parent).as_posix()}\n\n{p.read_text().strip()}\n" for p in found]
    return "\n\n".join(parts)


def _unlock_rmtree(path):
    for item in sorted(path.rglob("*")):
        if not item.is_symlink():
            os.chmod(item, 0o755 if item.is_dir() else 0o644)
    shutil.rmtree(path)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("project", type=Path)
    parser.add_argument("out", type=Path, nargs="?")
    parser.add_argument("--version")
    parser.add_argument("--template", type=Path)
    parser.add_argument("--check", metavar="PRESET", help="Check left-out files for PRESET without exporting")
    parser.add_argument("--notices", type=Path, help="With --check, write combined credits/licences to FILE")
    args = parser.parse_args()
    project = args.project.resolve()
    if args.check:
        preset = (project / "export_presets.cfg").read_text()
        try:
            lost = left_out(project, preset, args.check)
        except ValueError as err:
            sys.exit(str(err))
        own_face(project, preset, args.check)
        if lost:
            sys.exit(f"Not in the {args.check} export, add them to include_filter: " + ", ".join(lost[:12]))
        if args.notices:
            args.notices.parent.mkdir(parents=True, exist_ok=True)
            args.notices.write_text(notices(project) + "\n")
        print(f"{args.check} export check OK")
        return
    if not args.out or not args.version:
        parser.error("OUT and --version are required unless --check is used")
    if not re.fullmatch(r"\d+(\.\d+){1,2}", args.version): parser.error("Use a version such as 0.1.0")
    out = args.out.resolve()
    if out.exists() and any(out.iterdir()): parser.error(f"{out} is not empty")
    out.mkdir(parents=True, exist_ok=True)
    godot = os.environ.get("GODOT", "godot")
    copy = out / "project"
    subprocess.run(["cp", "-Rc" if sys.platform == "darwin" else "-R", str(project), str(copy)], check=True)
    preset = (copy / "export_presets.cfg").read_text()
    preset = re.sub(r'(application/short_version)=".*"', rf'\1="{args.version}"', preset)
    if args.template:
        preset = re.sub(r'(custom_template/release)=".*"', lambda m: f'{m[1]}="{args.template.resolve()}"', preset)
    (copy / "export_presets.cfg").write_text(preset)

    def run(*words, seconds=600):
        done = subprocess.run([godot, "--headless", "--path", str(copy), *words], capture_output=True, text=True,
                              errors="replace", timeout=seconds)
        text = done.stdout + done.stderr
        if done.returncode or "ERROR:" in text: sys.exit(text[-4000:])
        return text
    if "Mac display OK" not in run("--quit-after", "2", "--script", str(HERE / "mac_display.gd"), seconds=60): sys.exit("Display check did not run")
    run("--import")
    own_face(copy, preset, "macOS")
    lost = left_out(copy, preset, "macOS")
    if lost: sys.exit("Not in the app, add them to include_filter: " + ", ".join(lost[:12]))
    archive, notice = out / "app.zip", out / "NOTICES.txt"
    if "Godot notice OK" not in run("--script", str(HERE / "godot_notice.gd"), "--", str(notice), seconds=60): sys.exit("No notice of Godot's")
    notice.write_text(notices(project) + "\n\n" + notice.read_text())
    run("--export-release", "macOS", str(archive))
    # Nobody can open what is packed inside the app.
    subprocess.run(["zip", "-jq", str(archive), str(notice)], check=True)
    subprocess.run(["ditto", "-x", "-k", str(archive), str(out)], check=True)
    apps = list(out.glob("*.app"))
    if len(apps) != 1: sys.exit("Export made no app")
    subprocess.run(["codesign", "--verify", "--deep", "--strict", str(apps[0])], check=True)
    _unlock_rmtree(copy)
    print(apps[0])
    print("sha256", hashlib.sha256(archive.read_bytes()).hexdigest())


if __name__ == "__main__":
    main()
