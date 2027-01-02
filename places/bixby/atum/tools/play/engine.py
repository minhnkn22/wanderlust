"""Pin Atum World in a place, check the copy, and derive the Godot export list of used modules.

    python3 engine.py                               check the copy, offline
    python3 engine.py check [--engine ENGINE]       fast commit check: pin whole/unchanged, newer than places.lock.json and game code needs
    python3 engine.py modules [--exclude-filter | --json | --apply PRESET] [--extra MOD,...]
                                                    list addon modules the game uses, warn on runtime-built paths, emit Godot exclude_filter
    python3 engine.py update ENGINE SHA             take a commit that is on the engine's main
    python3 engine.py candidate ENGINE SHA BRANCH   try a pushed commit of an open branch
    python3 engine.py landed ENGINE                 the pinned commit has reached main
    python3 engine.py add ENGINE assets/cars/model_y [PLACE]   also carry this folder of the engine
    python3 engine.py add ENGINE assets/cars/model_y assets/sounds/everyday ...   several at once
    python3 engine.py drop assets/cars/model_y      no longer carry it
    python3 engine.py fill ENGINE                   bring what the pin names and this copy lacks, as after a clone of a place that keeps its cars out of git

A folder whose sheet.json says that it builds on another one, such as a taxi on the plain car, brings that one along.

ENGINE is a clone of the engine. Files come from the commit, never from its working
tree. atum.lock.json names the commit and the hash of every file. `trees` in it says
which folder of the engine goes where. To change the engine, change the engine.
"""
import argparse
import hashlib
import json
import os
import re
import subprocess
import sys
from pathlib import Path, PurePosixPath

HERE = Path(__file__).resolve().parent
LOCK = HERE / "atum.lock.json"
REPOSITORY = "https://github.com/anka-ventures-labs/atum-world"
SHA_RE = re.compile(r"[0-9a-f]{40}")
TREES = {
    "addons/anka_world": "game/addons/anka_world",
    "tools": "atum/tools",
    "AGENTS.md": "atum/AGENTS.md",
    "PLAYBOOK.md": "atum/PLAYBOOK.md",
    "GAME_PLAYBOOK.md": "atum/GAME_PLAYBOOK.md",
    "LESSONS.md": "atum/LESSONS.md",
    "SOURCES.md": "atum/SOURCES.md",
    "LICENSE": "atum/LICENSE",
}
# Not in every commit that a game may pin or go back to.
LATER = {"GAME_PLAYBOOK.md"}


class Pin(Exception):
    pass


def digest(data):
    return hashlib.sha256(data).hexdigest()


def digest_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as f:
        while chunk := f.read(1 << 20):
            h.update(chunk)
    return h.hexdigest()


def normalize_repo(url):
    return url.strip().removesuffix(".git").replace("git@github.com:", "https://github.com/")


def scan_files(root, places, *, ignore_suffixes=(".uid", ".pyc", ".import"),
               ignore_names=(".DS_Store",), ignore_parts=("node_modules", "__pycache__"),
               sidecar_for=None):
    """Hash plain files under `root` for each relative path in `places`. Refuses any symlink."""
    found = {}
    root = Path(root)
    for place in places:
        parts = Path(place).parts if place and place != "." else ()
        cur = root
        for part in parts:
            cur = cur / part
            if cur.is_symlink():
                raise Pin(f"{cur} is a link. The copy holds plain files only.")
        top = root if not parts else cur
        if not top.exists():
            continue
        items = [top] if top.is_file() else sorted(top.rglob("*")) if top.is_dir() else []
        for path in items:
            if path.is_symlink():
                raise Pin(f"{path} is a link. The copy holds plain files only.")
            if not path.is_file():
                continue
            rel = path.relative_to(root).as_posix()
            if path.name in ignore_names or any(p in ignore_parts for p in path.relative_to(root).parts):
                continue
            if sidecar_for is not None:
                if path.suffix in (".import", ".uid") and rel[:-len(path.suffix)] in sidecar_for:
                    continue
                if path.suffix == ".pyc":
                    continue
            elif path.suffix in ignore_suffixes:
                continue
            found[rel] = digest_file(path)
    return found


def diff_files(expected, actual):
    """Return (changed, missing, extra) relative paths between expected and actual sha256 maps."""
    changed = sorted(k for k in expected.keys() & actual.keys() if expected[k] != actual[k])
    missing = sorted(expected.keys() - actual.keys())
    extra = sorted(actual.keys() - expected.keys())
    return changed, missing, extra


def held(trees, root=None):
    # Everything that lies where the engine's copy belongs. Godot, Python and npm add files of their own.
    return scan_files(HERE if root is None else Path(root), trees.values())


