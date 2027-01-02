"""Pin place packages in a game, fetch their store.py packs, mount read-only under res://places/<id>/.

    python3 place.py take PLACE_REPO COMMIT [--branch BRANCH] [--store STORE] [--mirror WHERE] [--cache DIR] [--offline] [--engine ENGINE]
    python3 place.py check [ID...] [--engine ENGINE]
    python3 place.py drop ID
    python3 place.py list

PLACE_REPO is a Git clone of a place package holding place.package.json (format 1), CREDITS.md,
its text data in Git, and optional store.json packs for heavy built binaries. Files always come
from the commit, never from the place repository's working tree.

A game mounts each place read-only (files 0444/0555, directories 0755 so Godot can write local
.import/.uid sidecars into res://places/<id>/ and cache into .godot/imported/) and records the
commit, every file's SHA-256 and the required Atum World commit in places.lock.json. Taking the
same commit again does nothing when nothing changed. Any failure or interruption leaves the old
mounted place and places.lock.json whole.
"""
import argparse
import fnmatch
import json
import os
import re
import shutil
import subprocess
import sys
import tarfile
import lzma
import tempfile
from pathlib import Path, PurePosixPath

HERE = Path(__file__).resolve().parent
if str(HERE) not in sys.path:
    sys.path.insert(0, str(HERE))

import engine  # noqa: E402
import store  # noqa: E402

MANIFEST = "place.package.json"
LOCK_NAME = "places.lock.json"
LOCK_VERSION = 1
MANIFEST_FORMAT = 1
ID_RE = re.compile(r"^[a-z0-9][a-z0-9_-]{0,63}$")
FORBIDDEN_SUFFIXES = (".import", ".uid", ".pyc")
FORBIDDEN_NAMES = (".DS_Store", "Icon\r")
FORBIDDEN_PARTS = (".git", "__pycache__")
PICTURE_EXTS = (".png", ".jpg", ".jpeg", ".webp")
PICTURE_DEFAULTS = {"mode": "vram", "mipmaps": True, "high_quality": False, "normal_map": "auto"}
PICTURE_MODES = {"lossless": 0, "vram": 2}
PICTURE_NORMALS = {"auto": 0, "enabled": 1, "disabled": 2}
PICTURE_KEYS = frozenset(PICTURE_DEFAULTS)
_PICTURE_IMPORT = (
    "[remap]\n\n"
    'importer="texture"\n'
    'type="CompressedTexture2D"\n\n'
    "[params]\n\n"
    "compress/mode={mode}\n"
    "compress/high_quality={high_quality}\n"
    "compress/normal_map={normal_map}\n"
    "mipmaps/generate={mipmaps}\n"
)


def _check_picture_settings(obj, label):
    if not isinstance(obj, dict):
        raise PlaceError(f"{MANIFEST}: {label} must be a JSON object")
    out = {}
    for key, val in obj.items():
        if key not in PICTURE_KEYS:
            raise PlaceError(f"{MANIFEST}: unknown key {key!r} in {label}")
        if key == "mode":
            if val not in PICTURE_MODES:
                raise PlaceError(f"{MANIFEST}: invalid 'mode' {val!r} in {label} (expected 'vram' or 'lossless')")
        elif key == "normal_map":
            if val not in PICTURE_NORMALS:
                raise PlaceError(f"{MANIFEST}: invalid 'normal_map' {val!r} in {label} (expected 'auto', 'enabled' or 'disabled')")
        elif not isinstance(val, bool):
            raise PlaceError(f"{MANIFEST}: {key!r} in {label} must be a boolean")
        out[key] = val
    return out


def _check_picture_match(pattern):
    if not isinstance(pattern, str) or not pattern or "\\" in pattern or pattern.startswith("/") or pattern.endswith("/"):
        raise PlaceError(f"{MANIFEST}: invalid 'match' glob {pattern!r}")
    parts = pattern.split("/")
    if any(p in ("", ".", "..") or p in FORBIDDEN_PARTS for p in parts):
        raise PlaceError(f"{MANIFEST}: unsafe 'match' glob {pattern!r}")
    return pattern


def _check_pictures(raw):
    if raw is None:
        return None
    if not isinstance(raw, dict):
        raise PlaceError(f"{MANIFEST}: 'pictures' must be a JSON object")
    unknown = set(raw) - {"default", "rules"}
    if unknown:
        raise PlaceError(f"{MANIFEST}: unknown key(s) in 'pictures': {', '.join(sorted(unknown))}")
    default = _check_picture_settings(raw["default"], "pictures.default") if "default" in raw else {}
    rules = []
    if "rules" in raw:
        if not isinstance(raw["rules"], list):
            raise PlaceError(f"{MANIFEST}: 'pictures.rules' must be a list")
        for idx, rule in enumerate(raw["rules"]):
            if not isinstance(rule, dict):
                raise PlaceError(f"{MANIFEST}: pictures.rules[{idx}] must be a JSON object")
            match = _check_picture_match(rule.get("match"))
            why = rule.get("why")
            if not isinstance(why, str) or not why.strip():
                raise PlaceError(f"{MANIFEST}: pictures.rules[{idx}] must explain 'why'")
            setting_raw = {k: v for k, v in rule.items() if k not in ("match", "why")}
            if not setting_raw:
                raise PlaceError(f"{MANIFEST}: pictures.rules[{idx}] sets no picture import option")
            settings = _check_picture_settings(setting_raw, f"pictures.rules[{idx}]")
            rules.append({"match": match, "why": why.strip(), **settings})
    return {"default": default, "rules": rules}


