#!/usr/bin/env python3
"""Draw Godot pictures without a screen on Linux (Xvfb + Lavapipe software Vulkan).

    GODOT=/path/to/godot python3 tools/play/draw.py --path . --script tests/anka_screens.gd -- --pictures OUT
    GODOT=/path/to/godot python3 tools/play/draw.py --draw-pictures OUT --path game --script res://tests/views.gd

On macOS this wrapper does nothing but call Godot with the given arguments.
On Linux when DISPLAY and WAYLAND_DISPLAY are unset (or when --draw-software is passed),
it runs Godot under xvfb-run with Lavapipe software Vulkan (lvp_icd.json) and Dummy audio,
prints plainly which graphics device drew, refuses speed/benchmark runs on software rendering,
and checks written pictures with verify_views.py so blank, flat or missing pictures fail.

Wrapper options (placed before Godot arguments):
    --draw-software           force Xvfb + Lavapipe even when DISPLAY is set on Linux
    --draw-screen WxH         virtual Xvfb screen size (default 1280x720, or --resolution value)
    --draw-pictures DIR       folder of pictures to verify after Godot exits
                              (also auto-detected from -- --pictures DIR or -- --capture DIR)
    --draw-views MANIFEST     optional views.json manifest for verify_views.py
    --draw-require FIELD      repeatable --require field for verify_views.py
    --draw-timeout SECONDS    kill the whole process group if Godot runs longer than this
    --draw-speed              mark this run as a speed measurement (refused on software Vulkan)
"""
import os
import re
import shutil
import signal
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

SOFTWARE_DEVICE_RE = re.compile(r"\b(llvmpipe|lavapipe|softpipe|swiftshader)\b", re.I)
DEVICE_LINE_RE = re.compile(r"^((?:Vulkan|OpenGL|Metal|D3D12)\b.*Using Device.*|.*Using Device\s*#?\d*:.*)$", re.M)
SPEED_SCRIPT_RE = re.compile(r"(?:^|[/\\])(?:numbers|.*bench.*|fps)\.gd$", re.I)
SPEED_FLAGS = {"--benchmark", "--bench", "--speed", "--measure-speed", "--measure-fps"}
LVPIPE_CANDIDATES = (
    "/usr/share/vulkan/icd.d/lvp_icd.x86_64.json",
    "/usr/share/vulkan/icd.d/lvp_icd.aarch64.json",
    "/usr/share/vulkan/icd.d/lvp_icd.json",
    "/usr/local/share/vulkan/icd.d/lvp_icd.json",
)


def parse_args(argv):
    opts = {
        "software": False,
        "screen": None,
        "pictures": None,
        "views": None,
        "require": [],
        "timeout": None,
        "speed": False,
    }
    i = 0
    while i < len(argv):
        arg = argv[i]
        if arg in ("-h", "--help") and i == 0 and len(argv) == 1:
            print(__doc__.strip())
            raise SystemExit(0)
        if arg == "--draw-software":
            opts["software"] = True
            i += 1
        elif arg == "--draw-speed":
            opts["speed"] = True
            i += 1
        elif arg in ("--draw-screen", "--draw-pictures", "--draw-views", "--draw-require", "--draw-timeout"):
            if i + 1 >= len(argv):
                raise SystemExit(f"draw.py: {arg} needs a value")
            val = argv[i + 1]
            if arg == "--draw-require":
                opts["require"].append(val)
            elif arg == "--draw-timeout":
                opts["timeout"] = float(val)
            elif arg == "--draw-screen":
                opts["screen"] = val
            elif arg == "--draw-pictures":
                opts["pictures"] = Path(val)
            elif arg == "--draw-views":
                opts["views"] = Path(val)
            i += 2
        elif arg == "--" and i == 0:
            i += 1
            break
        else:
            break
    return opts, list(argv[i:])


def split_user_args(godot_args):
    if "--" in godot_args:
        idx = godot_args.index("--")
        return godot_args[:idx], godot_args[idx + 1:]
    return list(godot_args), []


def is_speed_request(opts, godot_args):
    if opts["speed"]:
        return True
    engine_args, user_args = split_user_args(godot_args)
    for i, tok in enumerate(engine_args):
        if tok == "--script" and i + 1 < len(engine_args):
            if SPEED_SCRIPT_RE.search(engine_args[i + 1]):
                return True
        if SPEED_SCRIPT_RE.search(tok):
            return True
    for tok in user_args:
        if tok in SPEED_FLAGS:
            return True
    return False


def detect_pictures(opts, godot_args):
    pic_dir = opts["pictures"]
    views = opts["views"]
    _, user_args = split_user_args(godot_args)
    if pic_dir is None:
        for flag in ("--pictures", "--capture"):
            if flag in user_args:
                idx = user_args.index(flag)
                if idx + 1 < len(user_args) and not user_args[idx + 1].startswith("-"):
                    pic_dir = Path(user_args[idx + 1])
                    break
    if views is None and "--views" in user_args:
        idx = user_args.index("--views")
        if idx + 1 < len(user_args):
            candidate = user_args[idx + 1]
            if not candidate.startswith("res://") and Path(candidate).is_file():
                views = Path(candidate)
    return pic_dir, views


def screen_size(opts, godot_args):
    if opts["screen"]:
        if not re.fullmatch(r"\d+x\d+", opts["screen"]):
            raise SystemExit(f"draw.py: --draw-screen must be WxH, got {opts['screen']!r}")
        return opts["screen"]
    engine_args, _ = split_user_args(godot_args)
    for i, tok in enumerate(engine_args):
        if tok == "--resolution" and i + 1 < len(engine_args) and re.fullmatch(r"\d+x\d+", engine_args[i + 1]):
            return engine_args[i + 1]
    return "1280x720"