def verify(root=None, lock_file=None, *, allow_deferred_assets=False):
    base = HERE if root is None else Path(root)
    lock = (LOCK if root is None else base / "atum.lock.json") if lock_file is None else Path(lock_file)
    if not lock.is_file():
        raise Pin("No pin yet. Use update or candidate.")
    pin = json.loads(lock.read_text())
    if pin.get("version") != 2 or not SHA_RE.fullmatch(pin["commit"]):
        raise Pin("atum.lock.json is not a pin this tool can read.")
    actual = held(pin["trees"], root=base)
    expected = pin["files"]
    if allow_deferred_assets:
        deferred_prefixes = []
        for source, dest in pin["trees"].items():
            if source.startswith("assets/"):
                prefix = dest.rstrip("/") + "/"
                if not any(k.startswith(prefix) or k == dest for k in actual):
                    deferred_prefixes.append(prefix)
        if deferred_prefixes:
            expected = {k: v for k, v in expected.items() if not any(k.startswith(p) for p in deferred_prefixes)}
    changed, missing, extra = diff_files(expected, actual)
    odd = sorted(changed + missing + extra)
    if odd:
        raise Pin("The engine's copy was changed: " + ", ".join(odd[:8]) + (" …" if len(odd) > 8 else "")
                  + "\nMake the change in Atum World and take a new pin.")
    return pin


def reader(engine, commit, branch=None, repository=None):
    def git(*args, stdin=None):
        return subprocess.run(["git", "-C", str(engine), *args], input=stdin, check=True, capture_output=True).stdout
    if not SHA_RE.fullmatch(commit):
        raise Pin("Give the full commit.")
    if repository:
        try:
            url = normalize_repo(git("remote", "get-url", "origin").decode())
        except subprocess.CalledProcessError:
            raise Pin(f"{engine} has no origin remote matching {repository}")
        if url != repository:
            raise Pin(f"{engine} is a clone of {url}, not of {repository}")
    if subprocess.run(["git", "-C", str(engine), "cat-file", "-e", commit + "^{commit}"],
                      capture_output=True).returncode:
        raise Pin(f"{engine} has not got {commit[:7]} yet: git -C {engine} fetch origin")
    if branch:
        git("check-ref-format", "refs/heads/" + branch)
    if branch and subprocess.run(["git", "-C", str(engine), "merge-base", "--is-ancestor", commit,
                       "refs/remotes/origin/" + branch], capture_output=True).returncode:
        raise Pin(f"{commit[:7]} is not on origin/{branch}. Push it, or fetch first.")
    return git


def check_ancestor(repo, older, newer):
    """True when `older` is an ancestor of (or equal to) `newer` in Git clone `repo`."""
    if not SHA_RE.fullmatch(older) or not SHA_RE.fullmatch(newer):
        raise Pin("Give the full commit.")
    for sha in (older, newer):
        if subprocess.run(["git", "-C", str(repo), "cat-file", "-e", sha + "^{commit}"],
                          capture_output=True).returncode:
            raise Pin(f"{repo} has not got {sha[:7]} yet: git -C {repo} fetch origin")
    return subprocess.run(["git", "-C", str(repo), "merge-base", "--is-ancestor", older, newer],
                          capture_output=True).returncode == 0


def read_tree(git, commit, source):
    """Read plain blobs from `source` in `commit`. Returns [(path, mode, bytes)]. Refuses links and unsafe paths."""
    rows = [r for r in git("ls-tree", "-rz", commit, "--", source).decode().split("\0") if r]
    if not rows and source in LATER:
        return []
    if not rows:
        raise Pin(f"{commit[:7]} has no {source}")
    entries = []
    for row in rows:
        meta, name = row.split("\t", 1)
        m = re.match(r"(100(?:644|755)) blob ([0-9a-f]{40})", meta)
        parts = name.split("/")
        if not m or not name or name.startswith("/") or "\\" in name or ".." in parts or ".git" in parts:
            raise Pin(f"Refused {name}")
        entries.append((name, m.group(1), m.group(2)))
    raw = git("cat-file", "--batch", stdin=("".join(sha + "\n" for _, _, sha in entries)).encode())
    pos, out = 0, []
    for name, mode, sha in entries:
        nl = raw.index(b"\n", pos)
        header = raw[pos:nl].decode().split()
        if len(header) != 3 or header[0] != sha or header[1] != "blob":
            raise Pin(f"Unexpected git object for {name}")
        size = int(header[2])
        start = nl + 1
        out.append((name, mode, raw[start:start + size]))
        pos = start + size + 1
    return out


def beneath(source, sheet):
    # The folder beside it that a folder builds on, or None: addons/anka_world/vehicles/folder.gd.
    name = json.loads(sheet).get("base") if sheet else None
    if name is not None and not re.fullmatch(r"[\w-]+", str(name)):
        raise Pin(f"{source} builds on {name!r}, which is no folder beside it")
    return name and source.rpartition("/")[0] + "/" + name


def apart(place, trees):
    for held_place in trees.values():
        if (place + "/").startswith(held_place + "/") or (held_place + "/").startswith(place + "/"):
            raise Pin(f"{place} overlaps {held_place}")


def write(old, commit, trees, files):
    LOCK.write_text(json.dumps({"version": 2, "repository": old["repository"], "commit": commit, "trees": trees,
                                "files": {k: files[k] for k in sorted(files)}}, indent=1) + "\n")


