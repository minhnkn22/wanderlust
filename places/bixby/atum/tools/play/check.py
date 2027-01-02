"""Run a place's Godot tests on a copy that shares nothing with anybody's saved game.

    GODOT=... python3 check.py tests/checks.json                       all of them
    GODOT=... python3 check.py tests/checks.json --shard 1/3           a third, for three at once
    GODOT=... python3 check.py tests/checks.json --only walk           one
    GODOT=... python3 check.py tests/checks.json --together 4          all, in four shards side by side
    GODOT=... python3 check.py tests/checks.json --resume build/ev     resume where an interrupted run stopped
    GODOT=... python3 check.py tests/checks.json --resume build/ev --again   re-run cached passes too

checks.json:
    {"project": "../game",
     "tests": [{"name": "walk", "args": ["--slow"], "passed": "^WALK OK"}],
     "seconds": 240}

Every row is `tests/NAME.gd` beside the json, or, if there is none, NAME.gd of checks/ beside this file (water, stands), a SceneTree script that ends with quit(0) or
quit(1), or an explicit `"cmd": [...]` command (e.g. a Node or Python acceptance step). `passed` (or list `"promises"`) is output that must match.
A row fails on its exit code, on a missing line, when time runs out, and on any ERROR that Godot prints, because a script error does not
change the exit code. All rows run even if one fails. Rows with one name stay in one
shard and in order, since one may write the save that the next reads.
With `--resume DIR`, each passing row writes `DIR/<key>.json` (schema `atum.evidence/1`) and `DIR/<key>.log` with a SHA-256 digest of its watched inputs;
while those files and any declared `"leaves"` are unchanged, the passing step is skipped on subsequent runs, while failed steps are always retried.
A town in data/ that was built by other tools/streets than those beside this file fails too.
"""
import argparse
import concurrent.futures
import hashlib
import json
import os
import re
import shutil
import signal
import subprocess
import sys
import tempfile
import time
from pathlib import Path

EVIDENCE_SCHEMA = "atum.evidence/1"
IGNORE_SUFFIXES = (".uid", ".import", ".pyc")
IGNORE_PARTS = ("node_modules", "__pycache__", ".godot")


def chosen(tests, shard="1/1", only=None):
    names = list(dict.fromkeys(row["name"] for row in tests))
    if only:
        if only not in names:
            raise SystemExit(f"No test named {only}")
        return [row for row in tests if row["name"] == only]
    part, parts = map(int, shard.split("/"))
    if not 1 <= part <= parts:
        raise SystemExit("Use --shard 1/3")
    return [row for row in tests if names.index(row["name"]) % parts == part - 1]


def ended(command, seconds, env=None):
    """Its words and its exit code. Whoever runs out of time goes with everything it started: GODOT may be a script around Godot."""
    with subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace", start_new_session=True, env=env) as one:
        try:
            out, _ = one.communicate(timeout=seconds)
        except BaseException as why:
            os.killpg(one.pid, signal.SIGKILL)
            out, _ = one.communicate()
            if not isinstance(why, subprocess.TimeoutExpired): raise
            return out, None
        return out, one.returncode


def _digest_file(path, cache):
    path = Path(path).resolve()
    if path not in cache:
        h = hashlib.sha256()
        with open(path, "rb") as f:
            while block := f.read(1 << 20):
                h.update(block)
        cache[path] = h.hexdigest()
    return cache[path]


def _step_key(row):
    label = " ".join([row["name"], *row.get("args", [])])
    safe = re.sub(r"[^A-Za-z0-9_.-]+", "_", row["name"]).strip("_") or "step"
    if row.get("args"):
        short = hashlib.sha256(label.encode()).hexdigest()[:10]
        return f"{safe}-{short}"
    return safe