def _match_segments(path_parts, pat_parts, pi=0, qi=0):
    while qi < len(pat_parts):
        pat = pat_parts[qi]
        if pat == "**":
            if qi + 1 == len(pat_parts):
                return True
            for skip in range(pi, len(path_parts) + 1):
                if _match_segments(path_parts, pat_parts, skip, qi + 1):
                    return True
            return False
        if pi >= len(path_parts) or not fnmatch.fnmatchcase(path_parts[pi], pat):
            return False
        pi += 1
        qi += 1
    return pi == len(path_parts)


def picture_match(rel, pattern):
    """Match a clean POSIX relative path against a glob pattern supporting *, ? and **."""
    return _match_segments(rel.split("/"), pattern.split("/"))


def picture_settings(rel, pictures=None):
    """Resolve effective import settings for a relative texture path inside a place."""
    out = dict(PICTURE_DEFAULTS)
    if not pictures:
        return out
    if isinstance(pictures.get("default"), dict):
        for k, v in pictures["default"].items():
            if k in PICTURE_KEYS:
                out[k] = v
    for rule in pictures.get("rules") or []:
        if picture_match(rel, rule["match"]):
            for k in PICTURE_KEYS:
                if k in rule:
                    out[k] = rule[k]
    return out


def picture_import_params(settings):
    """Map resolved picture settings to Godot texture .import [params] strings."""
    return {
        "compress/mode": str(PICTURE_MODES[settings["mode"]]),
        "compress/high_quality": "true" if settings["high_quality"] else "false",
        "compress/normal_map": str(PICTURE_NORMALS[settings["normal_map"]]),
        "mipmaps/generate": "true" if settings["mipmaps"] else "false",
    }


def read_import_params(import_path):
    """Read key=value entries from the [params] section of a Godot .import file."""
    params = {}
    in_params = False
    for line in Path(import_path).read_text(encoding="utf-8", errors="replace").splitlines():
        s = line.strip()
        if s.startswith("[") and s.endswith("]"):
            in_params = s == "[params]"
            continue
        if in_params and "=" in s:
            k, v = s.split("=", 1)
            params[k.strip()] = v.strip()
    return params


def ensure_picture_import(image_path, settings):
    """Write or update <image>.import so its [params] match `settings`. Returns True if written."""
    image_path = Path(image_path)
    sidecar = image_path.with_name(image_path.name + ".import")
    want = picture_import_params(settings)
    if not sidecar.is_file():
        sidecar.write_text(
            _PICTURE_IMPORT.format(
                mode=want["compress/mode"],
                high_quality=want["compress/high_quality"],
                normal_map=want["compress/normal_map"],
                mipmaps=want["mipmaps/generate"],
            ),
            encoding="utf-8",
        )
        return True
    have = read_import_params(sidecar)
    if all(have.get(k) == v for k, v in want.items()):
        return False
    lines = sidecar.read_text(encoding="utf-8", errors="replace").splitlines()
    out = []
    in_params = False
    seen = set()
    inserted = False
    for line in lines:
        s = line.strip()
        if s.startswith("[") and s.endswith("]"):
            if in_params:
                for k, v in want.items():
                    if k not in seen:
                        out.append(f"{k}={v}")
                inserted = True
            in_params = s == "[params]"
            out.append(line)
            continue
        if in_params and "=" in s:
            k = s.split("=", 1)[0].strip()
            if k in want:
                out.append(f"{k}={want[k]}")
                seen.add(k)
                continue
        out.append(line)
    if in_params and not inserted:
        for k, v in want.items():
            if k not in seen:
                out.append(f"{k}={v}")
    elif not inserted:
        out.extend(["", "[params]", ""] + [f"{k}={v}" for k, v in want.items()])
    sidecar.write_text("\n".join(out) + "\n", encoding="utf-8")
    return True


def apply_picture_imports(mount_dir, files_rel, pictures):
    """Apply `pictures` settings to every image file in `files_rel` under `mount_dir`."""
    mount_dir = Path(mount_dir)
    changed = 0
    for rel in sorted(files_rel):
        if rel.lower().endswith(PICTURE_EXTS):
            target = mount_dir / rel
            if target.is_file() and ensure_picture_import(target, picture_settings(rel, pictures)):
                changed += 1
    return changed


class PlaceError(Exception):
    pass


def _safe_rel(path, label="path"):
    """Validate a clean relative POSIX path with no traversal, links, or .git."""
    if not isinstance(path, str):
        raise PlaceError(f"Invalid {label}: {path!r}")
    try:
        clean = store.plain(path)
    except store.Trouble as err:
        raise PlaceError(str(err)) from err
    parts = PurePosixPath(clean).parts
    if any(p in FORBIDDEN_PARTS for p in parts):
        raise PlaceError(f"Refused {label}: {clean!r}")
    return clean


def _check_package_file(path):
    clean = _safe_rel(path, "package file")
    p = PurePosixPath(clean)
    if p.name in FORBIDDEN_NAMES or p.suffix in FORBIDDEN_SUFFIXES:
        raise PlaceError(f"Refused generated file {clean!r} in place package")
    return clean


def _no_symlinks_to(root, rel_path):
    """Ensure no component along `root / rel_path` is a symlink or has a file where a dir is needed."""
    cur = root
    parts = PurePosixPath(rel_path).parts if rel_path != "." else ()
    for i, part in enumerate(parts):
        cur = cur / part
        if cur.is_symlink():
            raise PlaceError(f"{cur.relative_to(root)} is a link. Places hold plain files only.")
        if i < len(parts) - 1 and cur.exists() and not cur.is_dir():
            raise PlaceError(f"{cur.relative_to(root)} is not a directory")
    return cur