def _default_trees(root=None):
    base = HERE if root is None else Path(root)
    trees = dict(TREES)
    if (base / "project.godot").is_file() and not (base / "game/project.godot").is_file():
        trees["addons/anka_world"] = "addons/anka_world"
    return trees


def take(engine, commit, branch, trees=None):
    old = verify() if LOCK.is_file() else {"trees": _default_trees(), "files": {}, "repository": REPOSITORY}
    trees = dict(trees or old["trees"])
    git = reader(engine, commit, branch, old["repository"])
    files = {}
    todo = list(trees)
    while todo:
        source = todo.pop(0)
        place = trees[source]
        for name, _mode, data in read_tree(git, commit, source):
            files[place + name[len(source):]] = data
        under = beneath(source, files.get(place + "/sheet.json"))
        if under:
            beside = beneath(place, files[place + "/sheet.json"])
            if under not in trees:
                if not git("ls-tree", commit, "--", under):
                    raise Pin(f"{source} builds on {under}, which {commit[:7]} has not got")
                apart(beside, trees)
                trees[under] = beside
                todo.append(under)
                print(f"{source} builds on {under}, which comes along")
            elif trees[under] != beside:
                raise Pin(f"{source} builds on {under}, which must lie beside it at {beside}, not at {trees[under]}")
    # A file of the place's own is never overwritten and never removed.
    for name in files.keys() - old["files"].keys():
        if (HERE / name).exists():
            raise Pin(f"{name} is in the way and is not the engine's")
    for name in old["files"].keys() - files.keys():
        (HERE / name).unlink()
    for name, data in files.items():
        (HERE / name).parent.mkdir(parents=True, exist_ok=True)
        (HERE / name).write_bytes(data)
    write(old, commit, trees, {k: digest(v) for k, v in files.items()})
    # This file is the only one outside the pin. It goes along with the engine that it checks.
    newer = files.get("atum/tools/play/engine.py")
    if newer: Path(__file__).write_bytes(newer)


def add(engine, wanted):
    pin = verify()
    trees = dict(pin["trees"])
    for source, place in wanted:
        source = source.strip("/")
        for path in (source, place):
            if not path or path.startswith("/") or ".." in path.split("/"):
                raise Pin(f"Refused {path}")
        apart(place, trees)
        trees[source] = place
    take(engine, pin["commit"], None, trees)


def fill(engine):
    # Only what is missing. A file that differs, or one that is not the engine's, is refused as ever.
    pin = json.loads(LOCK.read_text()) if LOCK.is_file() else {}
    if pin.get("version") != 2: raise Pin("No pin that this tool can read.")
    now = held(pin["trees"])
    odd = sorted(k for k in now if now[k] != pin["files"].get(k))
    if odd: raise Pin("The engine's copy was changed: " + ", ".join(odd[:8]) + (" …" if len(odd) > 8 else ""))
    lacks = [k for k in pin["files"] if k not in now]
    git = reader(engine, pin["commit"], None, pin["repository"])
    if lacks and subprocess.run(["git", "-C", str(engine), "cat-file", "-e", pin["commit"] + "^{commit}"], capture_output=True).returncode:
        raise Pin(f"{engine} has not got {pin['commit'][:7]} yet: git -C {engine} fetch origin")
    for name in lacks:
        source, place = max(((s, p) for s, p in pin["trees"].items() if (name + "/").startswith(p + "/")), key=lambda one: len(one[1]))
        data = git("show", f"{pin['commit']}:{source}{name[len(place):]}")
        if digest(data) != pin["files"][name]: raise Pin(f"{name} is not what the pin says")
        (HERE / name).parent.mkdir(parents=True, exist_ok=True)
        (HERE / name).write_bytes(data)
    print(f"{len(lacks)} files brought")


def drop(source):
    pin = verify()
    source = source.strip("/")
    if source in TREES or source not in pin["trees"]:
        raise Pin(f"{source} is not something that was added")
    for other in pin["trees"]:
        sheet = HERE / pin["trees"][other] / "sheet.json"
        if other != source and sheet.is_file() and beneath(other, sheet.read_bytes()) == source:
            raise Pin(f"{other} builds on {source}. Drop that one first")
    place = pin["trees"].pop(source) + "/"
    for name in [n for n in pin["files"] if n.startswith(place)]:
        (HERE / name).unlink()
        del pin["files"][name]
    write(pin, pin["commit"], pin["trees"], pin["files"])


GD_TOKEN = re.compile(r'"""(?:.|\n)*?"""|\'\'\'(?:.|\n)*?\'\'\'|"(?:\\.|[^"\\\n])*"|\'(?:\\.|[^\'\\\n])*\'|#[^\n]*')
SHADER_TOKEN = re.compile(r'"(?:\\.|[^"\\\n])*"|//[^\n]*|/\*(?:.|\n)*?\*/')
TEXT_RES_TOKEN = re.compile(r'"(?:\\.|[^"\\\n])*"')
DYNAMIC_LOAD_RE = re.compile(r'(?:(?<![.\w])load|ResourceLoader\.load)\s*\(\s*([^"\'\)\s][^)\n]*)')
CLASS_NAME_RE = re.compile(r'^\s*class_name\s+([A-Za-z_]\w*)\b', re.M)
ADDON_PREFIX = "res://addons/anka_world/"
REL_EXTS = (
    ".gd", ".gdshader", ".gdshaderinc", ".json", ".tscn", ".tres", ".res",
    ".ttf", ".otf", ".png", ".webp", ".svg", ".wav", ".ogg", ".bin",
)
SKIP_DIRS = {".godot", ".git", "addons", "atum", "build", "tools", "node_modules", "__pycache__"}
SIDECAR_EXTS = {".uid", ".import", ".pyc"}