def _watched_files(project, folder, row):
    """Files whose content determines whether a cached acceptance answer is still valid."""
    found = []
    if row.get("watch"):
        for raw in row["watch"]:
            p = Path(raw)
            if not p.is_absolute():
                p = (folder / p).resolve()
            if p.is_file():
                found.append(p)
            elif p.is_dir():
                found.extend(sorted(f for f in p.rglob("*") if f.is_file() and f.suffix not in IGNORE_SUFFIXES and not any(part in IGNORE_PARTS for part in f.parts)))
    else:
        if project.is_dir():
            found.extend(sorted(f for f in project.rglob("*") if f.is_file() and f.suffix not in IGNORE_SUFFIXES and not any(part in IGNORE_PARTS for part in f.parts)))
    local_script = folder / f"{row['name']}.gd"
    shared_script = Path(__file__).resolve().parent / "checks" / f"{row['name']}.gd"
    if local_script.is_file():
        found.append(local_script)
    elif shared_script.is_file():
        found.append(shared_script)
    # Command scripts often live beside the checks, outside the game being tested.
    for arg in row.get("cmd", []):
        script = Path(str(arg).replace("{folder}", str(folder)).replace("{project}", str(project)))
        if script.suffix in {".py", ".sh", ".js", ".mjs", ".cjs", ".gd"} and script.is_file():
            found.append(script.resolve())
    return sorted(set(found))


def step_digest(project, folder, row, cache):
    """Stable SHA-256 digest of a row's watched inputs, command/args and expectations."""
    seen = []
    for p in _watched_files(project, folder, row):
        try:
            rel = p.relative_to(project).as_posix()
        except ValueError:
            rel = p.as_posix()
        seen.append([rel, _digest_file(p, cache)])
    meta = {"row": row, "files": seen}
    return hashlib.sha256(json.dumps(meta, sort_keys=True).encode()).hexdigest()


def _outputs(folder, row, log):
    paths = [log, *(folder / raw for raw in row.get("leaves", []))]
    if not all(path.is_file() for path in paths):
        return None
    return [_digest_file(path, {}) for path in paths]


def kept_evidence(resume_dir, folder, row, mark):
    """Return a cached passing evidence dict for `row` if inputs and output leaves match, else None."""
    ev_path = Path(resume_dir) / f"{_step_key(row)}.json"
    if not ev_path.is_file():
        return None
    try:
        found = json.loads(ev_path.read_text())
    except (OSError, ValueError):
        return None
    if not isinstance(found, dict) or found.get("schema") != EVIDENCE_SCHEMA or found.get("looked_at") != mark:
        return None
    if not found.get("outputs") or found["outputs"] != _outputs(folder, row, ev_path.with_suffix(".log")):
        return None
    # Failed steps are always retried: it may have been the machine rather than the build.
    return found if found.get("ok") else None


def save_evidence(resume_dir, tests_dir, row, mark, ok, seconds, why, out):
    folder = Path(resume_dir)
    folder.mkdir(parents=True, exist_ok=True)
    key = _step_key(row)
    (folder / f"{key}.log").write_text(out)
    record = {
        "schema": EVIDENCE_SCHEMA,
        "name": row["name"],
        "args": row.get("args", []),
        "looked_at": mark,
        "ok": bool(ok),
        "seconds": round(seconds, 2),
        "why": why,
        "leaves": list(row.get("leaves", [])),
        "outputs": _outputs(tests_dir, row, folder / f"{key}.log") if ok else None,
    }
    (folder / f"{key}.json").write_text(json.dumps(record, indent=1) + "\n")


