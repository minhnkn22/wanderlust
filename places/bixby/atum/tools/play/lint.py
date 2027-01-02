#!/usr/bin/env python3
"""Check every GDScript of a project with Godot's own parser, type checker and warnings, without a window.

    GODOT=/path/to/godot python3 tools/play/lint.py [PROJECT_OR_REPO] [PATH...]
    GODOT=/path/to/godot python3 tools/play/lint.py --include-addons addons/anka_world

Works whether project.godot lies at the repository root (as Veil) or in game/ (as Novino).
Uses Godot's own `--headless --check-only` over a temporary symlinked view of the project so
it never edits project.godot or writes into the repository, never runs autoloads or game code,
and checks all scripts in a single Godot startup when clean.

In a game project, files under addons/ are skipped and Godot's gdscript/warnings/exclude_addons
is enabled so addon files are not reported. Pass --include-addons (or name a path under addons/)
to lint addon files themselves.

Why Godot itself and not gdtoolkit (MIT): gdtoolkit maintains a separate Lark grammar that lags
behind Godot 4.x syntax and has no project context (preloads, extends, class_name, engine APIs
or Godot's type checker), so it can both reject valid Godot 4.7 code and miss real errors that
Godot rejects. Godot 4.7.2 is already required to run and test any project here.
"""
import argparse
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from pathlib import Path

# High-signal Godot 4.7 GDScript warnings treated as errors unless the project explicitly sets them to 0.
DEFAULT_WARNINGS = (
    "unassigned_variable",
    "unassigned_variable_op_assign",
    "unreachable_code",
    "unreachable_pattern",
    "standalone_expression",
    "standalone_ternary",
    "assert_always_false",
    "confusable_identifier",
    "confusable_local_usage",
    "get_node_default_without_onready",
    "onready_with_export",
)

SKIP_DIRS = {".godot", ".git", "atum", "build", "node_modules", "__pycache__"}
CLASS_NAME_RE = re.compile(r"^\s*class_name\s+[A-Za-z_]\w*\b", re.M)
RES_SCRIPT_RE = re.compile(r"res://([^\s:\"')]+?\.gd)(?::(\d+))?")
BATCH_NAME = "_atum_lint_batch.gd"
CONSEQUENCE = "Failed to compile depended scripts"
LEAVING_RE = re.compile(r"ObjectDB instances? (?:were|was) leaked|resources? still in use at exit")


class LintError(Exception):
    pass


def find_project(target):
    """Locate the Godot project folder (target itself if it has project.godot, else target/game)."""
    base = Path(target).resolve()
    if (base / "project.godot").is_file():
        return base
    if (base / "game/project.godot").is_file():
        return base / "game"
    raise LintError(f"No project.godot found in {base} or {base / 'game'}")


def resolve_target_and_paths(target, paths):
    """Allow either `lint.py [PROJECT] [PATH...]` or `lint.py PATH...` from inside a project."""
    base = Path(target).resolve()
    if (base / "project.godot").is_file() or (base / "game/project.godot").is_file():
        return find_project(base), list(paths)
    cwd = Path.cwd().resolve()
    if (cwd / "project.godot").is_file() or (cwd / "game/project.godot").is_file():
        proj = find_project(cwd)
        cand = (cwd / target).resolve()
        try:
            cand.relative_to(proj)
            return proj, [str(cand), *paths]
        except ValueError:
            pass
    raise LintError(f"No project.godot found in {base} or {base / 'game'}")


def collect_scripts(project, paths=(), *, include_addons=False):
    """Return sorted relative POSIX paths of .gd files to check under `project`."""
    project = Path(project).resolve()
    found = set()
    if paths:
        for raw in paths:
            p = Path(raw)
            full = p.resolve() if p.is_absolute() else (project / p).resolve()
            if not full.exists():
                raise LintError(f"Path not found: {raw}")
            try:
                full.relative_to(project)
            except ValueError as err:
                raise LintError(f"{raw} lies outside project {project}") from err
            if full.is_file():
                if full.suffix == ".gd":
                    found.add(full.relative_to(project).as_posix())
            else:
                for item in sorted(full.rglob("*.gd")):
                    if item.is_file():
                        rel = item.relative_to(project)
                        if not any(part in SKIP_DIRS for part in rel.parts):
                            found.add(rel.as_posix())
        return sorted(found)

    skip = set(SKIP_DIRS)
    if not include_addons:
        skip.add("addons")
    for item in sorted(project.rglob("*.gd")):
        if not item.is_file():
            continue
        rel = item.relative_to(project)
        if any(part in skip for part in rel.parts):
            continue
        if rel.as_posix() == BATCH_NAME:
            continue
        found.add(rel.as_posix())
    return sorted(found)


