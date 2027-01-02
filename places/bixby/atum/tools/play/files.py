#!/usr/bin/env python3
"""Check which files of Atum World belong together for games that copy single files.

    python3 tools/play/files.py                              # check docs/SINGLE_FILES.md against real loads
    python3 tools/play/files.py --doc PATH                   # check another bundle table
    python3 tools/play/files.py --needs FILE [FILE ...]      # print exact transitive closure of files
    python3 tools/play/files.py --check-set FILE [FILE ...]  # fail if any companion file is missing

Follows real GDScript `preload`/`load`/`extends`, shader `#include`, and Python `import`/`from ... import`
(via `ast`), plus `matter.gd` -> `matter.json` and similar sibling data files when directly named.
"""
import os
import argparse
import ast
import glob
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
DEFAULT_DOC = ROOT / "docs/SINGLE_FILES.md"
GODOT_EXTS = (".gd", ".gdshader", ".gdshaderinc", ".json")
SCRIPT_RE = re.compile(r'"""(?:.|\n)*?"""|"(?:\\.|[^"\\\n])*"|\'(?:\\.|[^\'\\\n])*\'|#[^\n]*')
SHADER_RE = re.compile(r'"(?:\\.|[^"\\\n])*"|//[^\n]*|/\*(?:.|\n)*?\*/')
BACKTICK_RE = re.compile(r"`([^`]+)`")


def there(path: Path) -> bool:
    """A file of exactly that name. A Mac also finds `Piece.py` where `piece.py` lies."""
    return path.is_file() and path.name in os.listdir(path.parent)


def _resolve_godot_ref(path: Path, ref: str, root: Path) -> Path | None:
    if ref.startswith("/") or "%" in ref or ref in GODOT_EXTS:
        return None
    if ref.startswith("res://"):
        target = (root / ref[6:]).resolve()
    else:
        target = (path.parent / ref).resolve()
    if there(target) and root in target.parents:
        return target
    return None


def direct_deps(path: Path, root: Path = ROOT) -> tuple[set[Path], list[str]]:
    """Return (direct repo-file dependencies, broken references) for one file."""
    path = path.resolve()
    deps: set[Path] = set()
    broken: list[str] = []
    suf = path.suffix

    if suf in (".gd", ".gdshader", ".gdshaderinc"):
        text = path.read_text(encoding="utf-8", errors="replace")
        pat = SCRIPT_RE if suf == ".gd" else SHADER_RE
        for tok in pat.findall(text):
            if not tok or tok[0] not in "\"'":
                continue
            ref = tok[1:-1]
            if not ref.endswith(GODOT_EXTS) or not re.fullmatch(r"[\w./:%-]+", ref):
                continue
            if ref.startswith("/") or "%" in ref or ref in GODOT_EXTS:
                continue
            # Only treat plain .json strings as dependencies when adjacent or res://-rooted and existing.
            if ref.endswith(".json"):
                cand = _resolve_godot_ref(path, ref, root)
                if cand is not None:
                    deps.add(cand)
                continue
            cand = _resolve_godot_ref(path, ref, root)
            if cand is not None:
                if cand != path:
                    deps.add(cand)
            elif ref.startswith(("res://addons/anka_world/", "./", "../")) or "/" not in ref:
                # Ignore example/doc paths outside addons or nonexistent placeholders in non-preload strings.
                if suf != ".gd" or re.search(rf'(?:preload|load|extends)\s*\(?\s*["\']{re.escape(ref)}["\']', text):
                    broken.append(f"{path.relative_to(root).as_posix()} names missing {ref}")
        return deps, broken

    if suf == ".py":
        text = path.read_text(encoding="utf-8", errors="replace")
        try:
            tree = ast.parse(text, filename=str(path))
        except SyntaxError:
            return deps, broken
        rel_parts = path.relative_to(root).parts
        pkg_parts = list(rel_parts[:-1])

        def _add_module(mod_parts: list[str], imported_names: list[str] | None = None) -> None:
            if not mod_parts or mod_parts[0] != "tools":
                return
            base = root.joinpath(*mod_parts)
            if there(base.with_suffix(".py")):
                target = base.with_suffix(".py").resolve()
                if target != path:
                    deps.add(target)
                return
            if base.is_dir():
                init_py = (base / "__init__.py").resolve()
                if there(init_py) and init_py != path:
                    deps.add(init_py)
                for name in imported_names or ():
                    sub_py = (base / f"{name}.py").resolve()
                    sub_init = (base / name / "__init__.py").resolve()
                    if there(sub_py) and sub_py != path:
                        deps.add(sub_py)
                    elif there(sub_init) and sub_init != path:
                        deps.add(sub_init)

        for node in ast.walk(tree):
            if isinstance(node, ast.Import):
                for alias in node.names:
                    _add_module(alias.name.split("."))
            elif isinstance(node, ast.ImportFrom):
                if node.level > 0:
                    up = len(pkg_parts) - (node.level - 1)
                    if up < 0:
                        continue
                    base_parts = pkg_parts[:up]
                    if node.module:
                        base_parts = [*base_parts, *node.module.split(".")]
                    _add_module(base_parts, [a.name for a in node.names if a.name != "*"])
                elif node.module:
                    _add_module(node.module.split("."), [a.name for a in node.names if a.name != "*"])
        return deps, broken

    return deps, broken