def find_lavapipe_icd():
    env_icd = os.environ.get("VK_ICD_FILENAMES") or os.environ.get("VK_DRIVER_FILES")
    if env_icd:
        parts = [p for p in env_icd.split(os.pathsep) if p and Path(p).is_file()]
        if parts:
            return os.pathsep.join(parts)
    for path in LVPIPE_CANDIDATES:
        if Path(path).is_file():
            return path
    for root in (Path("/usr/share/vulkan/icd.d"), Path("/usr/local/share/vulkan/icd.d")):
        if root.is_dir():
            matches = sorted(root.glob("lvp_icd*.json"))
            if matches:
                return str(matches[0])
    return None


def find_device_line(output):
    m = DEVICE_LINE_RE.search(output)
    return m.group(1).strip() if m else ""


def inject_dummy_audio(godot_args):
    engine_args, user_args = split_user_args(godot_args)
    if "--audio-driver" in engine_args:
        return list(godot_args)
    out = [*engine_args, "--audio-driver", "Dummy"]
    if "--" in godot_args:
        out.extend(["--", *user_args])
    return out


def run_process(cmd, env, timeout):
    with subprocess.Popen(
        cmd,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        text=True,
        errors="replace",
        env=env,
        start_new_session=True,
    ) as proc:
        try:
            out, _ = proc.communicate(timeout=timeout)
        except BaseException as exc:
            try:
                os.killpg(proc.pid, signal.SIGKILL)
            except ProcessLookupError:
                pass
            out, _ = proc.communicate()
            if isinstance(exc, subprocess.TimeoutExpired):
                return out, None
            raise
        return out, proc.returncode


def main(argv=None, *, platform_name=None):
    argv = sys.argv[1:] if argv is None else list(argv)
    plat = sys.platform if platform_name is None else platform_name
    opts, godot_args = parse_args(argv)
    if not godot_args:
        raise SystemExit("draw.py: pass Godot arguments (for example: --path . --script ...)")

    godot = os.environ.get("GODOT", "godot")

    # On macOS, draw.py does nothing but call Godot.
    if plat == "darwin":
        done = subprocess.run([godot, *godot_args])
        return done.returncode

    no_display = not os.environ.get("DISPLAY") and not os.environ.get("WAYLAND_DISPLAY")
    want_software = opts["software"] or (plat.startswith("linux") and no_display)
    speed_run = is_speed_request(opts, godot_args)

    if want_software and speed_run:
        print(
            "draw.py: refused speed measurement under software Vulkan (Lavapipe). "
            "Software pictures check rendering only, never frame rate or GPU speed.",
            file=sys.stderr,
        )
        return 1

    env = dict(os.environ)
    final_args = list(godot_args)
    if want_software:
        xvfb = shutil.which("xvfb-run")
        if not xvfb:
            print(
                "draw.py: xvfb-run is missing. Install xvfb and mesa-vulkan-drivers "
                "(for example: sudo apt install xvfb mesa-vulkan-drivers).",
                file=sys.stderr,
            )
            return 1
        icd = find_lavapipe_icd()
        if not icd:
            print(
                "draw.py: Lavapipe Vulkan ICD (lvp_icd.json) is missing. "
                "Install mesa-vulkan-drivers (for example: sudo apt install mesa-vulkan-drivers).",
                file=sys.stderr,
            )
            return 1
        env["VK_ICD_FILENAMES"] = icd
        env["VK_DRIVER_FILES"] = icd
        env["LIBGL_ALWAYS_SOFTWARE"] = "1"
        env["GALLIUM_DRIVER"] = "llvmpipe"
        final_args = inject_dummy_audio(final_args)
        size = screen_size(opts, final_args)
        cmd = [xvfb, "-a", "-s", f"-screen 0 {size}x24", godot, *final_args]
    else:
        cmd = [godot, *final_args]

    out, code = run_process(cmd, env, opts["timeout"])
    if out:
        sys.stdout.write(out)
        if not out.endswith("\n"):
            sys.stdout.write("\n")
        sys.stdout.flush()

    device = find_device_line(out)
    used_software = want_software or bool(SOFTWARE_DEVICE_RE.search(device))
    if device:
        note = " [software renderer: not a measurement of speed]" if used_software else ""
        print(f"draw.py: card = {device}{note}", flush=True)
    elif want_software:
        print("draw.py: card = Lavapipe software Vulkan (Godot did not print an adapter line)", flush=True)

    if used_software and speed_run:
        print(
            "draw.py: refused speed measurement because a software renderer drew.",
            file=sys.stderr,
        )
        return 1

    if code is None:
        print(f"draw.py: timed out after {opts['timeout']} s", file=sys.stderr)
        return 1
    if code != 0:
        return code
    if "ERROR:" in out:
        print("draw.py: Godot printed an ERROR line", file=sys.stderr)
        return 1

    pic_dir, views = detect_pictures(opts, godot_args)
    if pic_dir is not None:
        try:
            import verify_views
            count = verify_views.verify_folder(pic_dir, manifest=views, require=opts["require"])
        except (ImportError, ValueError, OSError, KeyError) as err:
            print(f"draw.py: picture check failed: {err}", file=sys.stderr)
            return 1
        print(f"draw.py: verified {count} real picture(s) in {pic_dir}", flush=True)

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