def run(godot, project, folder, row, seconds):
    patience = max(1.0, float(os.environ.get("ATUM_PATIENCE", 1)))
    timeout_s = row.get("seconds", seconds) * patience
    env = None
    is_godot = not row.get("cmd")
    if row.get("cmd"):
        command = [str(tok).replace("{project}", str(project)).replace("{folder}", str(folder)) for tok in row["cmd"]]
    else:
        # The place's own test, or one that every place may name.
        shared = Path(__file__).resolve().parent / "checks" / f"{row['name']}.gd"
        script = f"res://tests/{row['name']}.gd" if (folder / f"{row['name']}.gd").exists() or not shared.exists() else str(shared)
        if row.get("draw"):
            draw_tool = Path(__file__).resolve().parent / "draw.py"
            draw_opts = []
            if row.get("screen"):
                draw_opts += ["--draw-screen", str(row["screen"])]
            if row.get("pictures"):
                pic = Path(row["pictures"])
                if not pic.is_absolute():
                    pic = (folder / pic).resolve()
                draw_opts += ["--draw-pictures", str(pic)]
            if row.get("views"):
                vw = Path(row["views"])
                if not vw.is_absolute():
                    vw = (folder / vw).resolve()
                draw_opts += ["--draw-views", str(vw)]
            for req in row.get("require", []):
                draw_opts += ["--draw-require", str(req)]
            command = [sys.executable, str(draw_tool), *draw_opts, "--path", str(project), "--script", script,
                       "--", *row.get("args", [])]
            env = {**os.environ, "GODOT": godot}
        else:
            command = [godot, "--headless", "--path", str(project), "--script", script,
                       "--", *row.get("args", [])]
    out, code = ended(command, timeout_s, env=env)
    if code is None:
        return out, "ran out of time"
    if (is_godot and "ERROR:" in out) or re.search(r"SCRIPT ERROR|SHADER ERROR|Parse Error|Failed to load script", out):
        return out, "printed an error"
    if code:
        return out, f"left with {code}"
    patterns = list(row.get("promises", []))
    if row.get("passed"):
        patterns.insert(0, row["passed"])
    for pat in patterns:
        if not re.search(pat, out, re.M):
            return out, f"never said {pat}"
    return out, None


def together(parts, checks, project=None, resume=None, again=False):
    """All shards at once, each in a copy of its own. Their words come out one after the other. 1 if any of them failed."""
    command = [sys.executable, __file__, str(checks), *(["--project", str(project)] if project else []),
               *(["--resume", str(resume)] if resume else []), *(["--again"] if again else [])]
    running = [subprocess.Popen([*command, "--shard", f"{i + 1}/{parts}"], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, errors="replace")
               for i in range(parts)]
    with concurrent.futures.ThreadPoolExecutor(parts) as pool:
        try:
            for said, _ in pool.map(lambda one: one.communicate(), running):
                print(said, end="", flush=True)
        except BaseException:
            for one in running: one.terminate()
            raise
    return int(any(one.returncode for one in running))