def find_project(root, pin=None, explicit_project=None):
    """Locate the Godot project folder (either root itself or game/) and its addons/anka_world folder."""
    root = Path(root).resolve()
    if explicit_project is not None:
        proj = (root / explicit_project).resolve() if not Path(explicit_project).is_absolute() else Path(explicit_project).resolve()
        return proj, proj / "addons/anka_world"
    if pin and "addons/anka_world" in pin.get("trees", {}):
        addon_rel = pin["trees"]["addons/anka_world"].strip("/")
        if addon_rel == "addons/anka_world":
            return root, root / "addons/anka_world"
        if addon_rel.endswith("/addons/anka_world"):
            proj = root / addon_rel[:-len("/addons/anka_world")]
            return proj, root / addon_rel
    if (root / "project.godot").is_file():
        return root, root / "addons/anka_world"
    if (root / "game/project.godot").is_file():
        return root / "game", root / "game/addons/anka_world"
    return root, root / "addons/anka_world"


def _line_of(text, offset):
    return text.count("\n", 0, offset) + 1


def _strip_quotes(token):
    if token.startswith(('"""', "'''")):
        return token[3:-3]
    return token[1:-1]


def _extract_refs(file_path, project_root, addon_root, *, inside_addon=False):
    """Return (resolved_addon_files, missing_refs, dynamic_warnings, folder_modules) from one file."""
    text = file_path.read_text(encoding="utf-8", errors="replace")
    suffix = file_path.suffix
    rel_src = file_path.relative_to(project_root).as_posix()
    targets, missing, dynamic, folder_mods = set(), [], [], set()

    if suffix == ".gd":
        pattern = GD_TOKEN
    elif suffix in (".gdshader", ".gdshaderinc"):
        pattern = SHADER_TOKEN
    else:
        pattern = TEXT_RES_TOKEN

    lines = text.splitlines()
    for match in pattern.finditer(text):
        tok = match.group(0)
        if tok[0] not in "\"'":
            continue
        val = _strip_quotes(tok)
        if not val:
            continue
        line_no = _line_of(text, match.start())
        after = text[match.end():match.end() + 40].lstrip()

        if val.startswith(ADDON_PREFIX) or (val == "res://addons/anka_world"):
            tail = val[len(ADDON_PREFIX):] if val.startswith(ADDON_PREFIX) else ""
            is_dyn = (
                not tail
                or tail.endswith("/")
                or "%" in tail
                or "{" in tail
                or "}" in tail
                or "*" in tail
                or after.startswith(("+", "%", ".format(", ".path_join("))
            )
            if is_dyn:
                dynamic.append(f"{rel_src}:{line_no}: runtime-assembled addon path {tok}")
                first_part = tail.split("/", 1)[0] if tail else ""
                if first_part and (addon_root / first_part).is_dir():
                    folder_mods.add(first_part)
                continue
            target = (project_root / val[6:]).resolve()
            if target.is_dir():
                dynamic.append(f"{rel_src}:{line_no}: directory addon path {tok}")
                if addon_root in target.parents:
                    folder_mods.add(target.relative_to(addon_root).parts[0])
            elif target.is_file():
                if addon_root in target.parents or target == addon_root:
                    targets.add(target)
            else:
                missing.append(f"{rel_src}:{line_no}: missing {val}")
            continue

        if not val.startswith(("res://", "user://", "/")):
            if val.endswith(REL_EXTS) and re.fullmatch(r"[\w./%-]+", val) and val not in REL_EXTS:
                if "%" in val or after.startswith(("+", "%", ".format(", ".path_join(")):
                    if inside_addon or "addons/anka_world" in val:
                        dynamic.append(f"{rel_src}:{line_no}: runtime-assembled relative path {tok}")
                    continue
                target = (file_path.parent / val).resolve()
                if addon_root in target.parents:
                    if target.is_file():
                        targets.add(target)
                    elif val.endswith((".gd", ".gdshader", ".gdshaderinc")):
                        missing.append(f"{rel_src}:{line_no}: missing {val}")
            elif inside_addon and val.startswith("../") and (
                val.endswith("/") or "%" in val or after.startswith(("+", "%", ".format(", ".path_join("))
            ):
                dynamic.append(f"{rel_src}:{line_no}: runtime-assembled relative path {tok}")
            elif not inside_addon and "addons/anka_world" in val:
                dynamic.append(f"{rel_src}:{line_no}: runtime-assembled addon path {tok}")

    if suffix == ".gd":
        # Warn about load(variable) / ResourceLoader.load(expr) calls with non-literal paths.
        for line_no, raw_line in enumerate(lines, 1):
            stripped = raw_line.split("#", 1)[0]
            if re.search(r"\bfunc\s+load\b", stripped):
                continue
            for m in DYNAMIC_LOAD_RE.finditer(stripped):
                expr = m.group(1).strip()
                if not expr:
                    continue
                # Skip if already reported as a dynamic addon string on this line.
                if any(w.startswith(f"{rel_src}:{line_no}:") for w in dynamic):
                    continue
                if not inside_addon or "addons/anka_world" in expr or ".." in expr:
                    dynamic.append(f"{rel_src}:{line_no}: dynamic load({expr})")

    return targets, missing, dynamic, folder_mods