def closure(entries: list[Path], root: Path = ROOT) -> tuple[set[Path], dict[Path, set[Path]], list[str]]:
    """Compute transitive dependency closure for `entries`."""
    root = root.resolve()
    seen: set[Path] = set()
    edges: dict[Path, set[Path]] = {}
    broken: list[str] = []
    queue = [p.resolve() for p in entries]
    while queue:
        cur = queue.pop(0)
        if cur in seen:
            continue
        seen.add(cur)
        d, b = direct_deps(cur, root)
        edges[cur] = d
        broken.extend(b)
        for nxt in sorted(d):
            if nxt not in seen:
                queue.append(nxt)
    return seen, edges, broken


def expand_spec(token: str, root: Path = ROOT) -> list[Path]:
    """Expand a single path or glob token relative to `root`."""
    if "*" in token or "?" in token:
        hits = sorted(Path(p).resolve() for p in glob.glob(str(root / token), recursive=True))
        return [p for p in hits if there(p) and "__pycache__" not in p.parts]
    p = (root / token).resolve()
    return [p] if there(p) else []


def parse_bundles(doc_path: Path, root: Path = ROOT) -> list[tuple[str, list[str], list[Path], list[str]]]:
    """Parse markdown table rows starting with `| Bundle |` in `doc_path`.

    Returns [(bundle_name, raw_tokens, resolved_files, missing_tokens)].
    """
    bundles = []
    in_table = False
    for line in doc_path.read_text(encoding="utf-8").splitlines():
        s = line.strip()
        if re.match(r"\|\s*Bundle\s*\|", s):
            in_table = True
            continue
        if not in_table:
            continue
        if not s.startswith("|"):
            in_table = False
            continue
        if re.fullmatch(r"[|\s:-]+", s):
            continue
        cols = [c.strip() for c in s.strip("|").split("|")]
        if len(cols) < 3:
            continue
        name = cols[0].strip("`*")
        tokens = []
        for col in cols[2:]:
            tokens.extend(BACKTICK_RE.findall(col))
        files: list[Path] = []
        missing: list[str] = []
        for tok in tokens:
            if "/" not in tok and not tok.endswith((".gd", ".py", ".js", ".mjs", ".gdshader", ".gdshaderinc", ".json")):
                continue
            found = expand_spec(tok, root)
            if not found:
                missing.append(tok)
            else:
                files.extend(found)
        bundles.append((name, tokens, sorted(set(files)), missing))
    return bundles


def check_set(paths: list[Path], root: Path = ROOT) -> list[str]:
    """Verify `paths` is closed under real loads/includes/imports."""
    root = root.resolve()
    have = {p.resolve() for p in paths}
    issues: list[str] = []
    for p in sorted(have):
        if not there(p):
            issues.append(f"missing file: {p}")
            continue
        deps, broken = direct_deps(p, root)
        issues.extend(broken)
        for d in sorted(deps):
            if d not in have:
                issues.append(f"{p.relative_to(root).as_posix()} loads {d.relative_to(root).as_posix()}, which is not in the set")
    return issues


def check_doc(doc_path: Path = DEFAULT_DOC, root: Path = ROOT) -> tuple[int, list[str]]:
    """Verify every bundle in `doc_path` exists and is closed under real loads/includes/imports."""
    bundles = parse_bundles(doc_path, root)
    if not bundles:
        return 0, [f"{doc_path}: no `| Bundle |` table found"]
    issues: list[str] = []
    for name, _tokens, files, missing in bundles:
        for tok in missing:
            issues.append(f"bundle {name}: listed path does not exist: {tok}")
        if not files:
            issues.append(f"bundle {name}: lists no files")
            continue
        for err in check_set(files, root):
            issues.append(f"bundle {name}: {err}")
    return len(bundles), issues


def main(argv=None) -> int:
    parser = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    parser.add_argument("--doc", type=Path, default=DEFAULT_DOC, help="markdown page with `| Bundle |` table")
    parser.add_argument("--root", type=Path, default=ROOT, help="repository root")
    parser.add_argument("--needs", nargs="+", help="print transitive closure of these files")
    parser.add_argument("--check-set", nargs="+", help="verify this explicit list of files is self-contained")
    args = parser.parse_args(argv)
    root = args.root.resolve()

    if args.needs:
        entries = []
        for raw in args.needs:
            found = expand_spec(raw, root)
            if not found:
                print(f"FILES FAIL: not found: {raw}", file=sys.stderr)
                return 1
            entries.extend(found)
        all_files, _, broken = closure(entries, root)
        if broken:
            for b in broken:
                print("FILES FAIL:", b, file=sys.stderr)
            return 1
        for p in sorted(all_files):
            print(p.relative_to(root).as_posix())
        return 0

    if args.check_set:
        files = []
        for raw in args.check_set:
            found = expand_spec(raw, root)
            if not found:
                print(f"FILES FAIL: not found: {raw}", file=sys.stderr)
                return 1
            files.extend(found)
        issues = check_set(files, root)
        if issues:
            for err in issues:
                print("FILES FAIL:", err, file=sys.stderr)
            return 1
        print(f"FILES OK: {len(set(files))} file(s) self-contained")
        return 0

    count, issues = check_doc(args.doc, root)
    if issues:
        for err in issues:
            print("FILES FAIL:", err, file=sys.stderr)
        return 1
    print(f"FILES OK: {count} bundles in {args.doc.name} match real loads")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