def _rmtree_ro(path):
    """Remove a directory tree that may contain read-only files or folders."""
    path = Path(path)
    if not path.exists() and not path.is_symlink():
        return
    if path.is_symlink() or path.is_file():
        if os.name == "nt":
            os.chmod(path, 0o644)
        path.unlink()
        return
    os.chmod(path, 0o755)
    for item in sorted(path.rglob("*")):
        if item.is_symlink():
            continue
        if item.is_dir():
            os.chmod(item, 0o755)
        elif os.name == "nt":
            os.chmod(item, 0o644)
    shutil.rmtree(path)


def _read_atum_lock(root):
    lock_file = root / "atum.lock.json"
    if lock_file.is_symlink():
        raise PlaceError("atum.lock.json is a link.")
    if not lock_file.is_file():
        raise PlaceError(f"No atum.lock.json in {root}. Pin Atum World with engine.py first.")
    try:
        data = json.loads(lock_file.read_text())
    except ValueError as err:
        raise PlaceError("atum.lock.json is not valid JSON.") from err
    if data.get("version") != 2 or not engine.SHA_RE.fullmatch(str(data.get("commit", ""))):
        raise PlaceError("atum.lock.json is not a pin this tool can read.")
    return data


def _read_lock(root, new=False):
    lock_file = root / LOCK_NAME
    if lock_file.is_symlink():
        raise PlaceError(f"{LOCK_NAME} is a link.")
    if not lock_file.exists():
        if new:
            return None
        raise PlaceError(f"No {LOCK_NAME} in {root}.")
    try:
        data = json.loads(lock_file.read_text())
    except ValueError as err:
        raise PlaceError(f"{LOCK_NAME} is not valid JSON.") from err
    if not isinstance(data, dict) or data.get("version") != LOCK_VERSION or not isinstance(data.get("places"), dict):
        raise PlaceError(f"{LOCK_NAME} is not a lock file this tool can read.")
    project = data.get("project", "game")
    if project != ".":
        _safe_rel(project, "project")
    for place_id, entry in data["places"].items():
        if not ID_RE.fullmatch(place_id) or not isinstance(entry, dict) or entry.get("mount") != _mount_rel(project, place_id):
            raise PlaceError(f"{place_id}: invalid mount in {LOCK_NAME}")
    return data


def write_lock(lock_file, data):
    """Write places.lock.json atomically via store.publish."""
    payload = json.dumps(data, indent=1, ensure_ascii=False, sort_keys=True) + "\n"
    store.publish(lock_file, lambda at: at.write_text(payload))


def _default_project(root, explicit):
    if explicit is not None:
        return "." if explicit == "." else _safe_rel(explicit, "project")
    if (root / "game" / "project.godot").is_file():
        return "game"
    if (root / "project.godot").is_file():
        return "."
    return "game"


def _mount_rel(project, place_id):
    return f"places/{place_id}" if project == "." else f"{project}/places/{place_id}"


def _overlaps(a, b):
    return a == b or (a + "/").startswith(b + "/") or (b + "/").startswith(a + "/")


def _check_engine(need, have, engine_repo, place_id, verified=None):
    if have == need:
        return have
    if engine_repo:
        try:
            ok = engine.check_ancestor(engine_repo, need, have)
        except engine.Pin as err:
            raise PlaceError(str(err)) from err
        if not ok:
            raise PlaceError(
                f"Place {place_id!r} needs Atum World {need[:7]} or newer, and this game pins {have[:7]}"
            )
        return have
    if verified is not None and have == verified:
        return verified
    raise PlaceError(
        f"Place {place_id!r} needs Atum World {need[:7]}, and this game pins {have[:7]}. "
        "Pass --engine ENGINE to verify ancestry, or update Atum World"
    )


def _check_shared(raw):
    if raw is None:
        return []
    if not isinstance(raw, list) or not all(isinstance(p, str) and p.startswith("assets/") for p in raw):
        raise PlaceError(f"{MANIFEST}: 'shared' must be a list of Atum World's folders under assets/")
    return [_safe_rel(p, "shared entry") for p in raw]


def _missing_shared(root, proj, shared, atum):
    # Godot's side files stay behind when a folder goes, and are no folder.
    def there(at): return any(f.is_file() and f.suffix not in (".import", ".uid") for f in at.rglob("*"))
    lacks = [p for p in shared if not there(root / proj / p)]
    # The engine pin maps each source to one destination. Adding it again would move it.
    for source in lacks:
        pinned = atum.get("trees", {}).get(source)
        if pinned and root / pinned != root / proj / source:
            raise PlaceError(f"{source} is already pinned at {pinned}. Refusing to move the game's files.")
    return lacks


def _lacks(root, proj, mount_rel):
    """Atum World's own folders that a mounted place draws with and the game has not got."""
    said = json.loads((root / mount_rel / MANIFEST).read_text())
    return _missing_shared(root, proj, _check_shared(said.get("shared")), _read_atum_lock(root))


def bring_shared(root, proj, entry, engine_repo):
    root = Path(root).resolve()
    lacks = _lacks(root, proj, entry["mount"])
    if not lacks:
        return
    if engine_repo is None or not (root / "engine.py").is_file():
        print(f"It also draws with folders of Atum World that this game lacks. Bring them: python3 engine.py add ENGINE {' '.join(lacks)}")
        return
    done = subprocess.run([sys.executable, str(root / "engine.py"), "add", str(Path(engine_repo).resolve()), *lacks], capture_output=True, text=True)
    if done.returncode:
        raise PlaceError(f"The place is mounted, but {', '.join(lacks)} could not be brought: {(done.stderr or done.stdout).strip()}")
    print(f"Brought from Atum World: {', '.join(lacks)}")


