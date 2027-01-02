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
import hashlib
import json
import lzma
import math
import os
import re
import shutil
import struct
import subprocess
import sys
import zlib
from pathlib import Path

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import cast
BIXBY_GAME = HERE.parent / "game"
PINNED_ATUM = HERE.parent / "atum"
ENGINE = Path(os.environ["ATUM"]).expanduser().resolve() if "ATUM" in os.environ else (
    PINNED_ATUM if (PINNED_ATUM / "tools/play/web/ahead.js").is_file() else (Path.home() / "anka-world")
)

# Those that data/story/*/block.json parks in a street.
PARKED = {car["car"] for block in (BIXBY_GAME / "data/story").glob("*/block.json") for car in json.loads(block.read_text()).get("cars", [])}
STRETCH_CACHE_VERSION = "v2"
# Of a stretch: the plants that the laser found (planting/growth.gd) and the road's edge (streets/roadside.gd).
ALIVE = ("growth.bin", "roadside.json")
# Metres from the road's edges within which a page keeps the survey of scrub and ferns: thin_survey().
SURVEY_KEEP = 500.0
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
DEWEY_MID = 400.0
# All 9 baked lightmaps must stay RAW (multiplying BC7 blocks shows banding on walls/doors).
BAKED_LIGHTMAPS = {"light0.png", "tint0.png", "shade.png"}

PRESET = """[preset.0]
name="Web"
platform="Web"
runnable=true
export_filter="all_resources"
include_filter="data/through/*,data/story/*,data/story/town/*,data/story/attractions/*,data/story/king_city/*,data/journey.json,data/services.json,data/road.json,data/place.json,data/words.json,data/traveller.json,data/cast.json,data/cast/*,data/road_scans.json,data/stretches/manifest.json,data/venues/*.json,assets/story/*,assets/sounds/everyday/*,assets/people/players/*,assets/scans/polyhaven.json,assets/cars/model_y/*,assets/cars/model_y/scans/*,assets/cars/*/far.glb.bin,assets/cars/*/plain.glb.bin,assets/cars/*/sheet.json"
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


def resolve_stretches(src: Path, stretches_dir: Path | None, only: list[str] | None = None) -> list[tuple[dict, Path]]:
    """Resolve all stretches listed in data/road.json (in road.json order) from --stretches, src, or ~/wanderlust."""
    road_path = src / "data/road.json"
    if not road_path.is_file():
        return []
    road_rows = json.loads(road_path.read_text())
    candidates = []
    if stretches_dir is not None:
        candidates.append(stretches_dir.expanduser().resolve())
    else:
        candidates.append(src / "data/stretches")
        main_checkout = Path.home() / "wanderlust/places/bixby/game/data/stretches"
        if main_checkout.resolve() != (src / "data/stretches").resolve():
            candidates.append(main_checkout)
    only_set = set(only) if only else None
    found: list[tuple[dict, Path]] = []
    for row in road_rows:
        sid = row["id"]
        if only_set is not None and sid not in only_set:
            continue
        sdir = None
        for root in candidates:
            if (root / sid / "town/town.json").is_file():
                sdir = root / sid
                break
        if sdir is None:
            if only_set is not None:
                sys.exit(f"Requested stretch not found: {sid} (searched {', '.join(str(c) for c in candidates)})")
            # road.gd stops at the first missing stretch in road.json order, so keep only the contiguous prefix.
            break
        found.append((row, sdir))
    if not found:
        sys.exit(f"No Highway 1 stretches found (searched {', '.join(str(c) for c in candidates)})")
    return found


def _effective_own(row: dict, town_plan: dict, is_last: bool) -> tuple[float, float, float, float]:
    """Effective own rectangle matching road.gd (list[-1].open) + stretch.gd (_beyond)."""
    ox0, oz0, ox1, oz1 = [float(v) for v in row["own"]]
    ends = row.get("ends", [])
    if is_last and len(ends) > 1:
        open_side = int(ends[-1])
        land = town_plan.get("land", {})
        if land:
            lx, lz = float(land["x"]), float(land["z"])
            cell = float(land["cell"])
            lx1 = lx + (int(land["columns"]) - 1) * cell
            lz1 = lz + (int(land["rows"]) - 1) * cell
            if open_side == 0:
                ox0 = min(ox0, lx)
            elif open_side == 1:
                oz0 = min(oz0, lz)
            elif open_side == 2:
                ox1 = max(ox1, lx1)
            elif open_side == 3:
                oz1 = max(oz1, lz1)
    return ox0, oz0, ox1, oz1


def _skip_stretch_file(rel: Path) -> bool:
    name = rel.name
    if rel.parts[0].startswith("town2") or rel.suffix in (".import", ".uid"):
        return True
    # road.gd never reads stretch far.* from staged remote dirs. What grows and what stands beside the road (ALIVE) is staged beside the
    # packed stretch and not in it: better plants then leave the ground's cache and its files as they are.
    if name in (".DS_Store", "far.webp", "far.bin", "far.json") or rel.as_posix() in ALIVE:
        return True
    return False


def thin_survey(pdir: Path) -> None:
    """The survey of what grows, kept within SURVEY_KEEP metres of the road's edges (the engine's tools/landscape/thin.py): scrub and ferns are
    drawn within 420 m of the eye, and a browser holds two stretches' surveys in a heap that never shrinks. An app keeps the whole one."""
    import zlib
    import importlib.util
    spec = importlib.util.spec_from_file_location("atum_thin", ENGINE / "tools/landscape/thin.py")
    thin = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(thin)
    sheet = json.loads((pdir / "growth.json").read_text())
    if sheet.get("version") != 2 or not sheet.get("columns"):
        return
    lines = []
    for edge in json.loads((pdir / "roadside.json").read_text()).get("edges", []):
        p = edge["points"]
        lines += [(p[k], p[k + 2]) for k in range(0, len(p), 4)]
    if not lines:
        return
    more, out = thin.thin(sheet, zlib.decompress((pdir / sheet["file"]).read_bytes()), lines, SURVEY_KEEP)
    # The sheet in the staged folder is a link into the cache of packed stretches: a new file, never a change to that one.
    for name in ("growth.json", "growth.json.br", sheet["file"], sheet["file"] + ".br"):
        (pdir / name).unlink(missing_ok=True)
    (pdir / "growth.json").write_text(json.dumps(more) + "\n")
    (pdir / sheet["file"]).write_bytes(zlib.compress(out, 9))
    print(f"  survey of {pdir.name}: {sheet['bytes'] / 1048576:.1f} MB to {more['bytes'] / 1048576:.1f} MB in memory")


def stage_alive(src: Path, sid: str, sdir: Path, pdir: Path, brotli: bool) -> tuple[list[str], int]:
    """A stretch's plants and roadside into its staged folder: the names for its manifest, and their bytes on the wire.

    This checkout's own file wins over the one beside the stretch's big files, which may be an older state of another checkout."""
    names, wire = [], 0
    for name in ALIVE:
        one = next((f for f in (src / "data/stretches" / sid / name, sdir / name) if f.is_file()), None)
        if one is None:
            continue
        to = pdir / name
        if to.exists():
            to.unlink()
        shutil.copy2(one, to)
        (pdir / (name + ".br")).unlink(missing_ok=True)
        names.append(name)
    if "growth.bin" in names and "roadside.json" in names and (pdir / "growth.json").is_file():
        thin_survey(pdir)
    if names and brotli:
        _brotli_dir(pdir)
    for name in names:
        br = pdir / (name + ".br")
        wire += min((pdir / name).stat().st_size, br.stat().st_size) if br.is_file() else (pdir / name).stat().st_size
    return names, wire