def merge_project_godot(text, *, exclude_addons=True, strict=False, extra_warnings=()):
    """Return project.godot text with GDScript warning settings enabled for linting."""
    lines = text.splitlines(keepends=True)
    # Locate [debug] section and existing gdscript/warnings/* keys.
    existing = {}
    debug_idx = None
    in_debug = False
    section_re = re.compile(r"^\s*\[([^\]]+)\]\s*$")
    kv_re = re.compile(r"^\s*(gdscript/warnings/[\w]+)\s*=\s*(.+?)\s*$")

    out_lines = []
    for line in lines:
        sm = section_re.match(line)
        if sm:
            in_debug = sm.group(1) == "debug"
            if in_debug:
                debug_idx = len(out_lines)
            out_lines.append(line)
            continue
        if in_debug:
            km = kv_re.match(line)
            if km:
                key, val = km.group(1), km.group(2)
                if key == "gdscript/warnings/enable":
                    out_lines.append("gdscript/warnings/enable=true\n")
                    existing[key] = "true"
                    continue
                if key == "gdscript/warnings/exclude_addons":
                    out_lines.append(f"gdscript/warnings/exclude_addons={'true' if exclude_addons else 'false'}\n")
                    existing[key] = "true" if exclude_addons else "false"
                    continue
                if strict and val == "1":
                    out_lines.append(f"{key}=2\n")
                    existing[key] = "2"
                    continue
                existing[key] = val
        out_lines.append(line)

    additions = []
    if "gdscript/warnings/enable" not in existing:
        additions.append("gdscript/warnings/enable=true\n")
    if "gdscript/warnings/exclude_addons" not in existing:
        additions.append(f"gdscript/warnings/exclude_addons={'true' if exclude_addons else 'false'}\n")
    for w in (*DEFAULT_WARNINGS, *extra_warnings):
        key = f"gdscript/warnings/{w}"
        if key not in existing:
            additions.append(f"{key}=2\n")

    if additions:
        if debug_idx is not None:
            insert_at = debug_idx + 1
            out_lines[insert_at:insert_at] = additions
        else:
            if out_lines and not out_lines[-1].endswith("\n"):
                out_lines[-1] += "\n"
            out_lines.append("\n[debug]\n")
            out_lines.extend(additions)
    return "".join(out_lines)


def _stage_project(project, work, *, exclude_addons=True, strict=False, extra_warnings=()):
    """Create a lightweight symlinked project view in `work` with an augmented project.godot."""
    for child in sorted(project.iterdir()):
        if child.name in ("project.godot", ".godot", ".git", BATCH_NAME):
            continue
        (work / child.name).symlink_to(child)
    orig = (project / "project.godot").read_text(encoding="utf-8", errors="replace")
    (work / "project.godot").write_text(
        merge_project_godot(orig, exclude_addons=exclude_addons, strict=strict, extra_warnings=extra_warnings),
        encoding="utf-8",
    )
    # Reuse existing class cache and imported resources without mutating the user's .godot directory.
    if (project / ".godot").is_dir():
        (work / ".godot").mkdir(exist_ok=True)
        for fname in ("global_script_class_cache.cfg", "extension_list.cfg"):
            src = project / ".godot" / fname
            if src.is_file():
                shutil.copy2(src, work / ".godot" / fname)
        imp = project / ".godot/imported"
        if imp.is_dir():
            (work / ".godot/imported").symlink_to(imp)


def _needs_class_import(project, scripts, work):
    if (work / ".godot/global_script_class_cache.cfg").is_file():
        return False
    for rel in scripts:
        if CLASS_NAME_RE.search((project / rel).read_text(encoding="utf-8", errors="replace")):
            return True
    return False


def _run_godot(godot, work, args, timeout):
    cmd = [godot, "--headless", "--path", str(work), *args]
    res = subprocess.run(cmd, stdin=subprocess.DEVNULL, capture_output=True, text=True, errors="replace", timeout=timeout)
    return res.returncode, res.stdout + res.stderr


def _write_batch(work, scripts):
    lines = ["extends SceneTree\n"]
    for idx, rel in enumerate(scripts):
        lines.append(f'const _S{idx} := preload("res://{rel}")\n')
    (work / BATCH_NAME).write_text("".join(lines), encoding="utf-8")


def _extract_diagnostics(output, *, exclude_addons=True):
    """Extract Godot diagnostic blocks, filtering out addon-only lines and internal batch noise."""
    lines = output.splitlines()
    diags = []
    failing_scripts = set()
    i = 0
    while i < len(lines):
        line = lines[i]
        is_diag = any(tag in line for tag in ("SCRIPT ERROR:", "Parse Error:", "ERROR:", "WARNING:"))
        if not is_diag:
            i += 1
            continue
        block = [line]
        j = i + 1
        while j < len(lines) and (lines[j].startswith((" ", "\t")) or lines[j].strip().startswith("at:")):
            block.append(lines[j])
            j += 1
        text = "\n".join(block)
        if LEAVING_RE.search(line):
            i = j
            continue
        refs = [m.group(1) for m in RES_SCRIPT_RE.finditer(text)]
        user_refs = [r for r in refs if r != BATCH_NAME]
        # Skip noise from the synthetic batch loader complaining that a preloaded file failed
        # (the real error for that file is already reported in its own block).
        if refs and all(r == BATCH_NAME for r in refs) and "Could not preload resource" in text:
            i = j
            continue
        if f'Failed to load script "res://{BATCH_NAME}"' in text:
            i = j
            continue
        if exclude_addons and user_refs and all(r.startswith("addons/") for r in user_refs):
            i = j
            continue
        for r in user_refs:
            if not (exclude_addons and r.startswith("addons/")):
                failing_scripts.add(r)
        diags.append(text)
        i = j
    return diags, failing_scripts