def addon_inventory(addon_root):
    """Return (all_modules, loose_files) present in addons/anka_world."""
    addon_root = Path(addon_root).resolve()
    if not addon_root.is_dir():
        return [], []
    modules = []
    for child in sorted(addon_root.iterdir()):
        if child.is_dir() and not child.name.startswith((".", "__")):
            if any(f.is_file() and f.suffix not in SIDECAR_EXTS and not f.name.startswith(".") for f in child.rglob("*")):
                modules.append(child.name)
    loose = [
        f.name for f in sorted(addon_root.iterdir())
        if f.is_file() and f.suffix not in SIDECAR_EXTS and not f.name.startswith(".")
        and f.name not in ("README.md", "LICENSE")
    ]
    return modules, loose


def _story_mechanics_in(project_root, skip):
    """Collect built-in mechanic names declared in story data (manifest.json / place.json)."""
    found = set()
    extras = set()
    allowed = {"climb", "drive", "horse", "fight", "stealth"}

    def ingest(found, spec):
        if isinstance(spec, list):
            for item in spec:
                if isinstance(item, str) and item in allowed:
                    found.add(item)
        elif isinstance(spec, dict):
            for k, v in spec.items():
                if k in allowed:
                    if v is False:
                        found.discard(k)
                    elif v is True or isinstance(v, dict):
                        found.add(k)

    def read(path):
        try:
            return json.loads(path.read_text(encoding="utf-8", errors="replace"))
        except (OSError, ValueError):
            return {}

    def resolve(base, name):
        return (project_root / name[6:] if name.startswith("res://") else base / name).resolve()

    def place(enabled, doc):
        if not isinstance(doc, dict):
            return
        ingest(enabled, doc.get("mechanics"))
        if isinstance(doc.get("buildings"), list) and doc["buildings"]:
            extras.add("interior/rooms.gd")
        if isinstance(doc.get("place"), str) and doc["place"]:
            extras.add("place/mounted.gd")

    paths = {p for p in project_root.rglob("*.json")
             if p.name in ("manifest.json", "place.json", "mechanics.json")
             and not skip.intersection(p.relative_to(project_root).parts)}
    referenced = set()
    for path in paths:
        if path.name != "manifest.json":
            continue
        doc = read(path)
        if not isinstance(doc, dict):
            continue
        # Match StoryGame's override order within each story, then keep the union.
        enabled = set()
        ingest(enabled, doc.get("mechanics"))
        files = doc.get("files", {})
        if isinstance(files, dict):
            base = resolve(path.parent, str(doc.get("root", ".")))
            name = files.get("place") or "place.json"
            if isinstance(name, list):
                name = name[0]
            if isinstance(name, str):
                source = resolve(base, name)
                referenced.add(source)
                place(enabled, read(source))
            mechanics = files.get("mechanics", [])
            for name in mechanics if isinstance(mechanics, list) else [mechanics]:
                if not isinstance(name, str):
                    continue
                source = resolve(base, name)
                referenced.add(source)
                extra = read(source)
                ingest(enabled, extra.get("mechanics", extra) if isinstance(extra, dict) else extra)
        found.update(enabled)
    for path in paths - referenced:
        if path.name == "place.json":
            enabled = set()
            place(enabled, read(path))
            found.update(enabled)
        elif path.name == "mechanics.json":
            doc = read(path)
            if isinstance(doc, dict):
                enabled = set()
                ingest(enabled, doc.get("mechanics"))
                found.update(enabled)
    return found, extras