def _stretch_input_hash(sdir: Path, row: dict, ground_format: str, is_last: bool) -> tuple[str, int]:
    h = hashlib.sha256()
    h.update(f"{STRETCH_CACHE_VERSION}|{ground_format}|{row['id']}|{row['own']}|{row.get('ends', [])}|{is_last}\n".encode())
    raw_bytes = 0
    for path in sorted(sdir.rglob("*")):
        if not path.is_file():
            continue
        rel = path.relative_to(sdir)
        st = path.stat()
        raw_bytes += st.st_size
        if _skip_stretch_file(rel):
            continue
        h.update(rel.as_posix().encode() + b"\0")
        with path.open("rb") as f:
            while chunk := f.read(1 << 20):
                h.update(chunk)
    return h.hexdigest()[:16], raw_bytes


def _link_or_copy(src: Path, dst: Path) -> None:
    dst.parent.mkdir(parents=True, exist_ok=True)
    if dst.exists():
        dst.unlink()
    try:
        os.link(src, dst)
    except OSError:
        shutil.copy2(src, dst)


def _brotli_dir(folder: Path) -> None:
    """Create matching-mtime .br copies beside every file in folder (same quality=9/lgwin=24 as pack.mjs)."""
    script = """
import { readdirSync, readFileSync, statSync, utimesSync, writeFileSync, existsSync } from 'node:fs'
import { join } from 'node:path'
import { brotliCompress, constants as z } from 'node:zlib'
import { promisify } from 'node:util'
const squeeze = promisify(brotliCompress)
const root = process.argv[1]
const files = readdirSync(root, { recursive: true, withFileTypes: true })
  .filter((f) => f.isFile() && !f.name.endsWith('.br') && f.name !== '_meta.json')
  .map((f) => join(f.parentPath, f.name))
const one = async (file) => {
  const { size, mtime } = statSync(file)
  const to = file + '.br'
  if (!existsSync(to) || statSync(to).mtimeMs !== mtime.getTime()) {
    const out = await squeeze(readFileSync(file), { params: { [z.BROTLI_PARAM_QUALITY]: 9, [z.BROTLI_PARAM_LGWIN]: 24, [z.BROTLI_PARAM_SIZE_HINT]: size } })
    writeFileSync(to, out)
    utimesSync(to, mtime, mtime)
  }
}
await Promise.all([0, 1, 2].map(async () => { while (files.length) await one(files.pop()) }))
"""
    run("node", "--input-type=module", "-e", script, folder.resolve())


def pack_stretch_cached(row: dict, sdir: Path, cache_root: Path, ground_format: str, is_last: bool, brotli: bool = True) -> tuple[Path, dict]:
    """Pack one stretch into cache_root/<sid>-<hash16>/ (or reuse cache hit). Returns (cache_dir, meta)."""
    sid = row["id"]
    key, raw_bytes = _stretch_input_hash(sdir, row, ground_format, is_last)
    cdir = cache_root / f"{sid}-{key}"
    meta_path = cdir / "_meta.json"
    if meta_path.is_file():
        if brotli and not (cdir / "town/town.json.br").is_file():
            _brotli_dir(cdir)
        meta = json.loads(meta_path.read_text())
        meta["cached"] = True
        return cdir, meta

    # Clean stale caches for the same stretch id to keep disk usage bounded.
    cache_root.mkdir(parents=True, exist_ok=True)
    for old in cache_root.glob(f"{sid}-*"):
        if old != cdir and old.is_dir():
            shutil.rmtree(old, ignore_errors=True)
    tmp = cache_root / f".half-{sid}-{key}"
    shutil.rmtree(tmp, ignore_errors=True)
    tmp.mkdir(parents=True)

    sys.path.insert(0, str(ENGINE / "tools/play"))
    from slim import slim

    town_plan = json.loads((sdir / "town/town.json").read_text())
    ox0, oz0, ox1, oz1 = _effective_own(row, town_plan, is_last)
    was_packed = bool(town_plan.get("packed", False))
    kept_sections = []
    kept_ids = set()
    dropped_glbs = 0
    for sec in town_plan.get("sections", []):
        ax, az = sec["at"]
        if ox0 <= ax < ox1 and oz0 <= az < oz1:
            kept_sections.append(sec)
            kept_ids.add(sec["id"])
        else:
            dropped_glbs += 1

    core_files: list[str] = []
    ground_targets: list[Path] = []
    for path in sorted(sdir.rglob("*")):
        if not path.is_file():
            continue
        rel = path.relative_to(sdir)
        if _skip_stretch_file(rel):
            continue
        is_town_glb = len(rel.parts) == 2 and rel.parts[0] == "town" and path.name.endswith(".glb.bin")
        if is_town_glb:
            sec_id = path.name[:-len(".glb.bin")]
            if sec_id not in kept_ids:
                continue
            out = tmp / rel
            out.parent.mkdir(parents=True, exist_ok=True)
            data = path.read_bytes()
            if was_packed:
                data = zlib.decompress(data)
            if data[:4] == b"glTF":
                data = slim(data)
            out.write_bytes(data)
            continue
        out = tmp / rel
        out.parent.mkdir(parents=True, exist_ok=True)
        if rel.as_posix() == "town/town.json":
            trimmed = dict(town_plan)
            trimmed["sections"] = kept_sections
            trimmed["packed"] = False
            out.write_text(json.dumps(trimmed, separators=(",", ":")))
        else:
            shutil.copy2(path, out)
        if rel.as_posix() in ("ground.webp", "floor.webp"):
            ground_targets.append(out)
        core_files.append(rel.as_posix())

    if ground_targets and ground_format in ("s3tc", "bptc"):
        pack_opts = ["--pad4", "--raw"]
        if ground_format == "bptc":
            pack_opts += ["--bptc", "--out-ext", ".atex"]
        pack_script = BIXBY_GAME / "addons/anka_world/pictures_pack.gd"
        run(os.environ["GODOT"], "--headless", "--script", pack_script.resolve(), "--", *pack_opts, *[p.resolve() for p in ground_targets])
        if ground_format == "bptc":
            for p in ground_targets:
                atex = p.with_suffix(".atex")
                if atex.is_file():
                    core_files.append(atex.name)

    if brotli:
        _brotli_dir(tmp)

    core_set = set(core_files)
    wire_bytes = core_wire = glb_wire = ground_wire = land_wire = 0
    for f in tmp.rglob("*"):
        if not f.is_file() or f.name.endswith(".br") or f.name == "_meta.json":
            continue
        rel_s = f.relative_to(tmp).as_posix()
        br = f.with_name(f.name + ".br")
        sz = min(f.stat().st_size, br.stat().st_size) if br.is_file() else f.stat().st_size
        wire_bytes += sz
        if rel_s in core_set:
            core_wire += sz
        elif rel_s.startswith("town/") and rel_s.endswith(".glb.bin"):
            glb_wire += sz
        if rel_s in ("ground.webp", "ground.atex", "floor.webp", "floor.atex"):
            ground_wire += sz
        elif rel_s == "town/land.bin":
            land_wire += sz

    meta = {
        "id": sid,
        "hash": key,
        "ground_format": ground_format,
        "core_files": core_files,
        "raw_bytes": raw_bytes,
        "wire_bytes": wire_bytes,
        "core_wire": core_wire,
        "glb_wire": glb_wire,
        "ground_wire": ground_wire,
        "land_wire": land_wire,
        "glb_kept": len(kept_ids),
        "glb_dropped": dropped_glbs,
        "cached": False,
    }
    (tmp / "_meta.json").write_text(json.dumps(meta, indent=1) + "\n")
    if cdir.exists():
        shutil.rmtree(cdir, ignore_errors=True)
    tmp.rename(cdir)
    return cdir, meta