def lint(target=".", paths=(), *, godot=None, include_addons=False, strict=False, extra_warnings=(), timeout=None):
    """Lint all matching GDScript files in `target`. Returns (checked_count, diagnostics, elapsed_s)."""
    t0 = time.perf_counter()
    project, resolved_paths = resolve_target_and_paths(target, paths)
    scripts = collect_scripts(project, resolved_paths, include_addons=include_addons)
    if not scripts:
        return 0, [], time.perf_counter() - t0

    # If user explicitly targeted paths under addons/, do not exclude addons in Godot.
    exclude_addons = not include_addons and not any(s.startswith("addons/") for s in scripts)
    godot_bin = godot or os.environ.get("GODOT", "godot")

    all_diags = []
    seen_diags = set()

    with tempfile.TemporaryDirectory(prefix="atum-lint-") as tmp:
        work = Path(tmp)
        _stage_project(project, work, exclude_addons=exclude_addons, strict=strict, extra_warnings=extra_warnings)
        if _needs_class_import(project, scripts, work):
            _run_godot(godot_bin, work, ["--import"], timeout)

        remaining = list(scripts)
        max_rounds = 12
        for _ in range(max_rounds):
            if not remaining:
                break
            if len(remaining) == 1:
                code, out = _run_godot(godot_bin, work, ["--check-only", "--script", f"res://{remaining[0]}"], timeout)
                diags, _ = _extract_diagnostics(out, exclude_addons=exclude_addons)
                for d in diags:
                    if d not in seen_diags:
                        seen_diags.add(d)
                        all_diags.append(d)
                if code != 0 and not diags:
                    all_diags.append(f"Godot exited with {code} on res://{remaining[0]}:\n{out.strip()}")
                break

            _write_batch(work, remaining)
            code, out = _run_godot(godot_bin, work, ["--check-only", "--script", f"res://{BATCH_NAME}"], timeout)
            diags, failed_now = _extract_diagnostics(out, exclude_addons=exclude_addons)
            for d in diags:
                if d not in seen_diags:
                    seen_diags.add(d)
                    all_diags.append(d)
            if code == 0 and not diags:
                break
            if not failed_now:
                # Could not pinpoint which script failed in the batch: check individually.
                for rel in remaining:
                    c1, o1 = _run_godot(godot_bin, work, ["--check-only", "--script", f"res://{rel}"], timeout)
                    d1, _ = _extract_diagnostics(o1, exclude_addons=exclude_addons)
                    for d in d1:
                        if d not in seen_diags:
                            seen_diags.add(d)
                            all_diags.append(d)
                    if c1 != 0 and not d1:
                        all_diags.append(f"Godot exited with {c1} on res://{rel}:\n{o1.strip()}")
                break
            # Re-run remaining scripts without the already-reported failing ones so no second error is hidden.
            next_remaining = [s for s in remaining if s not in failed_now]
            if len(next_remaining) == len(remaining):
                break
            remaining = next_remaining

    # A script that fails only because one it uses does is no fault of its own. It is told when nothing
    # else is, as when the fault lies in an addon that is not checked: the game does not compile then.
    own = [d for d in all_diags if CONSEQUENCE not in d]
    return len(scripts), own or all_diags, time.perf_counter() - t0


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("target", nargs="?", default=".", help="project or repository folder (default: .)")
    parser.add_argument("paths", nargs="*", help="optional script files or folders inside the project")
    parser.add_argument("--include-addons", action="store_true", help="also lint scripts under addons/")
    parser.add_argument("--strict", action="store_true", help="treat level-1 project.godot warnings as errors too")
    parser.add_argument("--warning", action="append", default=[], help="additional Godot GDScript warning name to fail on")
    parser.add_argument("--timeout", type=float, default=None, help="optional seconds per Godot call")
    args = parser.parse_args(argv)
    try:
        count, diags, elapsed = lint(
            args.target,
            args.paths,
            include_addons=args.include_addons,
            strict=args.strict,
            extra_warnings=args.warning,
            timeout=args.timeout,
        )
    except (LintError, OSError, subprocess.TimeoutExpired) as err:
        print(f"lint.py: {err}", file=sys.stderr)
        return 1
    if diags:
        for d in diags:
            print(d, file=sys.stderr)
        print(f"LINT FAILED: {len(diags)} problem(s) across {count} scripts ({elapsed:.2f} s)", file=sys.stderr)
        return 1
    print(f"LINT OK: {count} scripts ({elapsed:.2f} s)")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