def _read_manifest(git, commit):
    try:
        rows = engine.read_tree(git, commit, MANIFEST)
    except engine.Pin as err:
        raise PlaceError(f"{commit[:7]} has no {MANIFEST}: {err}") from err
    if len(rows) != 1 or rows[0][0] != MANIFEST:
        raise PlaceError(f"{MANIFEST} must be a single file at the repository root")
    try:
        said = json.loads(rows[0][2].decode("utf-8"))
    except (UnicodeDecodeError, ValueError) as err:
        raise PlaceError(f"{MANIFEST} is not valid JSON") from err
    if not isinstance(said, dict):
        raise PlaceError(f"{MANIFEST} must be a JSON object")
    fmt = said.get("format")
    if type(fmt) is not int or fmt != MANIFEST_FORMAT:
        raise PlaceError(f"{MANIFEST}: unsupported format {fmt!r} (expected {MANIFEST_FORMAT})")
    place_id = said.get("id")
    if not isinstance(place_id, str) or not ID_RE.fullmatch(place_id):
        raise PlaceError(f"{MANIFEST}: invalid place id {place_id!r}")
    eng = said.get("engine")
    if not isinstance(eng, str) or not engine.SHA_RE.fullmatch(eng):
        raise PlaceError(f"{MANIFEST}: 'engine' must be a full 40-hex Atum World commit")
    credits_path = _check_package_file(said.get("credits"))
    holds_raw = said.get("holds")
    if not isinstance(holds_raw, list) or not all(isinstance(h, str) for h in holds_raw):
        raise PlaceError(f"{MANIFEST}: 'holds' must be a list of paths")
    holds = [_safe_rel(h, "holds entry") for h in holds_raw]
    for i, a in enumerate(holds):
        for b in holds[i + 1:]:
            if _overlaps(a, b):
                raise PlaceError(f"{MANIFEST}: holds entries {a!r} and {b!r} overlap")
    store_path = said.get("store")
    if store_path is not None:
        store_path = _check_package_file(store_path)
    store_strip = said.get("store_strip")
    if store_strip is not None:
        if not isinstance(store_strip, str) or not store_strip:
            raise PlaceError(f"{MANIFEST}: 'store_strip' must be a non-empty relative path prefix")
        store_strip = _safe_rel(store_strip.rstrip("/"), "store_strip") + "/"
    optional_raw = said.get("optional_packs")
    optional_packs = []
    if optional_raw is not None:
        if not isinstance(optional_raw, list) or not all(isinstance(p, str) and p for p in optional_raw):
            raise PlaceError(f"{MANIFEST}: 'optional_packs' must be a list of pack names")
        optional_packs = sorted(set(optional_raw))
    shared = _check_shared(said.get("shared"))
    pictures = _check_pictures(said.get("pictures"))
    if not holds and not store_path:
        raise PlaceError(f"{MANIFEST}: place must hold at least one path in 'holds' or a 'store' list")
    return {
        "format": fmt,
        "id": place_id,
        "holds": holds,
        "engine": eng,
        "credits": credits_path,
        "store": store_path,
        "store_strip": store_strip,
        "optional_packs": optional_packs,
        "shared": shared,
        "pictures": pictures,
        "raw": rows[0][2],
        "mode": rows[0][1],
    }


def _repo_origin(repo):
    done = subprocess.run(["git", "-C", str(repo), "remote", "get-url", "origin"], capture_output=True, text=True)
    return engine.normalize_repo(done.stdout) if done.returncode == 0 and done.stdout.strip() else ""


def _verify_entry(root, place_id, entry, atum_commit, engine_repo=None):
    mount_rel = _safe_rel(entry.get("mount"), "mount")
    if not engine.SHA_RE.fullmatch(str(entry.get("commit", ""))):
        raise PlaceError(f"{place_id}: invalid commit in {LOCK_NAME}")
    if not engine.SHA_RE.fullmatch(str(entry.get("engine", ""))):
        raise PlaceError(f"{place_id}: invalid engine commit in {LOCK_NAME}")
    _check_engine(entry["engine"], atum_commit, engine_repo, place_id, verified=entry.get("engine_verified"))
    mount = _no_symlinks_to(root, mount_rel)
    if not mount.is_dir():
        raise PlaceError(f"{place_id}: mount folder {mount_rel} is missing")
    files_meta = entry.get("files")
    if not isinstance(files_meta, dict) or not files_meta:
        raise PlaceError(f"{place_id}: lock lists no files")
    expected = {}
    for rel, rec in files_meta.items():
        _check_package_file(rel)
        if not isinstance(rec, dict) or not re.fullmatch(r"[0-9a-f]{64}", str(rec.get("sha256", ""))):
            raise PlaceError(f"{place_id}: invalid file entry {rel!r} in {LOCK_NAME}")
        expected[rel] = rec["sha256"]
    try:
        actual = engine.scan_files(mount, ["."], sidecar_for=set(expected))
    except engine.Pin as err:
        raise PlaceError(f"{place_id}: {err}") from err
    changed, missing, extra = engine.diff_files(expected, actual)
    if changed or missing or extra:
        parts = []
        if changed:
            parts.append("changed: " + ", ".join(changed[:8]) + (" ..." if len(changed) > 8 else ""))
        if missing:
            parts.append("missing: " + ", ".join(missing[:8]) + (" ..." if len(missing) > 8 else ""))
        if extra:
            parts.append("extra: " + ", ".join(extra[:8]) + (" ..." if len(extra) > 8 else ""))
        raise PlaceError(f"{place_id} ({mount_rel}): " + "; ".join(parts))
    return mount_rel, len(expected)