def required_parts(src: Path, scans_dir: Path | None, resolved_stretches: list[tuple[dict, Path]]) -> Path:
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
    for town in [src / "data/story/sm", *(sdir / "town" for _, sdir in resolved_stretches)]:
        for file in ("town.json", "levels.bin", "network.json", *(("land.bin", "../ground.webp") if town.name == "town" else ())):
            if not (town / file).is_file():
                sys.exit(f"Missing town file: {town / file}")
        for row in json.loads((town / "town.json").read_text())["sections"]:
            section = town / (row["id"] + ".glb.bin")
            if not section.is_file():
                sys.exit(f"Missing street section: {section}")
    return scan_source


def _image_dims(path: Path) -> tuple[int, int] | None:
    """Read (width, height) from PNG or JPEG header without external libraries."""
    raw = path.read_bytes()
    if len(raw) >= 24 and raw[:8] == b"\x89PNG\r\n\x1a\n":
        w, h = struct.unpack(">II", raw[16:24])
        return w, h
    if len(raw) >= 4 and raw[:2] == b"\xff\xd8":
        i = 2
        n = len(raw)
        while i + 9 < n:
            if raw[i] != 0xFF:
                break
            while i < n and raw[i] == 0xFF:
                i += 1
            if i >= n:
                break
            marker = raw[i]
            i += 1
            if marker in (0xD8, 0xD9) or (0xD0 <= marker <= 0xD7):
                continue
            if i + 2 > n:
                break
            seg_len = struct.unpack(">H", raw[i:i + 2])[0]
            if marker in (0xC0, 0xC1, 0xC2, 0xC3, 0xC5, 0xC6, 0xC7, 0xC9, 0xCA, 0xCB, 0xCD, 0xCE, 0xCF) and i + 7 <= n:
                h, w = struct.unpack(">HH", raw[i + 3:i + 7])
                return w, h
            i += seg_len
    return None


def _compress_imports(dst: Path, texture_format: str) -> None:
    """Switch >=1 MB raw imported textures in sm_dewey, sm_bubueys and sm_streets to BC7 VRAM compression (keeping baked lightmaps RAW; no S3TC)."""
    if texture_format != "bptc":
        return
    hq = "true"
    targets: list[Path] = []
    for folder in ("story/places/sm_dewey", "data/story/sm_dewey", "data/story/sm_bubueys", "data/story/sm_streets"):
        root = dst / folder
        if not root.is_dir():
            continue
        for img in sorted(root.iterdir()):
            if not img.is_file() or img.suffix.lower() not in (".png", ".jpg", ".jpeg"):
                continue
            if img.name in BAKED_LIGHTMAPS:
                continue
            dims = _image_dims(img)
            if not dims or dims[0] * dims[1] * 4 < 1048576:
                continue
            targets.append(img)
    changed = 0
    for img in targets:
        imp = img.with_name(img.name + ".import")
        rel = "res://" + img.relative_to(dst).as_posix()
        if imp.is_file():
            text = imp.read_text()
            if "compress/mode=0" not in text:
                continue
            text = re.sub(r"^compress/mode=.*$", "compress/mode=2", text, flags=re.M)
            text = re.sub(r"^compress/high_quality=.*$", f"compress/high_quality={hq}", text, flags=re.M)
            text = re.sub(r"^compress/normal_map=.*$", "compress/normal_map=2", text, flags=re.M)
            text = re.sub(r"^detect_3d/compress_to=.*$", "detect_3d/compress_to=0", text, flags=re.M)
            imp.write_text(text)
            changed += 1
        else:
            imp.write_text(
                '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n'
                f'[deps]\n\nsource_file="{rel}"\n\n'
                '[params]\n\ncompress/mode=2\n'
                f'compress/high_quality={hq}\n'
                'compress/normal_map=2\nmipmaps/generate=true\n'
                'process/fix_alpha_border=true\ndetect_3d/compress_to=0\n'
            )
            changed += 1
    if changed:
        print(f"Switched {changed} >=1 MB imported textures to {texture_format.upper()} (compress/mode=2, high_quality={hq})")


def _dist_box_xz(lo: list[float], hi: list[float], center: tuple[float, float]) -> float:
    dx = max(float(lo[0]) - center[0], center[0] - float(hi[0]), 0.0)
    dz = max(float(lo[2]) - center[1], center[1] - float(hi[2]), 0.0)
    return math.hypot(dx, dz)


def _split_sm_houses(src_dir: Path, near_dir: Path, far_dir: Path, center: tuple[float, float], radius: float) -> tuple[int, int]:
    """Split sm_houses into near (< radius from center) and far (>= radius) Fronts datasets with exact records/roofs/boxes."""
    idx = json.loads((src_dir / "index.json").read_text())
    rec_raw = (src_dir / "records.bin").read_bytes()
    roof_raw = (src_dir / "roofs.bin").read_bytes()
    box_raw = (src_dir / "boxes.bin").read_bytes() if (src_dir / "boxes.bin").is_file() else b""
    rec_stride = int(idx["fields"]) * 4
    roof_stride = 16  # 4 floats per roof corner

    near_secs, far_secs = [], []
    for sec in idx["sections"]:
        (near_secs if _dist_box_xz(sec["low"], sec["high"], center) < radius else far_secs).append(sec)

    near_boxes = bytearray()
    far_boxes = bytearray()
    for off in range(0, len(box_raw), 24):
        x0, z0, x1, z1, y0, y1 = struct.unpack_from("<6f", box_raw, off)
        d = min(math.hypot(x0 - center[0], z0 - center[1]), math.hypot(x1 - center[0], z1 - center[1]))
        (near_boxes if d < radius else far_boxes).extend(box_raw[off:off + 24])

    def _write_half(out_dir: Path, secs: list[dict], boxes: bytearray) -> None:
        out_dir.mkdir(parents=True, exist_ok=True)
        out_rec = bytearray()
        out_roof = bytearray()
        out_secs = []
        rec_cursor = 0
        roof_cursor = 0
        for sec in secs:
            s = dict(sec)
            st0, stn = int(sec["strips"][0]), int(sec["strips"][1])
            bl0, bln = int(sec["blocks"][0]), int(sec["blocks"][1])
            fl0, fln = int(sec["flats"][0]), int(sec["flats"][1])
            if bl0 == st0 + stn:
                out_rec.extend(rec_raw[st0 * rec_stride:(st0 + stn + bln) * rec_stride])
                s["strips"] = [rec_cursor, stn]
                s["blocks"] = [rec_cursor + stn, bln]
                rec_cursor += stn + bln
            else:
                out_rec.extend(rec_raw[st0 * rec_stride:(st0 + stn) * rec_stride])
                s["strips"] = [rec_cursor, stn]
                rec_cursor += stn
                out_rec.extend(rec_raw[bl0 * rec_stride:(bl0 + bln) * rec_stride])
                s["blocks"] = [rec_cursor, bln]
                rec_cursor += bln
            out_roof.extend(roof_raw[fl0 * roof_stride:(fl0 + fln) * roof_stride])
            s["flats"] = [roof_cursor, fln]
            roof_cursor += fln
            out_secs.append(s)
        out_idx = dict(idx)
        out_idx["sections"] = out_secs
        out_idx["boxes"] = len(boxes) // 24
        (out_dir / "index.json").write_text(json.dumps(out_idx, separators=(",", ":")))
        (out_dir / "records.bin").write_bytes(bytes(out_rec))
        (out_dir / "roofs.bin").write_bytes(bytes(out_roof))
        if (src_dir / "boxes.bin").is_file():
            (out_dir / "boxes.bin").write_bytes(bytes(boxes))
        if (src_dir / "styles.json").is_file():
            shutil.copy2(src_dir / "styles.json", out_dir / "styles.json")

    _write_half(near_dir, near_secs, near_boxes)
    _write_half(far_dir, far_secs, far_boxes)
    return len(near_secs), len(far_secs)