def trace_modules(project_root, addon_root=None, *, include_tests=False, extra_modules=()):
    """Derive used addons/anka_world modules and files from game preloads, loads, shaders and scenes."""
    project_root = Path(project_root).resolve()
    addon_root = (project_root / "addons/anka_world" if addon_root is None else Path(addon_root)).resolve()
    if not addon_root.is_dir():
        raise Pin(f"No addon folder at {addon_root}")

    all_modules, all_loose = addon_inventory(addon_root)
    all_mod_set = set(all_modules)

    # Index any class_name declarations inside the addon (usually none).
    class_map = {}
    for gd in sorted(addon_root.rglob("*.gd")):
        m = CLASS_NAME_RE.search(gd.read_text(encoding="utf-8", errors="replace"))
        if m:
            class_map[m.group(1)] = gd.resolve()

    skip = set(SKIP_DIRS)
    if not include_tests:
        skip.add("tests")

    scan_exts = {".gd", ".gdshader", ".gdshaderinc", ".tscn", ".tres"}
    game_files = []
    if (project_root / "project.godot").is_file():
        game_files.append(project_root / "project.godot")
    for path in sorted(project_root.rglob("*")):
        if not path.is_file():
            continue
        rel_parts = path.relative_to(project_root).parts
        if any(p in skip for p in rel_parts):
            continue
        if path.suffix in scan_exts:
            game_files.append(path)

    queue = []
    seen_files = set()
    missing = []
    warnings = []
    forced_modules = set()

    for extra in extra_modules:
        mod = extra.strip().strip("/")
        if not mod:
            continue
        if mod not in all_mod_set:
            raise Pin(f"Unknown addon module {mod!r}")
        forced_modules.add(mod)

    for gf in game_files:
        targets, miss, dyn, fmods = _extract_refs(gf, project_root, addon_root, inside_addon=False)
        missing.extend(miss)
        warnings.extend(dyn)
        forced_modules.update(fmods & all_mod_set)
        for t in sorted(targets):
            if t not in seen_files:
                seen_files.add(t)
                queue.append(t)
        if class_map and gf.suffix == ".gd":
            body = gf.read_text(encoding="utf-8", errors="replace")
            for cname, target in class_map.items():
                if re.search(rf"\b{re.escape(cname)}\b", body) and target not in seen_files:
                    seen_files.add(target)
                    queue.append(target)

    # Story mechanics and optional data-driven features declared in JSON (manifest.json / place.json).
    story_mechs, story_extras = _story_mechanics_in(project_root, skip)
    for mname in sorted(story_mechs):
        mfile = (addon_root / "story/mechanics" / f"{mname}.gd").resolve()
        if mfile.is_file() and mfile not in seen_files:
            seen_files.add(mfile)
            queue.append(mfile)
    for rel_extra in sorted(story_extras):
        efile = (addon_root / rel_extra).resolve()
        if efile.is_file() and efile not in seen_files:
            seen_files.add(efile)
            queue.append(efile)

    # Any folder/extra module pulls in all its code/shader/scene files so transitive dependencies are followed.
    def enqueue_module(mod):
        mod_dir = addon_root / mod
        for f in sorted(mod_dir.rglob("*")):
            if mod == "story" and "mechanics" in f.relative_to(mod_dir).parts:
                continue
            if f.is_file() and f.suffix in scan_exts:
                rf = f.resolve()
                if rf not in seen_files:
                    seen_files.add(rf)
                    queue.append(rf)

    expanded_mods = set()
    for mod in sorted(forced_modules):
        expanded_mods.add(mod)
        enqueue_module(mod)

    while queue:
        cur = queue.pop(0)
        if cur.suffix not in scan_exts:
            continue
        targets, miss, dyn, fmods = _extract_refs(cur, project_root, addon_root, inside_addon=True)
        missing.extend(miss)
        warnings.extend(dyn)
        for fmod in sorted(fmods & all_mod_set):
            if fmod not in expanded_mods:
                expanded_mods.add(fmod)
                enqueue_module(fmod)
        for t in sorted(targets):
            if t not in seen_files:
                seen_files.add(t)
                queue.append(t)
        if class_map and cur.suffix == ".gd":
            body = cur.read_text(encoding="utf-8", errors="replace")
            for cname, target in class_map.items():
                if re.search(rf"\b{re.escape(cname)}\b", body) and target not in seen_files:
                    seen_files.add(target)
                    queue.append(target)

    used_modules = set(expanded_mods)
    used_loose = set()
    for f in seen_files:
        rel = f.relative_to(addon_root).parts
        if len(rel) > 1 and rel[0] in all_mod_set:
            used_modules.add(rel[0])
        elif len(rel) == 1 and rel[0] in all_loose:
            used_loose.add(rel[0])

    # Every file in a used module might reference a loose root file or sibling; keep whole used modules.
    used_modules_sorted = sorted(used_modules)
    unused_modules_sorted = sorted(all_mod_set - used_modules)
    used_loose_sorted = sorted(used_loose)
    unused_loose_sorted = sorted(set(all_loose) - used_loose)

    exclude_entries = [f"addons/anka_world/{m}/*" for m in unused_modules_sorted]
    exclude_entries += [f"addons/anka_world/{f}" for f in unused_loose_sorted]
    exclude_entries += ["addons/anka_world/README.md", "addons/anka_world/*/README.md"]

    # Exclude unused story/mechanics/*.gd adapters and opt-in leaf scripts (rooms, wayside, corridor)
    # when their module folder was pulled in only by an unrelated shader or sibling file.
    excluded_optional_files = set()
    if "story" in used_modules:
        mech_dir = addon_root / "story/mechanics"
        if mech_dir.is_dir():
            for mf in sorted(mech_dir.glob("*.gd")):
                if mf.resolve() not in seen_files:
                    excluded_optional_files.add(mf.resolve())
                    exclude_entries.append(f"addons/anka_world/story/mechanics/{mf.name}")
    for opt_rel in ("interior/rooms.gd", "streets/wayside.gd", "onward/corridor.gd"):
        opt_mod = opt_rel.split("/", 1)[0]
        if opt_mod in used_modules:
            opt_path = (addon_root / opt_rel).resolve()
            if opt_path.is_file() and opt_path not in seen_files:
                excluded_optional_files.add(opt_path)
                exclude_entries.append(f"addons/anka_world/{opt_rel}")

    # Count exportable files in full addon vs kept subset.
    total_files = sum(
        1 for f in addon_root.rglob("*")
        if f.is_file() and f.suffix not in SIDECAR_EXTS and not f.name.startswith(".")
    )
    kept_files = sum(
        1 for f in addon_root.rglob("*")
        if f.is_file() and f.suffix not in SIDECAR_EXTS and not f.name.startswith(".")
        and f.name != "README.md"
        and f.resolve() not in excluded_optional_files
        and (
            (len(f.relative_to(addon_root).parts) > 1 and f.relative_to(addon_root).parts[0] in used_modules)
            or (len(f.relative_to(addon_root).parts) == 1 and (f.name in used_loose or f.name == "LICENSE"))
        )
    )

    return {
        "project": str(project_root),
        "addon": str(addon_root),
        "used_modules": used_modules_sorted,
        "unused_modules": unused_modules_sorted,
        "used_loose": used_loose_sorted,
        "unused_loose": unused_loose_sorted,
        "used_files": sorted(f.relative_to(addon_root).as_posix() for f in seen_files),
        "missing": sorted(set(missing)),
        "warnings": sorted(set(warnings)),
        "exclude_entries": exclude_entries,
        "exclude_filter": ",".join(exclude_entries),
        "total_addon_files": total_files,
        "kept_addon_files": kept_files,
    }