def _pack_strip_for(pack, store_strip):
    """Return store_strip when every top path in pack['holds'] lies under store_strip, else ''."""
    if not store_strip:
        return ""
    stem = store_strip[:-1]
    if pack["holds"] and all(h == stem or h.startswith(store_strip) for h in pack["holds"]):
        return store_strip
    return ""


def _reusable_pack_files(name, pack, prefix, old_mount, old_entry, *, strip=""):
    """Return {full_rel: (old_path, sha256)} if an already-verified mounted pack matches `pack` byte-for-byte."""
    if not old_mount or not old_entry:
        return None
    old_pack = (old_entry.get("packs") or {}).get(name)
    if not isinstance(old_pack, dict):
        return None
    if (
        old_pack.get("file") != pack["file"]
        or old_pack.get("sha256") != pack["sha256"]
        or old_pack.get("contents") != pack["contents"]
    ):
        return None
    old_files = old_entry.get("files") or {}
    matched = {}
    sums = {}
    total_size = 0
    for full_rel, rec in old_files.items():
        if prefix and not full_rel.startswith(prefix):
            continue
        rel = strip + full_rel[len(prefix):]
        if store.left(rel, pack["leave"]):
            continue
        if not any(rel == top or rel.startswith(top + "/") for top in pack["holds"]):
            continue
        src = old_mount / full_rel
        if src.is_symlink() or not src.is_file():
            return None
        total_size += src.stat().st_size
        matched[full_rel] = (src, rec["sha256"])
        sums[rel] = rec["sha256"]
    if len(matched) != pack["files"] or total_size != pack["size"]:
        return None
    if store.together(sums) != pack["contents"]:
        return None
    return matched


def _fetch_store_packs(
    git, commit, store_rel, store_where, work_dir,
    *, place_id="", mirror=None, cache=None, offline=None, old_mount=None, old_entry=None,
    store_strip=None, optional_packs=None, selected_packs=None,
):
    """Read store.json from commit, fetch/verify changed packs via store.py, and reuse unchanged ones.
    Returns (pack_records, {rel_path: (action, src_path, sha256)}, missing_packs)."""
    try:
        rows = engine.read_tree(git, commit, store_rel)
    except engine.Pin as err:
        raise PlaceError(f"{commit[:7]} has no {store_rel}: {err}") from err
    if len(rows) != 1 or rows[0][0] != store_rel:
        raise PlaceError(f"{store_rel} must be a single file")
    book_file = work_dir / "store.json"
    book_file.write_bytes(rows[0][2])
    try:
        said = store.read(book_file)
    except store.Trouble as err:
        raise PlaceError(f"{store_rel}: {err}") from err
    packs = said.get("packs", {})
    opt_set = set(optional_packs or ())
    unknown_opt = opt_set - set(packs)
    if unknown_opt:
        raise PlaceError(f"{MANIFEST}: optional_packs lists unknown pack(s): {', '.join(sorted(unknown_opt))}")
    if selected_packs is not None:
        unknown_sel = set(selected_packs) - set(packs)
        if unknown_sel:
            raise PlaceError(f"{store_rel}: unknown pack(s): {', '.join(sorted(unknown_sel))}")
        wanted = sorted(set(selected_packs))
        # Explicitly requested packs are never silently skipped even if marked optional in the manifest.
        allow_missing = set()
    else:
        wanted = sorted(packs)
        allow_missing = opt_set
    if not wanted:
        return {}, {}, []
    where = store_where or os.environ.get("ATUM_STORE") or said.get("store")
    eff_mirror = mirror if mirror is not None else os.environ.get("ATUM_STORE_MIRROR")
    eff_cache = cache if cache is not None else os.environ.get("ATUM_STORE_CACHE")
    eff_offline = (os.environ.get("ATUM_OFFLINE") == "1") if offline is None else bool(offline)
    prefix = PurePosixPath(store_rel).parent.as_posix()
    prefix = "" if prefix == "." else prefix + "/"
    records = {}
    extracted = {}
    missing_packs = []
    for idx, name in enumerate(wanted):
        pack = packs[name]
        strip = _pack_strip_for(pack, store_strip)
        reused = _reusable_pack_files(name, pack, prefix, old_mount, old_entry, strip=strip)
        if reused is not None:
            for full_rel, (src_path, sha) in reused.items():
                _check_package_file(full_rel)
                if full_rel in extracted:
                    raise PlaceError(f"pack {name}: duplicate path {full_rel!r}")
                extracted[full_rel] = ("link", src_path, sha)
            records[name] = {
                "file": pack["file"],
                "sha256": pack["sha256"],
                "contents": pack["contents"],
            }
            continue
        if not where and not eff_mirror and not eff_cache and not eff_offline:
            if name in allow_missing:
                print(f"{place_id}: optional pack {name!r} is not in the store; skipped")
                missing_packs.append(name)
                continue
            raise PlaceError("Which store? Name it with --store, --mirror, or in ATUM_STORE (or pass --offline for local cache)")
        pack_work = work_dir / f"pack-{idx}"
        pack_work.mkdir()
        packed = pack_work / "archive.tar.xz"
        try:
            store.bring(pack, where, packed, mirror=mirror, cache=cache, offline=offline)
            came, sums = store.unpack(pack, packed, pack_work)
        except store.Missing as err:
            if name in allow_missing:
                print(f"{place_id}: optional pack {name!r} is not in the store; skipped ({err})")
                missing_packs.append(name)
                continue
            raise PlaceError(f"pack {name}: {err}") from err
        except (store.Trouble, OSError, tarfile.TarError, lzma.LZMAError) as err:
            raise PlaceError(f"pack {name}: {err}") from err
        finally:
            if packed.exists():
                packed.unlink()
        for rel, tmp_path in came.items():
            out_rel = rel[len(strip):] if strip and rel.startswith(strip) else rel
            full_rel = _check_package_file(prefix + out_rel)
            if full_rel in extracted:
                raise PlaceError(f"pack {name}: duplicate path {full_rel!r}")
            extracted[full_rel] = ("move", tmp_path, sums[rel])
        records[name] = {
            "file": pack["file"],
            "sha256": pack["sha256"],
            "contents": pack["contents"],
        }
    return records, extracted, sorted(missing_packs)