def _write_plain_glb_subset(gltf: dict, blob: bytes, mesh_indices: list[int], out_path: Path) -> None:
    """Write a subset of meshes from a plain GLB (glb_meshes.gd format) preserving exact raw accessor bytes."""
    out_blob = bytearray()
    out_bvs: list[dict] = []
    out_accs: list[dict] = []
    out_meshes: list[dict] = []
    out_nodes: list[dict] = []
    old_bvs = gltf["bufferViews"]
    old_accs = gltf["accessors"]
    type_elems = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4}
    comp_bytes = {5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4}

    def _copy_accessor(acc_i: int) -> int:
        a = dict(old_accs[acc_i])
        bv = old_bvs[a["bufferView"]]
        start = int(bv.get("byteOffset", 0)) + int(a.get("byteOffset", 0))
        nbytes = int(a["count"]) * type_elems[a["type"]] * comp_bytes[int(a["componentType"])]
        raw = blob[start:start + nbytes]
        while len(out_blob) % 4:
            out_blob.append(0)
        bv_idx = len(out_bvs)
        out_bvs.append({"buffer": 0, "byteOffset": len(out_blob), "byteLength": len(raw)})
        out_blob.extend(raw)
        a["bufferView"] = bv_idx
        a.pop("byteOffset", None)
        ac_idx = len(out_accs)
        out_accs.append(a)
        return ac_idx

    for new_m, old_m in enumerate(mesh_indices):
        src_mesh = gltf["meshes"][old_m]
        new_prims = []
        for prim in src_mesh.get("primitives", []):
            p = dict(prim)
            p["attributes"] = {k: _copy_accessor(v) for k, v in prim["attributes"].items()}
            if "indices" in prim:
                p["indices"] = _copy_accessor(prim["indices"])
            new_prims.append(p)
        nm = src_mesh.get("name", f"m_{new_m}")
        out_meshes.append({"name": nm, "primitives": new_prims})
        out_nodes.append({"name": nm, "mesh": new_m})

    while len(out_blob) % 4:
        out_blob.append(0)
    out_gltf = {
        "asset": gltf.get("asset", {"version": "2.0"}),
        "scenes": [{"nodes": list(range(len(out_nodes)))}],
        "nodes": out_nodes,
        "meshes": out_meshes,
        "materials": gltf.get("materials", []),
        "accessors": out_accs,
        "bufferViews": out_bvs,
        "buffers": [{"byteLength": len(out_blob)}],
    }
    head = json.dumps(out_gltf, separators=(",", ":")).encode()
    head += b" " * (-len(head) % 4)
    total = 28 + len(head) + len(out_blob)
    out_path.write_bytes(
        struct.pack("<4sIII4s", b"glTF", 2, total, len(head), b"JSON")
        + head
        + struct.pack("<I4s", len(out_blob), b"BIN\0")
        + bytes(out_blob)
    )


def _split_sm_street(src_dir: Path, near_dir: Path, far_dir: Path, center: tuple[float, float], radius: float) -> tuple[int, int]:
    """Split sm_street (street.glb.bin, street.json, block.json) into near (< radius) and far (>= radius)."""
    glb_raw = (src_dir / "street.glb.bin").read_bytes()
    magic, ver, length, jlen, jtype = struct.unpack_from("<4sIII4s", glb_raw, 0)
    gltf = json.loads(glb_raw[20:20 + jlen])
    bin_len = struct.unpack_from("<I", glb_raw, 20 + jlen)[0]
    blob = glb_raw[28 + jlen:28 + jlen + bin_len]
    accs = gltf["accessors"]

    near_m, far_m = [], []
    for mi, m in enumerate(gltf.get("meshes", [])):
        xmin = zmin = 1e9
        xmax = zmax = -1e9
        for prim in m.get("primitives", []):
            pi = prim.get("attributes", {}).get("POSITION")
            if pi is None:
                continue
            a = accs[pi]
            if "min" in a and "max" in a:
                xmin = min(xmin, float(a["min"][0]))
                xmax = max(xmax, float(a["max"][0]))
                zmin = min(zmin, float(a["min"][2]))
                zmax = max(zmax, float(a["max"][2]))
        d = _dist_box_xz([xmin, 0.0, zmin], [xmax, 0.0, zmax], center) if xmin < 1e8 else 0.0
        (near_m if d < radius else far_m).append(mi)

    near_dir.mkdir(parents=True, exist_ok=True)
    far_dir.mkdir(parents=True, exist_ok=True)
    _write_plain_glb_subset(gltf, blob, near_m, near_dir / "street.glb.bin")
    _write_plain_glb_subset(gltf, blob, far_m, far_dir / "street.glb.bin")

    sj = json.loads((src_dir / "street.json").read_text())
    near_sj, far_sj = dict(sj), dict(sj)
    near_sj["posts"] = [p for p in sj.get("posts", []) if math.hypot(p[0] - center[0], p[1] - center[1]) < radius]
    far_sj["posts"] = [p for p in sj.get("posts", []) if math.hypot(p[0] - center[0], p[1] - center[1]) >= radius]
    near_sj["walls"] = [w for w in sj.get("walls", []) if min(math.hypot(w[0] - center[0], w[1] - center[1]), math.hypot(w[2] - center[0], w[3] - center[1])) < radius]
    far_sj["walls"] = [w for w in sj.get("walls", []) if min(math.hypot(w[0] - center[0], w[1] - center[1]), math.hypot(w[2] - center[0], w[3] - center[1])) >= radius]
    near_sj["lamps"] = [l for l in sj.get("lamps", []) if math.hypot(l[0] - center[0], l[2] - center[1]) < radius]
    far_sj["lamps"] = [l for l in sj.get("lamps", []) if math.hypot(l[0] - center[0], l[2] - center[1]) >= radius]
    (near_dir / "street.json").write_text(json.dumps(near_sj, separators=(",", ":")))
    (far_dir / "street.json").write_text(json.dumps(far_sj, separators=(",", ":")))

    if (src_dir / "block.json").is_file():
        sb = json.loads((src_dir / "block.json").read_text())
        near_sb, far_sb = {}, {}
        near_sb["cars"] = [c for c in sb.get("cars", []) if math.hypot(c["at"][0] - center[0], c["at"][1] - center[1]) < radius]
        far_sb["cars"] = [c for c in sb.get("cars", []) if math.hypot(c["at"][0] - center[0], c["at"][1] - center[1]) >= radius]
        near_sb["signals"] = [s for s in sb.get("signals", []) if math.hypot(s["at"][0] - center[0], s["at"][1] - center[1]) < radius]
        far_sb["signals"] = [s for s in sb.get("signals", []) if math.hypot(s["at"][0] - center[0], s["at"][1] - center[1]) >= radius]
        near_sb["walls"] = [w for w in sb.get("walls", []) if min(math.hypot(w[0] - center[0], w[1] - center[1]), math.hypot(w[2] - center[0], w[3] - center[1])) < radius]
        far_sb["walls"] = [w for w in sb.get("walls", []) if min(math.hypot(w[0] - center[0], w[1] - center[1]), math.hypot(w[2] - center[0], w[3] - center[1])) >= radius]
        (near_dir / "block.json").write_text(json.dumps(near_sb, separators=(",", ":")))
        (far_dir / "block.json").write_text(json.dumps(far_sb, separators=(",", ":")))
    return len(near_m), len(far_m)