def apply_exclude_filter(preset_path, preset_name, exclude_entries):
    """Update exclude_filter for PRESET in export_presets.cfg, replacing only addons/anka_world/* entries."""
    preset_path = Path(preset_path)
    if not preset_path.is_file():
        raise Pin(f"No export_presets.cfg at {preset_path}")
    text = preset_path.read_text()
    blocks = re.split(r"(?m)(?=^\[preset\.\d+\]\s*$)", text)
    updated = False
    for idx, block in enumerate(blocks):
        m = re.search(r'^name="(.*)"$', block, re.M)
        if not (m and m.group(1) == preset_name):
            continue
        ef = re.search(r'^exclude_filter="(.*)"$', block, re.M)
        if not ef:
            raise Pin(f"Preset {preset_name!r} has no exclude_filter line in {preset_path}")
        existing = [x.strip() for x in ef.group(1).split(",") if x.strip()]
        kept = [x for x in existing if not x.startswith("addons/anka_world/")]
        merged = kept + [x for x in exclude_entries if x not in kept]
        new_line = f'exclude_filter="{",".join(merged)}"'
        blocks[idx] = block[:ef.start()] + new_line + block[ef.end():]
        updated = True
        break
    if not updated:
        raise Pin(f"export_presets.cfg has no preset named {preset_name!r}")
    preset_path.write_text("".join(blocks))


def _require_engine_at_least(need, have, engine_repo, who, verified=None):
    if have == need:
        return
    if engine_repo:
        if not check_ancestor(engine_repo, need, have):
            raise Pin(f"{who} needs Atum World {need[:7]} or newer, and this game pins {have[:7]}")
        return
    if verified is not None and have == verified:
        return
    raise Pin(
        f"{who} needs Atum World {need[:7]}, and this game pins {have[:7]}. "
        "Pass --engine ENGINE to verify ancestry, or update Atum World"
    )


def light_check(root=None, *, engine_repo=None, project=None, allow_deferred_assets=False):
    """Fast commit check: pin is whole and unchanged, newer than places.lock.json and game code needs."""
    base = (HERE if root is None else Path(root)).resolve()
    pin = verify(root=base, allow_deferred_assets=allow_deferred_assets)
    have = pin["commit"]
    places_checked = 0

    places_lock = base / "places.lock.json"
    if places_lock.is_file():
        try:
            pdata = json.loads(places_lock.read_text())
        except ValueError as err:
            raise Pin("places.lock.json is not valid JSON") from err
        if not isinstance(pdata, dict) or pdata.get("version") != 1 or not isinstance(pdata.get("places"), dict):
            raise Pin("places.lock.json is not a lock file this tool can read")
        for place_id, entry in sorted(pdata["places"].items()):
            need = str(entry.get("engine", ""))
            if not SHA_RE.fullmatch(need):
                raise Pin(f"places.lock.json: place {place_id!r} has invalid engine commit {need!r}")
            _require_engine_at_least(
                need, have, engine_repo, f"Place {place_id!r}",
                verified=entry.get("engine_verified"),
            )
            places_checked += 1

    try_json = base / "try.json"
    if try_json.is_file():
        try:
            tdata = json.loads(try_json.read_text())
        except ValueError as err:
            raise Pin("try.json is not valid JSON") from err
        need = tdata.get("engine") if isinstance(tdata, dict) else None
        if isinstance(need, str) and need:
            if not SHA_RE.fullmatch(need):
                raise Pin(f"try.json: invalid engine commit {need!r}")
            _require_engine_at_least(need, have, engine_repo, "try.json")

    proj, addon = find_project(base, pin=pin, explicit_project=project)
    info = trace_modules(proj, addon, include_tests=True)
    if info["missing"]:
        sample = "; ".join(info["missing"][:8]) + (" ..." if len(info["missing"]) > 8 else "")
        raise Pin(f"Game code needs addon files missing from pinned Atum World {have[:7]}: {sample}")

    return {
        "commit": have,
        "pinned_files": len(pin["files"]),
        "places": places_checked,
        "used_modules": info["used_modules"],
        "warnings": info["warnings"],
    }