def _preserve_sidecars(old_mount, old_entry, staging, files_lock):
    """Copy Godot .import/.uid sidecars for files whose path and SHA-256 did not change."""
    if not old_mount or not old_mount.is_dir() or not old_entry:
        return
    old_files = old_entry.get("files") or {}
    for rel, rec in files_lock.items():
        old_rec = old_files.get(rel)
        if not isinstance(old_rec, dict) or old_rec.get("sha256") != rec["sha256"]:
            continue
        for suf in (".import", ".uid"):
            src = old_mount / (rel + suf)
            if src.is_file() and not src.is_symlink():
                dest = staging / (rel + suf)
                dest.parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(src, dest)
                os.chmod(dest, 0o644)


def take(
    root, place_repo, commit,
    *, branch=None, store_where=None, mirror=None, cache=None, offline=None, engine_repo=None, project=None,
    packs=None,
):
    root = Path(root).resolve()
    atum = _read_atum_lock(root)
    atum_commit = atum["commit"]
    old_lock = _read_lock(root, new=True)
    proj = _default_project(root, project if project is not None else (old_lock.get("project") if old_lock else None))
    if old_lock and old_lock.get("project", "game") != proj:
        raise PlaceError(f"{LOCK_NAME} already uses project {old_lock.get('project')!r}, not {proj!r}")

    # Peek at origin for repository matching once we know the place id.
    try:
        git = engine.reader(place_repo, commit, branch=branch, repository=None)
    except engine.Pin as err:
        raise PlaceError(str(err)) from err

    manifest = _read_manifest(git, commit)
    _missing_shared(root, proj, manifest["shared"], atum)
    place_id = manifest["id"]
    selected_packs = sorted(set(packs)) if packs else None
    if selected_packs is not None and not manifest["store"]:
        raise PlaceError(f"Place {place_id!r} has no store.json for --pack")
    old_entry = old_lock["places"].get(place_id) if old_lock else None
    repo_url = _repo_origin(place_repo)
    if old_entry and old_entry.get("repository"):
        try:
            git = engine.reader(place_repo, commit, branch=branch, repository=old_entry["repository"])
        except engine.Pin as err:
            raise PlaceError(str(err)) from err
        repo_url = old_entry["repository"]

    verified_engine = _check_engine(
        manifest["engine"], atum_commit, engine_repo, place_id,
        verified=old_entry.get("engine_verified") if old_entry and old_entry["engine"] == manifest["engine"] else None,
    )

    mount_rel = _mount_rel(proj, place_id)
    for tree_dest in atum.get("trees", {}).values():
        if _overlaps(mount_rel, tree_dest):
            raise PlaceError(f"{mount_rel} overlaps engine folder {tree_dest}")
    if old_lock:
        for other_id, other in old_lock["places"].items():
            if other_id != place_id and _overlaps(mount_rel, other["mount"]):
                raise PlaceError(f"{mount_rel} overlaps place {other_id!r} at {other['mount']}")

    mount = _no_symlinks_to(root, mount_rel)
    same_pin = False
    if old_entry is None:
        if mount.exists():
            raise PlaceError(f"{mount_rel} already exists and is not managed by {LOCK_NAME}")
    elif mount.exists():
        # Refuse overwriting local edits inside an existing mounted place.
        _verify_entry(root, place_id, old_entry, atum_commit, engine_repo=engine_repo)
        same_pin = (
            old_entry["commit"] == commit
            and old_entry["mount"] == mount_rel
            and old_entry["engine"] == manifest["engine"]
            and old_entry.get("engine_verified") == verified_engine
            and old_entry.get("repository", "") == repo_url
            and old_entry.get("selected_packs") == selected_packs
        )
        # Idempotent fast path: same commit, same selection, no missing optional packs -> do nothing.
        if same_pin and not old_entry.get("missing_packs"):
            if manifest["pictures"] is not None:
                apply_picture_imports(mount, old_entry["files"], manifest["pictures"])
            print(f"{place_id} {commit[:7]}: already up to date ({len(old_entry['files'])} files)")
            return old_entry, False

    # Collect Git files from commit (never working tree).
    git_files = {MANIFEST: (manifest["mode"], manifest["raw"])}
    try:
        credit_rows = engine.read_tree(git, commit, manifest["credits"])
    except engine.Pin as err:
        raise PlaceError(f"{commit[:7]} has no credits file {manifest['credits']}: {err}") from err
    if len(credit_rows) != 1 or credit_rows[0][0] != manifest["credits"] or not credit_rows[0][2].strip():
        raise PlaceError(f"Credits file {manifest['credits']} must be a non-empty file")
    git_files[manifest["credits"]] = (credit_rows[0][1], credit_rows[0][2])

    for item in manifest["holds"]:
        try:
            rows = engine.read_tree(git, commit, item)
        except engine.Pin as err:
            raise PlaceError(str(err)) from err
        for name, mode, data in rows:
            clean = _check_package_file(name)
            git_files[clean] = (mode, data)

    # Ensure mount parent exists (no symlinks) so staging is on the same filesystem.
    mount.parent.mkdir(parents=True, exist_ok=True)
    _no_symlinks_to(root, PurePosixPath(mount_rel).parent.as_posix())

    staging = Path(tempfile.mkdtemp(prefix=f".staging-{place_id}-", dir=mount.parent))
    backup = None
    moved_in = False
    verified_mount = mount if (old_entry is not None and mount.is_dir()) else None
    try:
        pack_records = {}
        pack_files = {}
        missing_packs = []
        with tempfile.TemporaryDirectory(prefix=f".placework-{place_id}-", dir=mount.parent) as work_tmp:
            work_dir = Path(work_tmp)
            if manifest["store"]:
                pack_records, pack_files, missing_packs = _fetch_store_packs(
                    git, commit, manifest["store"], store_where, work_dir,
                    place_id=place_id, mirror=mirror, cache=cache, offline=offline,
                    old_mount=verified_mount, old_entry=old_entry,
                    store_strip=manifest["store_strip"],
                    optional_packs=manifest["optional_packs"],
                    selected_packs=selected_packs,
                )
                # If the same pin still has the exact same missing optional packs, leave mount and lock untouched.
                if (
                    same_pin
                    and pack_records == (old_entry.get("packs") or {})
                    and missing_packs == (old_entry.get("missing_packs") or [])
                ):
                    print(f"{place_id} {commit[:7]}: already up to date ({len(old_entry['files'])} files)")
                    return old_entry, False
                overlap = set(git_files) & set(pack_files)
                if overlap:
                    first = sorted(overlap)[0]
                    raise PlaceError(f"{first!r} appears in both Git and a store pack")

            all_names = sorted(set(git_files) | set(pack_files))
            try:
                store.apart(all_names)
            except store.Trouble as err:
                raise PlaceError(str(err)) from err

            files_lock = {}
            for rel, (mode, data) in sorted(git_files.items()):
                dest = staging / rel
                dest.parent.mkdir(parents=True, exist_ok=True)
                dest.write_bytes(data)
                os.chmod(dest, 0o555 if mode == "100755" else 0o444)
                files_lock[rel] = {"sha256": engine.digest(data), "mode": mode}

            for rel, (action, src_path, sha) in sorted(pack_files.items()):
                dest = staging / rel
                dest.parent.mkdir(parents=True, exist_ok=True)
                if action == "link":
                    try:
                        os.link(src_path, dest)
                    except OSError:
                        shutil.copyfile(src_path, dest)
                    os.chmod(dest, 0o444)
                else:
                    try:
                        os.replace(src_path, dest)
                    except OSError:
                        shutil.copyfile(src_path, dest)
                    os.chmod(dest, 0o444)
                files_lock[rel] = {"sha256": sha, "mode": "100644"}

            _preserve_sidecars(verified_mount, old_entry, staging, files_lock)
            if manifest["pictures"] is not None:
                apply_picture_imports(staging, files_lock, manifest["pictures"])

        # Ensure every directory inside staging is 0755 (writable for Godot .import/.uid sidecars).
        os.chmod(staging, 0o755)
        for d in staging.rglob("*"):
            if d.is_dir():
                os.chmod(d, 0o755)

        new_entry = {
            "repository": repo_url,
            "commit": commit,
            "format": manifest["format"],
            "mount": mount_rel,
            "engine": manifest["engine"],
            "engine_verified": verified_engine,
            "credits": manifest["credits"],
            "packs": pack_records,
            "files": files_lock,
        }
        if missing_packs:
            new_entry["missing_packs"] = missing_packs
        if selected_packs is not None:
            new_entry["selected_packs"] = selected_packs
        new_places = dict(old_lock["places"]) if old_lock else {}
        new_places[place_id] = new_entry
        new_lock = {"version": LOCK_VERSION, "project": proj, "places": new_places}

        if mount.exists():
            backup = mount.parent / f".backup-{place_id}-{os.getpid()}-{id(staging):x}"
            os.rename(mount, backup)
        os.rename(staging, mount)
        moved_in = True
        write_lock(root / LOCK_NAME, new_lock)
    except BaseException:
        if moved_in and mount.exists():
            try:
                os.rename(mount, staging)
            except OSError:
                _rmtree_ro(mount)
        if backup is not None and backup.exists() and not mount.exists():
            os.rename(backup, mount)
        raise
    finally:
        if staging.exists():
            _rmtree_ro(staging)
    if backup is not None and backup.exists():
        _rmtree_ro(backup)

    print(f"{place_id} {commit[:7]}: mounted {len(new_entry['files'])} files at {mount_rel}")
    return new_entry, True