def _split_everyday_sounds(src_dir: Path, dst_dir: Path, clips_dir: Path) -> int:
    """Keep sounds.json in dst_dir and slice sounds.bin into per-clip QOA files in clips_dir for Bank.open_later()."""
    dst_dir.mkdir(parents=True, exist_ok=True)
    idx_path = src_dir / "sounds.json"
    bin_path = src_dir / "sounds.bin"
    if not idx_path.is_file() or not bin_path.is_file():
        for f in src_dir.iterdir():
            if f.is_file():
                shutil.copy2(f, dst_dir / f.name)
        return 0
    shutil.copy2(idx_path, dst_dir / "sounds.json")
    meta = json.loads(idx_path.read_text())
    raw = bin_path.read_bytes()
    clips_dir.mkdir(parents=True, exist_ok=True)
    count = 0
    for name, rows in meta.get("clips", {}).items():
        for i, row in enumerate(rows):
            at = int(row["at"])
            n = int(row["bytes"])
            (clips_dir / f"{name}_{i}.bin").write_bytes(raw[at:at + n])
            count += 1
    return count


def _pack_runtime_textures(dst: Path, targets: list[Path], texture_format: str, zstd_args: list[str], mipmaps: bool = True) -> None:
    """Pack loose/parcel runtime textures into BC7 ATEX when --texture-format is bptc (no S3TC)."""
    if texture_format != "bptc" or not targets:
        return
    opts = ["--pad4", "--bptc"]
    if not mipmaps:
        opts.append("--no-mipmaps")
    out = run(
        os.environ["GODOT"], "--headless", "--script", (dst / "addons/anka_world/pictures_pack.gd").resolve(),
        "--", *opts, *zstd_args, *[p.resolve() for p in targets],
    ).strip()
    if out:
        print(out.splitlines()[-1])


def stage_profiles(src: Path, dst: Path, parts: Path) -> None:
    """Bootstrap lane overlaps and the catalogue. Keep surveys and optional imagery off the boot path."""
    manifest = json.loads((src / "data/journey.json").read_text())
    if "connections" in manifest:
        route = Path(manifest["connections"].removeprefix("res://"))
        registration = Path(json.loads((src/route).read_text())["registration"].removeprefix("res://"))
        for relative in (route, registration):
            (dst/relative).parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(src/relative, dst/relative)
    for spec in manifest["scenes"].values():
        if "profile" not in spec:
            continue
        relative = Path(spec["stretches"].removeprefix("res://"))
        local, remote = dst / relative, parts / relative
        local.mkdir(parents=True, exist_ok=True)
        remote.mkdir(parents=True, exist_ok=True)
        catalogue = src / relative / "index.json"
        index = json.loads(catalogue.read_text())
        shutil.copy2(catalogue, local)
        appearance = Path(spec["profile"].removeprefix("res://"))
        shutil.copy2(src / appearance, dst / appearance)
        for entry, field, prefix, folder in [(index, "links", "links_", local)] + [
            (row, key, "" if key == "file" else key + "_", remote)
            for row in index["segments"] for key in ("file", "land", "photo")
            if key != "photo" or key in row
        ]:
            name = entry[field]
            if Path(name).name != name:
                raise ValueError(f"Bad profile filename {name}")
            packet = src / relative / name
            if packet.stat().st_size != entry[prefix+"bytes"] or hashlib.sha256(packet.read_bytes()).hexdigest() != entry[prefix+"sha256"]:
                raise ValueError(f"Stale profile packet {name}")
            shutil.copy2(packet, folder)