def main(args):
    if args[:1] == ["check"]:
        p = argparse.ArgumentParser(prog="engine.py check")
        p.add_argument("--root", type=Path, default=None)
        p.add_argument("--project", default=None)
        p.add_argument("--engine", type=Path, default=None)
        p.add_argument("--allow-deferred-assets", action="store_true")
        a = p.parse_args(args[1:])
        eng = a.engine or (Path(os.environ["ENGINE"]) if os.environ.get("ENGINE") else None)
        res = light_check(a.root, engine_repo=eng, project=a.project, allow_deferred_assets=a.allow_deferred_assets)
        for warn in res["warnings"]:
            print(f"WARNING: {warn}", file=sys.stderr)
        print(
            f"Atum World {res['commit'][:7]} ok: {res['pinned_files']} pinned files, "
            f"{res['places']} places, {len(res['used_modules'])} addon modules used"
        )
        return
    if args[:1] == ["modules"]:
        p = argparse.ArgumentParser(prog="engine.py modules")
        p.add_argument("--root", type=Path, default=None)
        p.add_argument("--project", default=None)
        p.add_argument("--extra", default="", help="comma-separated extra addon modules to include")
        p.add_argument("--include-tests", action="store_true")
        p.add_argument("--exclude-filter", action="store_true", help="print only the Godot exclude_filter string")
        p.add_argument("--json", action="store_true", dest="as_json")
        p.add_argument("--apply", metavar="PRESET", help="update exclude_filter for PRESET in export_presets.cfg")
        a = p.parse_args(args[1:])
        base = (HERE if a.root is None else a.root).resolve()
        lock = (LOCK if a.root is None else base / "atum.lock.json")
        pin = json.loads(lock.read_text()) if lock.is_file() else None
        proj, addon = find_project(base, pin=pin, explicit_project=a.project)
        extras = [x for x in a.extra.split(",") if x.strip()]
        info = trace_modules(proj, addon, include_tests=a.include_tests, extra_modules=extras)
        if info["missing"]:
            sample = "; ".join(info["missing"][:8]) + (" ..." if len(info["missing"]) > 8 else "")
            raise Pin(f"Missing addon references: {sample}")
        if a.apply:
            apply_exclude_filter(proj / "export_presets.cfg", a.apply, info["exclude_entries"])
        if a.as_json:
            print(json.dumps(info, indent=2))
            return
        for warn in info["warnings"]:
            print(f"WARNING: {warn}", file=sys.stderr)
        if a.exclude_filter:
            print(info["exclude_filter"])
            return
        print(f"Used modules ({len(info['used_modules'])}): {', '.join(info['used_modules']) or '(none)'}")
        if info["used_loose"]:
            print(f"Used root files ({len(info['used_loose'])}): {', '.join(info['used_loose'])}")
        print(f"Excluded modules ({len(info['unused_modules'])}): {', '.join(info['unused_modules']) or '(none)'}")
        print(f"Addon files kept: {info['kept_addon_files']} of {info['total_addon_files']}")
        print(f"exclude_filter=\"{info['exclude_filter']}\"")
        if a.apply:
            print(f"Updated preset {a.apply!r} in {proj / 'export_presets.cfg'}")
        return
    if args[:1] == ["update"] and len(args) == 3:
        take(args[1], args[2], "main")
    elif args[:1] == ["candidate"] and len(args) == 4:
        take(args[1], args[2], args[3])
    elif args[:1] == ["landed"] and len(args) == 2:
        pin = verify()
        reader(args[1], pin["commit"], "main", pin["repository"])
    elif args[:1] == ["add"] and len(args) == 4 and not args[3].startswith("assets/"):
        add(args[1], [(args[2], args[3].strip("/"))])
    elif args[:1] == ["add"] and len(args) > 2:
        front = verify()["trees"].get("addons/anka_world", "game/addons/anka_world").removesuffix("addons/anka_world")
        add(args[1], [(a, front + a.strip("/")) for a in args[2:]])
    elif args[:1] == ["fill"] and len(args) == 2:
        fill(args[1])
    elif args[:1] == ["drop"] and len(args) == 2:
        drop(args[1])
    elif args:
        raise Pin(__doc__)
    print("Atum World", verify()["commit"])


if __name__ == "__main__":
    try:
        main(sys.argv[1:])
    except Pin as error:
        sys.exit(str(error))