def check(root, ids=None, *, engine_repo=None):
    root = Path(root).resolve()
    atum = _read_atum_lock(root)
    lock = _read_lock(root)
    places = lock["places"]
    wanted = list(ids) if ids else sorted(places)
    missing_ids = [i for i in wanted if i not in places]
    if missing_ids:
        raise PlaceError(f"{LOCK_NAME} has no place {', '.join(repr(i) for i in missing_ids)}")
    errors = []
    for place_id in wanted:
        try:
            entry = places[place_id]
            mount_rel, count = _verify_entry(root, place_id, entry, atum["commit"], engine_repo=engine_repo)
            lacks = _lacks(root, lock.get("project", "game"), mount_rel)
            if lacks:
                raise PlaceError(f"{place_id} draws with folders of Atum World that this game lacks: python3 engine.py add ENGINE {' '.join(lacks)}")
            miss = entry.get("missing_packs") or []
            note = f", {len(miss)} optional pack(s) not mounted" if miss else ""
            print(f"{place_id} {entry['commit'][:7]}: ok ({count} files at {mount_rel}{note})")
        except PlaceError as err:
            errors.append(str(err))
    if errors:
        raise PlaceError("\n".join(errors))
    return len(wanted)


def drop(root, place_id, *, engine_repo=None):
    root = Path(root).resolve()
    atum = _read_atum_lock(root)
    lock = _read_lock(root)
    if place_id not in lock["places"]:
        raise PlaceError(f"{LOCK_NAME} has no place {place_id!r}")
    entry = lock["places"][place_id]
    mount = _no_symlinks_to(root, _safe_rel(entry["mount"], "mount"))
    if mount.exists():
        _verify_entry(root, place_id, entry, atum["commit"], engine_repo=engine_repo)
    new_places = {k: v for k, v in lock["places"].items() if k != place_id}
    write_lock(root / LOCK_NAME, {"version": LOCK_VERSION, "project": lock.get("project", "game"), "places": new_places})
    if mount.exists():
        _rmtree_ro(mount)
    print(f"{place_id}: dropped")