def stage_game(
    src: Path,
    dst: Path,
    parts: Path,
    include_car: bool,
    scans_dir: Path | None = None,
    ground_format: str = "s3tc",
    stretches_dir: Path | None = None,
    cache_dir: Path | None = None,
    only_stretches: list[str] | None = None,
    brotli: bool = True,
    texture_format: str = "bptc",
) -> None:
    resolved_stretches = resolve_stretches(src, stretches_dir, only_stretches)
    scan_source = required_parts(src, scans_dir, resolved_stretches) if include_car else scans_dir
    if dst.exists():
        shutil.rmtree(dst)
    if parts.exists():
        shutil.rmtree(parts)
    dst.mkdir(parents=True)
    parts.mkdir(parents=True)

    # Copy only what the story scene needs — stretches, café crowd/plants, distant SM sections, and Big Sur scans go into parts/.
    keep_top = [
        "project.godot",
        "compass.svg",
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
    # Defer ALL of Bubuey's data (room.glb, yard.glb, room_light/, ground/mural/wall/tiles, place/room/yard/menu.json)
    # into parts/data/story/sm_bubueys/room_light.pck (no .import files) so index.pck holds zero Bubuey's assets or .ctex.
    zstd_bin = shutil.which("zstd")
    zstd_args = ["--zstd", zstd_bin] if zstd_bin else []
    parcel_script = ENGINE / "tools/play/parcel.gd"
    bdir = dst / "data/story/sm_bubueys"
    if (bdir / "room_light").is_dir():
        bstage = dst.parent / "_bubueys_baked_stage"
        shutil.rmtree(bstage, ignore_errors=True)
        shutil.copytree(bdir, bstage, ignore=shutil.ignore_patterns("*.import", "*.uid", ".DS_Store"))
        shutil.rmtree(bdir)
        # Keep room_light/ baked lightmaps RAW; pack >=1 MB ground/mural/wall into BC7 when requested.
        if texture_format == "bptc":
            bub_imgs = [p for p in sorted(bstage.iterdir()) if p.is_file() and p.suffix.lower() in (".jpg", ".jpeg", ".png") and p.name not in BAKED_LIGHTMAPS]
            bub_big = [p for p in bub_imgs if (dims := _image_dims(p)) and dims[0] * dims[1] * 4 >= 1048576]
            _pack_runtime_textures(dst, bub_big, texture_format, zstd_args, mipmaps=True)
        out_pck = parts / "data/story/sm_bubueys/room_light.pck"
        out_pck.parent.mkdir(parents=True, exist_ok=True)
        print(run(os.environ["GODOT"], "--headless", "--script", parcel_script, "--", bstage.resolve(), "res://data/story/sm_bubueys", out_pck.resolve()).strip().splitlines()[-1])
        shutil.rmtree(bstage, ignore_errors=True)

    # Defer data/story/sm_plants (starts >=72 m outside sm_dewey's 75 m block) into parts/data/story/sm_plants.pck,
    # fetched right after the curtain lifts at priority 0 and dropped via Later.drop_pack() once parsed.
    pdir = dst / "data/story/sm_plants"
    if pdir.is_dir():
        pstage = dst.parent / "_sm_plants_stage"
        shutil.rmtree(pstage, ignore_errors=True)
        shutil.copytree(pdir, pstage, ignore=shutil.ignore_patterns("*.import", "*.uid", ".DS_Store"))
        shutil.rmtree(pdir)
        out_pck = parts / "data/story/sm_plants.pck"
        out_pck.parent.mkdir(parents=True, exist_ok=True)
        print(run(os.environ["GODOT"], "--headless", "--script", parcel_script, "--", pstage.resolve(), "res://data/story/sm_plants", out_pck.resolve()).strip().splitlines()[-1])
        shutil.rmtree(pstage, ignore_errors=True)

    # Split data/story/sm_houses and data/story/sm_street at DEWEY_MID (200 m): near stays in index.pck,
    # far goes to parts/data/story/sm_{houses,street}_mid.pck (leaving sm_homes and ways[""] untouched).
    hs_dir = dst / "data/story/sm_houses"
    if (hs_dir / "index.json").is_file():
        hs_src = dst.parent / "_sm_houses_orig"
        hs_far = dst.parent / "_sm_houses_mid_stage"
        shutil.rmtree(hs_src, ignore_errors=True)
        shutil.rmtree(hs_far, ignore_errors=True)
        shutil.move(str(hs_dir), str(hs_src))
        near_n, far_n = _split_sm_houses(hs_src, hs_dir, hs_far, DEWEY_AT, DEWEY_MID)
        shutil.rmtree(hs_src, ignore_errors=True)
        if far_n > 0:
            out_pck = parts / "data/story/sm_houses_mid.pck"
            out_pck.parent.mkdir(parents=True, exist_ok=True)
            print(run(os.environ["GODOT"], "--headless", "--script", parcel_script, "--", hs_far.resolve(), "res://data/story/sm_houses_mid", out_pck.resolve()).strip().splitlines()[-1])
        shutil.rmtree(hs_far, ignore_errors=True)
        print(f"Santa Monica houses split at {DEWEY_MID:.0f} m: {near_n} near, {far_n} in sm_houses_mid.pck")

    st_dir = dst / "data/story/sm_street"
    if (st_dir / "street.glb.bin").is_file() and (st_dir / "street.json").is_file():
        st_src = dst.parent / "_sm_street_orig"
        st_far = dst.parent / "_sm_street_mid_stage"
        shutil.rmtree(st_src, ignore_errors=True)
        shutil.rmtree(st_far, ignore_errors=True)
        shutil.move(str(st_dir), str(st_src))
        near_m, far_m = _split_sm_street(st_src, st_dir, st_far, DEWEY_AT, DEWEY_MID)
        shutil.rmtree(st_src, ignore_errors=True)
        if far_m > 0:
            out_pck = parts / "data/story/sm_street_mid.pck"
            out_pck.parent.mkdir(parents=True, exist_ok=True)
            print(run(os.environ["GODOT"], "--headless", "--script", parcel_script, "--", st_far.resolve(), "res://data/story/sm_street_mid", out_pck.resolve()).strip().splitlines()[-1])
        shutil.rmtree(st_far, ignore_errors=True)
        print(f"Santa Monica street split at {DEWEY_MID:.0f} m: {near_m} near meshes, {far_m} in sm_street_mid.pck")
        ways_path = dst / "data/story/sm_streets/ways.json"
        if ways_path.is_file():
            ways_data = json.loads(ways_path.read_text())
            if "" in ways_data and "_mid" not in ways_data:
                far_pts = [p for p in ways_data[""] if math.hypot(p[0] - DEWEY_AT[0], p[1] - DEWEY_AT[1]) >= DEWEY_MID - 20.0]
                if far_pts:
                    ways_data["_mid"] = far_pts
                    ways_path.write_text(json.dumps(ways_data, separators=(",", ":")))

    sm_dir = dst / "data/story/sm"
    if (sm_dir / "town.json").is_file():
        unused_buildings = sm_dir / "buildings.json"
        if unused_buildings.is_file():
            unused_buildings.unlink()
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
        # Each of them takes the colours of its ground and its gardens along, so that the first download has those round Dewey Street only.
        sys.path.insert(0, str(ENGINE))
        from tools.streets.carry import carry
        print("... and what they carry themselves:", carry(sm_dir, sm_parts, dst / "data/story/sm_streets"))

    stage_profiles(src, dst, parts)
    for f in ("journey.json", "services.json", "road.json", "place.json", "words.json", "traveller.json"):
        s = src / "data" / f
        if s.exists():
            shutil.copy2(s, dst / "data" / f)

    # Private people, for whoever has their packs (CAST.md): a page with them is the owner's own and may not be published.
    n_cast = cast.stage(src, dst, parts, lambda folder, name, out: run(os.environ["GODOT"], "--headless", "--script", parcel_script, "--", folder.resolve(), name, out.resolve()))
    if n_cast:
        print(f"PRIVATE page: {n_cast} parcels of WANDERLUST_CAST in parts/data/cast")

    # Split everyday sound bank into per-clip QOA files in parts/assets/sounds/everyday/clips/ (Bank.open_later),
    # keeping only sounds.json in index.pck so sounds.bin (7.1 MB) never lives in MEMFS.
    n_clips = _split_everyday_sounds(src / "assets/sounds/everyday", dst / "assets/sounds/everyday", parts / "assets/sounds/everyday/clips")
    if n_clips:
        print(f"Everyday sound clips split to parts/: {n_clips}")

    # Keep the default traveller (pf) in the first download; defer unchosen traveller (pm) to parts/assets/people/players/pm.pck.
    pf_src = src / "assets/people/players/pf"
    if pf_src.is_dir():
        shutil.copytree(pf_src, dst / "assets/people/players/pf", ignore=shutil.ignore_patterns("*.import", "*.uid", ".DS_Store"))
    else:
        shutil.copytree(src / "assets/people/players", dst / "assets/people/players", ignore=shutil.ignore_patterns("*.import", "*.uid", ".DS_Store"))
    pm_src = src / "assets/people/players/pm"
    if pm_src.is_dir():
        pm_stage = dst.parent / "_player_pm_stage"
        shutil.rmtree(pm_stage, ignore_errors=True)
        shutil.copytree(pm_src, pm_stage, ignore=shutil.ignore_patterns("*.import", "*.uid", ".DS_Store"))
        if texture_format == "bptc":
            _pack_runtime_textures(dst, [pm_stage], texture_format, zstd_args, mipmaps=True)
        out_pck = parts / "assets/people/players/pm.pck"
        out_pck.parent.mkdir(parents=True, exist_ok=True)
        print(run(os.environ["GODOT"], "--headless", "--script", parcel_script, "--", pm_stage.resolve(), "res://assets/people/players/pm", out_pck.resolve()).strip().splitlines()[-1])
        shutil.rmtree(pm_stage, ignore_errors=True)

    # Parcel Bubuey's scans, plants, guests, and the café crowd into parts/ (3.7 km from start).

    # Stage all resolved Highway 1 stretches into parts/data/stretches/ via content-hashed cache (hard-linked, zero re-pack on cache hit).
    manifest = {}
    stretch_cache = (cache_dir.expanduser().resolve() if cache_dir is not None else (dst.parent / "stretch_cache"))
    stats_rows = []
    for idx, (row, sdir) in enumerate(resolved_stretches):
        sid = row["id"]
        is_last = (idx == len(resolved_stretches) - 1)
        cdir, meta = pack_stretch_cached(row, sdir, stretch_cache, ground_format, is_last, brotli=brotli)
        pdir = parts / "data/stretches" / sid
        for f in sorted(cdir.rglob("*")):
            if not f.is_file() or f.name == "_meta.json":
                continue
            rel = f.relative_to(cdir)
            _link_or_copy(f, pdir / rel)
        alive, alive_wire = stage_alive(src, sid, sdir, pdir, brotli)
        manifest[sid] = meta["core_files"] + alive
        stats_rows.append(dict(meta, alive_wire=alive_wire, wire_bytes=meta["wire_bytes"] + alive_wire))
    if manifest:
        (dst / "data/stretches").mkdir(parents=True, exist_ok=True)
        (dst / "data/stretches/manifest.json").write_text(json.dumps(manifest, indent=1) + "\n")
        tot_raw = sum(r["raw_bytes"] for r in stats_rows)
        tot_wire = sum(r["wire_bytes"] for r in stats_rows)
        print(f"Big Sur stretches staged to parts/ ({ground_format}, {len(stats_rows)} stretches):")
        print("  stretch           rawMB  wireMB (core  glbs | ground  land | alive)  glbs(drop)  cache")
        for r in stats_rows:
            m = lambda b: f"{b / 1048576:6.1f}"
            print(f"  {r['id']:15s} {m(r['raw_bytes'])} {m(r['wire_bytes'])} ({m(r['core_wire'])} {m(r['glb_wire'])} | {m(r['ground_wire'])} {m(r['land_wire'])} | {m(r['alive_wire'])})  {r['glb_kept']:4d}({r['glb_dropped']:3d})   {'hit' if r['cached'] else 'new'}")
        print(f"  {'TOTAL':15s} {tot_raw / 1048576:6.1f} {tot_wire / 1048576:6.1f} (avg {tot_wire / len(stats_rows) / 1048576:.1f} MB/stretch)")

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

    # Keep only parked cars visible around Dewey Street (sm_dewey/block.json) in the first download;
    # defer far-only parked car light copies (>=550 m away) into parts/assets/cars/sm_parked.pck.
    dewey_block = src / "data/story/sm_dewey/block.json"
    dewey_parked = {"model_y"}
    if dewey_block.is_file():
        dewey_parked.update(c["car"] for c in json.loads(dewey_block.read_text()).get("cars", []))
    else:
        dewey_parked.update(PARKED)
    far_parked_stage = dst.parent / "_sm_parked_stage"
    shutil.rmtree(far_parked_stage, ignore_errors=True)
    far_parked_names: list[str] = []
    for far in sorted((src / "assets/cars").glob("*/far.glb.bin")):
        cname = far.parent.name
        if cname not in PARKED:
            continue
        if cname in dewey_parked:
            to = dst / "assets/cars" / cname
            to.mkdir(parents=True, exist_ok=True)
            for one in (far, far.with_name("plain.glb.bin"), far.with_name("sheet.json")):
                if one.is_file():
                    shutil.copy2(one, to / one.name)
        else:
            to = far_parked_stage / cname
            to.mkdir(parents=True, exist_ok=True)
            for one in (far, far.with_name("plain.glb.bin"), far.with_name("sheet.json")):
                if one.is_file():
                    shutil.copy2(one, to / one.name)
            far_parked_names.append(cname)
    if far_parked_names:
        (far_parked_stage / "ready").write_text("ok\n")
        out_pck = parts / "assets/cars/sm_parked.pck"
        out_pck.parent.mkdir(parents=True, exist_ok=True)
        print(run(os.environ["GODOT"], "--headless", "--script", parcel_script, "--", far_parked_stage.resolve(), "res://assets/cars/sm_parked", out_pck.resolve()).strip().splitlines()[-1])
        shutil.rmtree(far_parked_stage, ignore_errors=True)
        print(f"Far parked car light copies moved to sm_parked.pck: {', '.join(far_parked_names)}")

    # A city further on travels as parcels of its own: `parcels` of its scene in journey.json. Raw files, without Godot's word beside them.
    parcelled = set()
    for scene in json.loads((src / "data/journey.json").read_text())["scenes"].values():
        # `on_the_way` is packed the same, but nobody waits for it: the place itself asks for it when one comes near.
        for at in [*scene.get("parcels", []), *scene.get("on_the_way", [])]:
            # Two scenes may share one, as Highway 1 and Fort Point share their plants.
            if at in parcelled:
                continue
            parcelled.add(at)
            rel = at.removeprefix("res://")
            if not (src / rel).is_dir():
                sys.exit(f"Missing parcel of a scene: {rel}")
            # The light copy of a car that also stands near the start stays in the first download; the rest comes with the parcel.
            car = rel.startswith("assets/cars/")
            if not (car and Path(rel).name in dewey_parked):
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
                if rel == "assets/plants/southern_coast":
                    halved = ["--resize", "far.bin:768:1408", "--resize", "far_n.bin:768:1408"]
                print(run(os.environ["GODOT"], "--headless", "--script", dst / "addons/anka_world/pictures_pack.gd", "--", "--pad4", *halved, *zstd_args, *[p.resolve() for p in raw]).strip().splitlines()[-1])
            if texture_format == "bptc":
                # Baked lightmaps (sf_golden_gate/lobby_light & upper_light) stay RAW; pack sf_bush plants & scans.
                if rel in ("assets/story/sf_bush/plants", "assets/story/sf_bush/scans"):
                    _pack_runtime_textures(dst, [stage], texture_format, zstd_args, mipmaps=True)
            out_pck = parts / (rel + ".pck")
            out_pck.parent.mkdir(parents=True, exist_ok=True)
            print(run(os.environ["GODOT"], "--headless", "--script", parcel_script, "--", stage.resolve(), at, out_pck.resolve()).strip().splitlines()[-1])
            shutil.rmtree(stage)

    # Build deferred parcels (café crowd, café plants, and Big Sur road scans) into parts/.
    if (src / "assets/people/lookout").is_dir():
        out_pck = parts / "assets/people/lookout.pck"
        out_pck.parent.mkdir(parents=True, exist_ok=True)
        if texture_format == "bptc":
            lstage = dst.parent / "_lookout_stage"
            shutil.rmtree(lstage, ignore_errors=True)
            shutil.copytree(src / "assets/people/lookout", lstage, ignore=shutil.ignore_patterns("*.import", "*.uid", ".DS_Store"))
            _pack_runtime_textures(dst, [lstage], texture_format, zstd_args, mipmaps=True)
            print(run(os.environ["GODOT"], "--headless", "--script", parcel_script, "--", lstage.resolve(), "res://assets/people/lookout", out_pck.resolve()).strip().splitlines()[-1])
            shutil.rmtree(lstage, ignore_errors=True)
        else:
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
            if kind == "scans" or texture_format == "bptc":
                # Strip editor .import/.uid files so Scanned/Pictures load cleanly without missing .ctex errors.
                clean_stage = dst.parent / f"_bubueys_{kind}_stage"
                shutil.rmtree(clean_stage, ignore_errors=True)
                shutil.copytree(at, clean_stage, ignore=shutil.ignore_patterns("*.import", "*.uid", ".DS_Store"))
                _pack_runtime_textures(dst, [clean_stage], texture_format, zstd_args, mipmaps=True)
                print(run(os.environ["GODOT"], "--headless", "--script", parcel_script, "--", clean_stage.resolve(), f"res://assets/story/sm_bubueys/{kind}", out_pck.resolve()).strip().splitlines()[-1])
                shutil.rmtree(clean_stage, ignore_errors=True)
            else:
                print(run(os.environ["GODOT"], "--headless", "--script", parcel_script, "--", at.resolve(), f"res://assets/story/sm_bubueys/{kind}", out_pck.resolve()).strip().splitlines()[-1])
    if texture_format == "bptc":
        first_runtime = [p for p in (dst / "data/story/sm_dewey/plants", dst / "assets/cars/model_y/scans", dst / "assets/people/players") if p.is_dir()]
        _pack_runtime_textures(dst, first_runtime, texture_format, zstd_args, mipmaps=True)
        _compress_imports(dst, texture_format)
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


# Fetched only when the game has begun and tells its state, so that it cannot hold up the start.
LAYER = """<script type="module">
const begun = setInterval(() => {
  if (!window.storyState) return
  clearInterval(begun)
  import('./web/layer.js').catch((error) => console.warn('No screen in the car:', error))
}, 500)
</script>
"""


# The opening film is over the loading page from the first moment.
FILM = '<script src="web/film/film.js"></script>\n'


def add_layer(page: Path) -> None:
    """Lays the opening film, the car's screen and the trip guide (web/) into a page, and the words that they say."""
    bixby = HERE.parent
    shutil.copytree(bixby / "web", page / "web", ignore=shutil.ignore_patterns("make", "README.md", ".*"), dirs_exist_ok=True)
    shutil.copy2(bixby / "sources/words/words.json", page / "words.json")
    index = page / "index.html"
    text = index.read_text()
    if text.count("</body>") != 1:
        raise SystemExit("index.html has no end of its body to put the layer before")
    if LAYER not in text:
        text = text.replace("</body>", LAYER + "</body>")
    if FILM not in text:
        first = '<script src="ahead.js"></script>'
        if text.count(first) != 1:
            raise SystemExit("index.html has no first script to put the film before")
        text = text.replace(first, FILM + first)
    index.write_text(text)


def export_web(game: Path, page: Path, parts_stage: Path, template: Path, programs: Path | None = None, no_programs: bool = False, brotli: bool = True) -> None:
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
    script.write_text(text)
    run("node", ENGINE / "tools/play/web/heap.mjs", script)

    for fname in ("ahead.js", "horizon.js", "renderer.js", "courier.js", "steady.js", "shelf.js"):
        shutil.copy2(ENGINE / "tools/play/web" / fname, page / fname)
    default_programs = HERE / "story_programs.json.xz"
    src_programs = programs or (default_programs if default_programs.is_file() else None)
    if no_programs or src_programs is None:
        (page / "programs.json").write_text("[]\n")
    elif src_programs.suffix == ".xz":
        (page / "programs.json").write_bytes(lzma.decompress(src_programs.read_bytes()))
    else:
        shutil.copy2(src_programs, page / "programs.json")

    add_layer(page)
    private = cast.in_page(page)
    if cast.folder() is None and private:
        sys.exit("Private people are in a page that was to have none (CAST.md): " + ", ".join(private[:8]))
    if private:
        (page / "PRIVATE.txt").write_text("This page holds private people (places/bixby/CAST.md). It is for its owner alone: do not publish it.\n")

    if brotli:
        print(run("node", ENGINE / "tools/play/web/pack.mjs", page).strip())
    else:
        (page / "pieces.js").write_text("window.atumPieces = {}\n")
        worklet = page / "index.audio.worklet.js"
        if worklet.is_file():
            bridge = (ENGINE / "tools/play/web/bridge.js").read_text()
            own = worklet.read_text()
            if not own.startswith(bridge):
                worklet.write_text(bridge + own)
        print("Skipped Brotli pack (--no-pack; local test page only)")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--template", type=Path, help="Web export template zip (required unless --pack-stretch is used)")
    parser.add_argument("--no-car", action="store_true", help="Exclude player car for room-only first proof")
    parser.add_argument("--programs", type=Path, help="Pre-recorded programs.json (.json or .json.xz)")
    parser.add_argument("--no-programs", action="store_true", help="Write an empty programs.json (for fresh recording)")
    parser.add_argument("--scans", type=Path, help="Folder of Poly Haven scans for Big Sur road scans")
    parser.add_argument("--stretches", type=Path, help="Folder of Highway 1 stretches (default: game/data/stretches, then ~/wanderlust/...)")
    parser.add_argument("--cache", type=Path, help="Persistent hash cache for packed stretches (default: OUT/stretch_cache)")
    parser.add_argument("--only-stretches", type=str, help="Comma-separated subset of stretch IDs to include")
    parser.add_argument("--pack-stretch", type=str, help="Pack one stretch into --cache (S3TC + Brotli) and exit")
    parser.add_argument("--no-pack", action="store_true", help="Skip Brotli .br compression (local profiling only, halves scratch disk)")
    parser.add_argument("--ground-format", choices=("s3tc", "bptc", "raw"), default="s3tc", help="GPU texture packing for Big Sur ground/floor (default: s3tc)")
    parser.add_argument("--texture-format", choices=("raw", "bptc"), default="bptc", help="GPU compression for >=1 MB non-lightmap story textures (default: bptc; raw to disable; no S3TC)")
    args = parser.parse_args()

    if "GODOT" not in os.environ:
        sys.exit("GODOT is not set. Source ~/Wanderlust-native/tools/build-1480c48.env first.")

    out = args.out.expanduser().resolve()
    cache_dir = args.cache.expanduser().resolve() if args.cache else (out / "stretch_cache")

    if args.pack_stretch:
        all_resolved = resolve_stretches(BIXBY_GAME, args.stretches)
        match = [(i, row, sdir) for i, (row, sdir) in enumerate(all_resolved) if row["id"] == args.pack_stretch]
        if not match:
            sys.exit(f"Stretch not found in resolved road.json list: {args.pack_stretch}")
        idx, row, sdir = match[0]
        is_last = (idx == len(all_resolved) - 1)
        _, meta = pack_stretch_cached(row, sdir, cache_dir, args.ground_format, is_last, brotli=not args.no_pack)
        m = lambda b: f"{b / 1048576:.1f}"
        print(f"STRETCH {meta['id']}: raw={m(meta['raw_bytes'])}MB wire={m(meta['wire_bytes'])}MB (core={m(meta['core_wire'])}MB glbs={m(meta['glb_wire'])}MB | ground={m(meta['ground_wire'])}MB land={m(meta['land_wire'])}MB) glbs={meta['glb_kept']} dropped={meta['glb_dropped']} cache={'hit' if meta['cached'] else 'new'}")
        return

    if args.template is None or not args.template.is_file():
        sys.exit(f"Missing web export template: {args.template}")

    only = [s.strip() for s in args.only_stretches.split(",") if s.strip()] if args.only_stretches else None
    game = out / "game"
    parts_stage = out / "_parts_stage"
    page = out / "page"
    stage_game(
        BIXBY_GAME,
        game,
        parts_stage,
        include_car=not args.no_car,
        scans_dir=args.scans,
        ground_format=args.ground_format,
        stretches_dir=args.stretches,
        cache_dir=cache_dir,
        only_stretches=only,
        brotli=not args.no_pack,
        texture_format=args.texture_format,
    )
    export_web(game, page, parts_stage, args.template, programs=args.programs, no_programs=args.no_programs, brotli=not args.no_pack)


if __name__ == "__main__":
    main()