def towns(project):
    """Towns in the game's data that another state of tools/streets built: whoever tests one of those tests what no fresh clone gets."""
    sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
    try: from tools.streets import stamp
    except ImportError: return []
    out = []
    for plan in sorted((project / "data").glob("*/town.json")):
        why = stamp.older(plan.parent)
        if why: print(f"{'FAIL' if 'other tools' in why else 'note'} data/{plan.parent.name} {why}. Build it again, then all that is made from it.", flush=True)
        if why and "other tools" in why: out.append(f"data/{plan.parent.name}")
    return out


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("checks", type=Path)
    parser.add_argument("--project", type=Path, help="a built project to use in place of the one in the json")
    parser.add_argument("--shard", default="1/1")
    parser.add_argument("--only")
    parser.add_argument("--together", type=int, default=1, help="how many shards at once; each holds the whole place in memory")
    parser.add_argument("--resume", type=Path, help="evidence folder: skip passing steps whose watched files have not changed")
    parser.add_argument("--again", action="store_true", help="with --resume, re-run steps even if their evidence is still valid")
    args = parser.parse_args()
    # Whoever ends this ends what it started, and no folder of its own stays behind.
    for name in (signal.SIGTERM, signal.SIGHUP): signal.signal(name, lambda which, _: sys.exit(128 + which))
    if args.together > 1 and not args.only and args.shard == "1/1":
        raise SystemExit(together(args.together, args.checks, args.project, args.resume, args.again))
    spec = json.loads(args.checks.read_text())
    folder = args.checks.resolve().parent
    project = (args.project or folder / spec["project"]).resolve()
    rows = chosen(spec["tests"], args.shard, args.only)
    godot = os.environ.get("GODOT", "godot")
    failed = towns(project) if args.shard.startswith("1/") else []
    resume_dir = args.resume.resolve() if args.resume else None
    digest_cache = {}
    todo = []
    skipped = 0
    for row in rows:
        label = " ".join([row["name"], *row.get("args", [])])
        mark = step_digest(project, folder, row, digest_cache) if resume_dir else None
        if resume_dir and not args.again and kept_evidence(resume_dir, folder, row, mark):
            print(f"kept {label} (unchanged)", flush=True)
            skipped += 1
        else:
            todo.append((row, label, mark))
    if not todo:
        if failed:
            raise SystemExit("Failed: " + ", ".join(failed))
        print(f"{len(rows)} checks passed ({skipped} kept)")
        return
    needs_godot = any(not row.get("cmd") for row, _, _ in todo)
    needs_copy = needs_godot or any("{project}" in str(token) for row, _, _ in todo for token in row["cmd"])
    if not needs_copy:
        for row, label, mark in todo:
            began = time.time()
            out, why = run(godot, project, folder, row, spec.get("seconds", 240))
            secs = time.time() - began
            if resume_dir:
                save_evidence(resume_dir, folder, row, mark, why is None, secs, why, out)
            print(f"{'FAIL' if why else 'ok  '} {label} {secs:.0f} s" + (f": {why}" if why else ""), flush=True)
            if why:
                print(out[-6000:], flush=True)
                failed.append(label)
        if failed:
            raise SystemExit("Failed: " + ", ".join(failed))
        print(f"{len(rows)} checks passed" + (f" ({skipped} kept)" if skipped else ""))
        return
    with tempfile.TemporaryDirectory(prefix="atum-check-") as work:
        copy = Path(work) / "game"
        # A clone where the disk can do that, so that gigabytes of scenery cost nothing.
        clone = ["cp", "-Rc" if sys.platform == "darwin" else "-R", str(project), str(copy)]
        subprocess.run(clone, check=True)
        shutil.copytree(folder, copy / "tests", dirs_exist_ok=True)
        settings_file = copy / "project.godot"
        if needs_godot or settings_file.is_file():
            settings = settings_file.read_text()
            # Another name is another user:// folder, so a test can never touch a real trip.
            settings = re.sub(r"(?m)^(config/name|config/custom_user_dir_name|config/use_custom_user_dir)=.*$", "", settings)
            settings = settings.replace("[application]\n", f'[application]\nconfig/name="{Path(work).name}"\n', 1)
            if Path(work).name not in settings:
                raise SystemExit("project.godot has no [application] section")
            if settings_file.is_symlink(): settings_file.unlink()
            settings_file.write_text(settings)
        if needs_godot:
            # Pictures and models load only after Godot has imported them.
            said, code = ended([godot, "--headless", "--path", str(copy), "--import"], 600)
            if code is None: raise SystemExit("The import ran out of time\n" + said[-6000:])
        for row, label, mark in todo:
            began = time.time()
            out, why = run(godot, copy, folder, row, spec.get("seconds", 240))
            secs = time.time() - began
            if resume_dir:
                save_evidence(resume_dir, folder, row, mark, why is None, secs, why, out)
            print(f"{'FAIL' if why else 'ok  '} {label} {secs:.0f} s" + (f": {why}" if why else ""), flush=True)
            if why:
                print(out[-6000:], flush=True)
                failed.append(label)
    user = Path.home() / ("Library/Application Support/Godot/app_userdata" if sys.platform == "darwin"
                          else ".local/share/godot/app_userdata") / Path(work).name
    if Path(work).name.startswith("atum-check-") and user.is_dir():
        shutil.rmtree(user)
    if failed:
        raise SystemExit("Failed: " + ", ".join(failed))
    print(f"{len(rows)} checks passed" + (f" ({skipped} kept)" if skipped else ""))


if __name__ == "__main__":
    main()