def list_places(root):
    root = Path(root).resolve()
    lock = _read_lock(root)
    for place_id in sorted(lock["places"]):
        entry = lock["places"][place_id]
        miss = entry.get("missing_packs") or []
        note = f"  ({len(miss)} optional not mounted)" if miss else ""
        print(
            f"{place_id}  {entry['commit'][:7]}  {entry['mount']}  "
            f"{len(entry['files'])} files  engine>={entry['engine'][:7]}{note}"
        )
    return lock["places"]


def main(words):
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="cmd", required=True)

    p_take = sub.add_parser("take", help="Mount or update a place package at a commit")
    p_take.add_argument("repo", type=Path, help="Git clone of the place package")
    p_take.add_argument("commit", help="Full 40-hex commit SHA")
    p_take.add_argument("--branch", help="Require commit to be on origin/BRANCH")
    p_take.add_argument("--store", help="store.py folder or https:// URL (else ATUM_STORE or store.json)")
    p_take.add_argument("--mirror", help="store.py mirror folder or https:// URL checked before --store")
    p_take.add_argument("--cache", help="local pack cache folder (else ATUM_STORE_CACHE or ~/.cache/atum/store)")
    p_take.add_argument("--offline", action="store_true", default=None, help="forbid network downloads; reuse mounted packs, cache, or local mirror/store")
    p_take.add_argument("--pack", action="append", dest="packs", help="mount only the named pack(s) from store.json (repeatable)")
    p_take.add_argument("--engine", type=Path, help="Atum World clone to check minimum engine ancestry and to bring the shared folders that the place names")
    p_take.add_argument("--root", type=Path, default=Path("."), help="Game root holding atum.lock.json")
    p_take.add_argument("--project", help="Godot project folder relative to --root (default: game or .)")

    p_check = sub.add_parser("check", help="Verify mounted places against places.lock.json")
    p_check.add_argument("ids", nargs="*", help="Place IDs to check (default: all)")
    p_check.add_argument("--engine", type=Path, help="Atum World clone to verify updated atum.lock.json")
    p_check.add_argument("--root", type=Path, default=Path("."), help="Game root holding atum.lock.json")

    p_drop = sub.add_parser("drop", help="Remove a mounted place cleanly")
    p_drop.add_argument("id", help="Place ID to drop")
    p_drop.add_argument("--engine", type=Path, help="Atum World clone to check engine ancestry")
    p_drop.add_argument("--root", type=Path, default=Path("."), help="Game root holding atum.lock.json")

    p_list = sub.add_parser("list", help="List pinned places")
    p_list.add_argument("--root", type=Path, default=Path("."), help="Game root holding places.lock.json")

    args = parser.parse_args(words)
    engine_repo = getattr(args, "engine", None) or (Path(os.environ["ENGINE"]) if os.environ.get("ENGINE") else None)
    if args.cmd == "take":
        entry, _new = take(
            args.root, args.repo, args.commit,
            branch=args.branch, store_where=args.store,
            mirror=args.mirror, cache=args.cache, offline=args.offline,
            engine_repo=engine_repo, project=args.project, packs=args.packs,
        )
        bring_shared(args.root, _read_lock(args.root).get("project", "game"), entry, engine_repo)
    elif args.cmd == "check":
        check(args.root, args.ids, engine_repo=engine_repo)
    elif args.cmd == "drop":
        drop(args.root, args.id, engine_repo=engine_repo)
    elif args.cmd == "list":
        list_places(args.root)
    return 0


if __name__ == "__main__":
    try:
        sys.exit(main(sys.argv[1:]))
    except (PlaceError, engine.Pin, store.Trouble, OSError) as wrong:
        raise SystemExit(str(wrong))
