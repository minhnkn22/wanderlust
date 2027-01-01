"""Somebody seen from an arm's length, for addons/anka_world/people/performer.gd: a head that blinks, looks and speaks, hair as single strips, and clothes.

It reads shapes in the form that the studio's own recorder writes ("NVC1": heads, brows, hair and outfits on one skeleton), and writes what a
browser can take in: fewer hairs, the shapes of the face as a small picture, everything stretched over the joints of the recording that will move it, so that
the recorded turns fit without any reckoning in the game.

    from performer import Rig, person, clothes, motion

Whose head it is, is nobody's business here. Nothing in this file names, describes or contains one. A head of somebody who has not agreed to be published
must lie outside a public repository, and so must what this writes of it.

A file is "ATP1", the length of a header of JSON, the length of the whole, the header, and plain numbers packed with zstd. All points look along -Z, metres,
feet at the origin. CUSTOM0 holds four bones with their shares as people/standing.gdshader reads them: 12.75 is three quarters of bone 12.
"""
import json
import struct
import zlib
from pathlib import Path

import numpy as np

SIDES = {"L": "Left", "R": "Right"}
# Rocketbox's names and the humanoid ones, in the order that every file here counts bones in.
BONES = {"Pelvis": "Hips", "Spine": "Spine", "Spine1": "Chest", "Spine2": "UpperChest", "Neck": "Neck", "Head": "Head"}
for _s, _side in SIDES.items():
    BONES |= {f"{_s} Clavicle": _side + "Shoulder", f"{_s} UpperArm": _side + "UpperArm", f"{_s} Forearm": _side + "LowerArm", f"{_s} Hand": _side + "Hand",
              f"{_s} Thigh": _side + "UpperLeg", f"{_s} Calf": _side + "LowerLeg", f"{_s} Foot": _side + "Foot", f"{_s} Toe0": _side + "Toes"}
    for _f, _finger in enumerate(("Thumb", "Index", "Middle", "Ring", "Little")):
        for _j, _part in enumerate(("Metacarpal", "Proximal", "Distal") if _f == 0 else ("Proximal", "Intermediate", "Distal")):
            BONES[f"{_s} Finger{_f}{_j or ''}"] = _side + _finger + _part
NAMES = list(BONES.values())
# Which bone each hangs on.
PARENT = {"Spine": "Hips", "Chest": "Spine", "UpperChest": "Chest", "Neck": "UpperChest", "Head": "Neck"}
for _side in SIDES.values():
    PARENT |= {_side + "Shoulder": "UpperChest", _side + "UpperArm": _side + "Shoulder", _side + "LowerArm": _side + "UpperArm", _side + "Hand": _side + "LowerArm",
               _side + "UpperLeg": "Hips", _side + "LowerLeg": _side + "UpperLeg", _side + "Foot": _side + "LowerLeg", _side + "Toes": _side + "Foot"}
    for _f in ("Thumb", "Index", "Middle", "Ring", "Little"):
        _p = [f"{_side}{_f}{k}" for k in (("Metacarpal", "Proximal", "Distal") if _f == "Thumb" else ("Proximal", "Intermediate", "Distal"))]
        PARENT |= {_p[0]: _side + "Hand", _p[1]: _p[0], _p[2]: _p[1]}
TURN = np.array([-1.0, 1.0, -1.0])
# Faces that a head of hair may have from near, and the shares of them that are left farther off. A browser draws every one of them twice where samples soften edges.
HAIRS = 34000
TAU = 2 * np.pi


def step(x, a, b):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def unpacked(raw, size):
    try:
        from compression import zstd
        return zstd.decompress(raw)
    except ImportError:
        import zstandard
        return zstandard.ZstdDecompressor().decompress(raw, max_output_size=size)


def squeezed(blob):
    try:
        from compression import zstd as z
        return z.compress(blob, options={z.CompressionParameter.compression_level: 19, z.CompressionParameter.window_log: 24})
    except ImportError:
        import zstandard
        return zstandard.ZstdCompressor(compression_params=zstandard.ZstdCompressionParameters.from_level(19, window_log=24)).compress(blob)


def read(path):
    """(header, arrays) of an NVC1 file. Faces keep the engine's own order, clockwise."""
    raw = Path(path).read_bytes()
    magic, n, size = struct.unpack_from("<4sII", raw)
    assert magic == b"NVC1", path
    facts = json.loads(raw[12 : 12 + n])
    blob = unpacked(raw[12 + n :], size) if facts.get("packed") == "zstd" else zlib.decompress(raw[12 + n :])
    wide = dict(at=3, normal=3, tangent=4, uv=2, uv2=2, color=4, bones=4, weights=4)
    out = {}
    for k, (a, size) in facts["parts"].items():
        kind = "<i4" if k in ("bones", "index") or k.startswith("lod") else "<f4"
        v = np.frombuffer(blob, kind, size // 4, a).reshape(-1, wide.get(k, 3))
        out[k] = v.astype(int) if kind == "<i4" else v.astype(float)
    return facts, out


class Rig:
    """Where the joints of somebody lie at rest. `was` is the skeleton that heads and clothes were cut for, `to` the one whose recorded turns move them."""

    def __init__(self, was, to=None, tall=1.0):
        # {bone: point}, both looking along -Z.
        self.was = {k: np.array(v, float) for k, v in was.items()}
        self.to = {k: np.array(v, float) for k, v in (to or was).items()}
        for k in NAMES:
            # A joint that nobody measured goes where the one above it went.
            if k not in self.to and k in self.was: self.to[k] = self.to[PARENT[k]] + self.was[k] - self.was[PARENT[k]]
        self.grown = {k: self._grown(k) for k in self.was}

    def _grown(self, k):
        """A limb gets as long as it has to be and keeps its girth. Hands, feet and head keep their size."""
        ends = {"UpperArm": "LowerArm", "LowerArm": "Hand", "UpperLeg": "LowerLeg", "LowerLeg": "Foot"}
        side = "Left" if k.startswith("Left") else "Right"
        end = ends.get(k.removeprefix(side)) if k.startswith(("Left", "Right")) else None
        if not end: return np.eye(3)
        a, b = self.was[side + end] - self.was[k], self.to[side + end] - self.to[k]
        turn = between(unit(a), unit(b))
        d = unit(a)
        return turn @ (np.eye(3) + np.outer(d, d) * (np.linalg.norm(b) / np.linalg.norm(a) - 1))

    def moved(self, p, names, bones, weights, turn=False):
        out = np.zeros_like(p)
        for i, name in enumerate(names):
            w = np.where(bones == i, weights, 0).sum(1)
            on = w > 0
            if not on.any(): continue
            # Eyes go with the head.
            k = name if name in self.was else "Head"
            g = self.grown[k]
            q = p[on] @ (np.linalg.inv(g)) if turn else (p[on] - self.was[k]) @ g.T + self.to[k]
            out[on] += q * w[on, None]
        return unit(out) if turn else out


def between(a, b):
    """The least turn from one direction to another."""
    v, c = np.cross(a, b), a @ b
    x = np.array([[0, -v[2], v[1]], [v[2], 0, -v[0]], [-v[1], v[0], 0]])
    return np.eye(3) + x + x @ x / (1 + c)


def fine(v, by):
    return np.round(np.asarray(v, float) / by) * by


def four(names, bones, weights):
    """Bones and shares in one number each, the largest first."""
    to = np.array([NAMES.index(n if n in NAMES else "Head") for n in names])
    order = np.argsort(-weights, 1)[:, :4]
    b, w = to[np.take_along_axis(bones, order, 1)], np.take_along_axis(weights, order, 1)
    w = w / w.sum(1, keepdims=True)
    # A share of one would read as the next bone.
    return np.where(w > 0.004, b + np.clip(np.round(w * 255) / 256, 0, 0.99609375), 0).astype("<f4")


def save(path, facts, parts):
    blob, where = b"", {}
    for k, v in parts.items():
        v = np.ascontiguousarray(v).tobytes()
        where[k] = [len(blob), len(v)]
        blob += v
    head = json.dumps(dict(facts, parts=where), separators=(",", ":")).encode()
    Path(path).write_bytes(struct.pack("<4sII", b"ATP1", len(head), len(blob)) + head + squeezed(blob))
    return Path(path).stat().st_size


def plain(a, rig, names, at=None):
    """The arrays of a mesh as the engine takes them, looking along -Z on the joints of the recording."""
    p = (a["at"] if at is None else at) * TURN
    move = lambda v, turn=False: rig.moved(v, names, a["bones"], a["weights"], turn)
    t = np.c_[move(a["tangent"][:, :3] * TURN, True), a["tangent"][:, 3]]
    out = dict(at=fine(move(p), 2**-14).astype("<f4"), normal=fine(move(a["normal"] * TURN, True), 2**-8).astype("<f4"), tangent=fine(t, 2**-7).astype("<f4"),
               uv=fine(a["uv"], 2**-13).astype("<f4"), color=np.round(np.clip(a["color"], 0, 1) * 255).astype("u1"), own=four(names, a["bones"], a["weights"]), index=a["index"].astype("<i4"))  # fmt: skip
    if "uv2" in a: out["uv2"] = fine(a["uv2"], 2**-11).astype("<f4")
    return out


def shapes(a, names, count):
    """What the face can do, as a picture of half floats: for every shape and every point that any shape moves, how far it goes and how its light turns."""
    far = np.stack([a[f"act{k}"] - a["at"] for k in range(count)])
    bent = np.stack([a[f"bent{k}"] - a["normal"] for k in range(count)])
    return far * TURN, bent * TURN


def picture(far, bent, wide=512):
    n = far.shape[1]
    rows = -(-n // wide)
    out = np.zeros((far.shape[0] * rows, wide, 2, 4), "<f2")
    for k in range(len(far)):
        for j, v in enumerate((fine(far[k], 2**-14), fine(bent[k], 2**-6))):
            flat = np.zeros((rows * wide, 3))
            flat[:n] = v
            out[k * rows : (k + 1) * rows, :, j, :3] = flat.reshape(rows, wide, 3)
    return out.reshape(len(far) * rows, wide * 2, 4), rows


def strips(index, n):
    """Which strip each point belongs to: points that share faces."""
    from scipy.sparse import coo_matrix
    from scipy.sparse.csgraph import connected_components

    e = np.concatenate([index[:, [0, 1]], index[:, [1, 2]]])
    return connected_components(coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), (n, n)), False)[1]


def thinned(facts, a, most):
    """Fewer hairs, and each as much wider as hides what the others hid. First those that show most, but some of all. Starts from the level that the source itself
    takes where a pixel covers 0.7 mm: nobody in this is ever seen from nearer than an arm's length."""
    gain = facts["shown"]["gain"]
    levels = [a["lod0"], a.get("lod1"), a.get("lod2")]
    # Short hair needs no thinning. Then all of it is there from near, and the source's own first level comes second.
    if len(a["index"]) <= most * 1.3: levels, gain = [a["index"], a["lod0"], a.get("lod1")], [1.0]
    base = levels[0]
    used = np.unique(base)
    strip = strips(base, len(a["at"]))
    edge = a["at"][base[:, 1]] - a["at"][base[:, 0]]
    edge2 = a["at"][base[:, 2]] - a["at"][base[:, 0]]
    # Both points of a step lie in one place: a face is as long as its longest side, and as wide as its points say.
    long = np.maximum(np.linalg.norm(edge, axis=1), np.linalg.norm(edge2, axis=1)) / 2
    size = np.bincount(strip[base[:, 0]], long * a["uv2"][base, 0].mean(1), strip.max() + 1)
    faces = np.bincount(strip[base[:, 0]], minlength=strip.max() + 1)
    order = np.argsort(-size * np.random.default_rng(3).uniform(0.45, 1, len(size)) / np.sqrt(np.maximum(faces, 1)))
    order = order[size[order] > 0]
    keep = order[np.cumsum(faces[order]) <= most]
    chosen = np.zeros(len(size), bool)
    chosen[keep] = True
    wider = size.sum() / size[keep].sum()
    first = base[chosen[strip[base[:, 0]]]]
    out, gains = [first], []
    for k in (1, 2):
        if levels[k] is None: continue
        on = chosen[strip[levels[k][:, 0]]]
        # The coarser faces use fewer steps of the same strips.
        rest = levels[k][on]
        s2 = np.bincount(strip[rest[:, 0]], minlength=len(size)) > 0
        out.append(rest)
        gains.append(float(min(size[keep].sum() / max(size[s2].sum(), 1e-9), 6.0)))
    mesh = {k: v for k, v in a.items() if k not in ("index", "lod0", "lod1", "lod2")}
    pick, new = np.unique(np.concatenate([f.ravel() for f in out]), return_inverse=True)
    mesh = {k: v[pick] for k, v in mesh.items()}
    cuts = np.cumsum([f.size for f in out])[:-1]
    lods = [v.reshape(-1, 3) for v in np.split(new, cuts)]
    mesh["uv2"] = mesh["uv2"].copy()
    mesh["uv2"][:, 0] *= gain[0] * wider
    return mesh, lods, [round(g, 3) for g in gains], len(used)


def fibres(facts, a, hair, parts=3):
    """Lashes and brows of the source are cards with a picture of tapering strands. Here each card becomes single hairs, drawn like all others."""
    strip = strips(a["index"], len(a["at"]))
    rng = np.random.default_rng(9)
    at, normal, tangent, uv, uv2, color, acts, bents, faces = ([] for _ in range(9))
    count = len(facts["acts"])
    before = 0
    for s in range(strip.max() + 1):
        on = np.flatnonzero(strip == s)
        # Two points to a step, root first.
        order = on[np.argsort(a["uv"][on, 0], kind="stable")]
        steps = len(order) // 2
        if steps < 2: continue
        pair = order[: steps * 2].reshape(steps, 2)
        side = np.argsort(a["uv"][pair, 1], 1)
        pair = np.take_along_axis(pair, side, 1)
        brow = a["color"][pair[0, 0], 3] > 0.5
        for j in range(parts):
            u = (j + 0.5) / parts + rng.uniform(-0.12, 0.12)
            tip = u + rng.uniform(-0.25, 0.25)
            lean = np.linspace(u, tip, steps)[:, None]
            mix = lambda v: v[pair[:, 0]] * (1 - lean) + v[pair[:, 1]] * lean
            p = mix(a["at"])
            way = unit(np.gradient(p, axis=0))
            wide = (0.30 if brow else 0.20) * np.linspace(1.0, 0.45, steps) * rng.uniform(0.8, 1.2)
            two = lambda v: np.repeat(v, 2, 0)
            at.append(two(p))
            normal.append(two(unit(mix(a["normal"]))))
            tangent.append(np.c_[two(way), np.ones(steps * 2)])
            uv.append(np.c_[np.tile([-1.0, 1.0], steps), two(np.linspace(0, 1, steps))])
            uv2.append(np.c_[two(wide), np.full(steps * 2, rng.random())])
            dark = np.sqrt(np.array(hair)) * (1.0 if brow else 0.75)
            color.append(np.c_[np.tile(dark, (steps * 2, 1)), np.full(steps * 2, 0.6)])
            acts.append(np.stack([two(mix(a[f"act{k}"] - a["at"])) for k in range(count)]))
            q = np.arange(steps - 1) * 2 + before
            faces.append(np.concatenate([np.stack([q, q + 3, q + 1], 1), np.stack([q, q + 2, q + 3], 1)]))
            before += steps * 2
    n = before
    out = dict(at=np.concatenate(at), normal=np.concatenate(normal), tangent=np.concatenate(tangent), uv=np.concatenate(uv), uv2=np.concatenate(uv2), color=np.concatenate(color),
               bones=np.zeros((n, 4), int), weights=np.eye(1, 4).repeat(n, 0), index=np.concatenate(faces))  # fmt: skip
    far = np.concatenate(acts, 1) * TURN
    return out, far


def shut_in(p, n, faces, rays=32):
    """How much sky each point sees past `faces` (k, 3, 3): 1 is all of it. Light that comes in flat counts for less."""
    i = np.arange(rays) + 0.5
    z, turn = np.sqrt(1 - i / rays), np.pi * (1 + 5**0.5) * i
    way = np.stack([np.sqrt(1 - z * z) * np.cos(turn), np.sqrt(1 - z * z) * np.sin(turn), z], 1)
    a, u, v = faces[:, 0], faces[:, 1] - faces[:, 0], faces[:, 2] - faces[:, 0]
    out = np.ones(len(p))
    for k in range(len(p)):
        side = unit(np.cross(n[k], [0.0, 0.0, 1.0] if abs(n[k][2]) < 0.9 else [1.0, 0.0, 0.0]))
        d = way @ np.stack([side, np.cross(n[k], side), n[k]])
        # Coarse faces lie a little inside or outside the fine ones.
        s = p[k] + n[k] * 0.006 - a
        h = np.cross(d[:, None], v[None])
        det = (h * u).sum(-1)
        det = np.where(np.abs(det) < 1e-12, 1e-12, det)
        x = (h * s).sum(-1) / det
        q = np.cross(s, u)
        y = d @ q.T / det
        t = (q * v).sum(-1) / det
        out[k] = 1 - ((x >= 0) & (y >= 0) & (x + y <= 1) & (t > 0)).any(1).mean()
    return out


def cheeks(path, flesh):
    """What the skin beside the nose and along the jaw looks like, as light. Strips of a beard are darker than half of the flesh and left out."""
    from PIL import Image

    a = np.asarray(Image.open(path).convert("RGB"), float) / 255
    a = np.where(a < 0.04045, a / 12.92, ((a + 0.055) / 1.055) ** 2.4)
    h, w = a.shape[:2]
    some = np.concatenate([a[int(h * 0.52) : int(h * 0.80), int(w * x) : int(w * (x + 0.12))].reshape(-1, 3) for x in (0.20, 0.68)])
    grey, whole = some @ [0.3, 0.59, 0.11], np.array(flesh) @ [0.3, 0.59, 0.11]
    some = some[grey > whole * 0.6]
    tint = np.median(some, 0)
    # As bright as the source found it, in the colour that is seen.
    return np.round(0.25 * np.array(flesh) + 0.75 * tint * (0.5 + 0.5 * whole / (tint @ [0.3, 0.59, 0.11])), 5).tolist()


def person(folder, name, rig, out, most=HAIRS, hair="", dye=None):
    """Head, lashes, brows and hair of FOLDER/NAME.* as OUT/head.bin with its two pictures beside it. Returns bytes of each."""
    import shutil

    folder, out = Path(folder), Path(out)
    out.mkdir(parents=True, exist_ok=True)
    facts, a = read(folder / f"{name}.cast.bin")
    names, count = facts["bones"], len(facts["acts"])
    # Points that move come first, so that the picture of the shapes holds no others.
    far, bent = shapes(a, names, count)
    goes = (np.abs(far).max((0, 2)) > 4e-5) | (np.abs(bent).max((0, 2)) > 0.02)
    order = np.concatenate([np.flatnonzero(goes), np.flatnonzero(~goes)])
    new = np.empty(len(order), int)
    new[order] = np.arange(len(order))
    moving = int(goes.sum())
    b = {k: a[k][order] for k in ("at", "normal", "tangent", "uv", "uv2", "color", "bones", "weights")}
    # The source knows folds, and nothing of the shadow that a chin throws on a neck.
    low = (b["at"][:, 1] < facts["eyes"][0][1] - 0.06) & np.isin(np.round(b["uv2"][:, 0]), (0, 1))
    b["color"] = b["color"].copy()
    # Their own shoulders keep the light of the floor from a neck: a disc below it does for everybody.
    middle = np.array(facts["eyes"]).mean(0) * [0, 1, 0] + [0, -0.215, 0]
    # It lies under all of their skin, or the lowest of it would be in its shade.
    middle[1] = min(middle[1], b["at"][low, 1].min() - 0.012)
    rim = middle + 0.21 * np.stack([np.cos(np.arange(13) * TAU / 12), np.zeros(13), np.sin(np.arange(13) * TAU / 12)], 1)
    disc = np.stack([np.repeat(middle[None], 12, 0), rim[:-1], rim[1:]], 1)
    seen = shut_in(b["at"][low], b["normal"][low], np.concatenate([a["at"][a["lod2"]], disc]))
    # The shader brightens what is half open, as suits folds: what is meant goes in the other way round.
    b["color"][low, 0] = np.minimum(b["color"][low, 0], 0.75 * (0.5 - np.sin(np.arcsin(1 - 2 * seen) / 3)))
    levels = [new[a["index"]]] + [new[a[k]] for k in ("lod0", "lod1", "lod2") if k in a]
    b["index"] = levels[0]
    parts = {f"head_{k}": v for k, v in plain(b, rig, names).items()}
    for k, v in enumerate(levels[1:]): parts[f"head_lod{k}"] = v.astype("<i4")
    image, rows = picture(far[:, order[:moving]], bent[:, order[:moving]])
    parts["head_shapes"] = image
    # Whoever is bald has lashes and brows all the same.
    own = folder / f"{name}_hair{'_' + hair if hair else ''}.cast.bin"
    lods, gains, loose, colour = [], [], 0.0, facts["hair"]["hair"]
    if own.is_file(): hf, h = read(own)
    if own.is_file(): mesh, lods, gains, _ = thinned(hf, h, most)
    if lods and dye is not None:
        # Everybody's own light and dark stays, only the middle of it is another.
        mean = np.median(mesh["color"][:, :3] ** 2, 0)
        mesh["color"][:, :3] = np.sqrt(np.clip(mesh["color"][:, :3] ** 2 * np.array(dye) / mean, 0, 1))
    if lods:
        mesh["index"] = lods[0]
        parts |= {f"hair_{k}": v for k, v in plain(mesh, rig, hf["bones"]).items()}
        for k, v in enumerate(lods[1:]): parts[f"hair_lod{k}"] = v.astype("<i4")
        loose, colour = hf["shown"]["loose"], np.median(mesh["color"][:, :3] ** 2, 0)
    bf, brow = read(folder / f"{name}_brow.cast.bin")
    lash, moved = fibres(bf, brow, facts["hair"]["hair"])
    parts |= {f"brow_{k}": v for k, v in plain(lash, rig, ["Head"]).items()}
    image, brow_rows = picture(moved, np.zeros_like(moved))
    parts["brow_shapes"] = image
    # Neck, ears and hands have the colour of the cheeks and the jaw, where the picture shows skin and no beard, and not of its brightest spots.
    paint = dict(facts["paint"], flesh=cheeks(folder / f"{name}_face.webp.bin", facts["paint"]["flesh"]))
    lift = rig.to["Head"] - rig.was["Head"]
    told = dict(kind="person", sex=facts["sex"], acts=facts["acts"], bones=NAMES, paint=paint, moving=moving, rows=rows, brow_rows=brow_rows, brow_moving=int(moved.shape[1]),
                eyes=[(np.array(e) * TURN + lift).round(5).tolist() for e in facts["eyes"]], neck=rig.to["Neck"].round(5).tolist(), head=rig.to["Head"].round(5).tolist(),
                edges=dict(head=facts["edges"][: len(levels) - 1], hair=[0.0021, 0.009][: len(lods) - 1]), gain=gains, loose=loose,
                hair=np.round(colour, 5).tolist())  # fmt: skip
    size = [save(out / "head.bin", told, parts)]
    for what, to in (("face", "face"), ("face_relief", "relief")):
        shutil.copyfile(folder / f"{name}_{what}.webp.bin", out / f"{to}.webp.bin")
        size.append((out / f"{to}.webp.bin").stat().st_size)
    return dict(bytes=size, points=len(a["at"]), moving=moving, hair=[len(v) for v in lods], brows=len(lash["index"]), gains=gains)


def clothes(path, rig, out):
    """An outfit, hands and shoes of an NVC1 file as OUT/body.bin. Its pictures lie beside it: picture.webp.bin and relief.webp.bin."""
    facts, a = read(path)
    a = dict(a)
    a["at"] = slimmed(a["at"], np.round(a["color"][:, 2] * 10).astype(int))

    parts = {f"body_{k}": v for k, v in plain(a, rig, facts["bones"]).items()}
    levels = [a[k] for k in ("lod0", "lod1", "lod2") if k in a]
    for k, v in enumerate(levels): parts[f"body_lod{k}"] = v.astype("<i4")
    Path(out).mkdir(parents=True, exist_ok=True)
    return save(Path(out) / "body.bin", dict(kind="clothes", sex=facts["sex"], bones=NAMES, edges=dict(body=facts["edges"][: len(levels)])), parts)


def slimmed(at, slot):
    """Under long trousers the shafts of the shoes are narrow, or they come through the cloth when somebody bends their feet."""
    at = at.copy()
    if not (slot == 1).any() or at[slot == 1, 1].min() > 0.07: return at
    for side in (at[:, 0] > 0, at[:, 0] <= 0):
        on = np.isin(slot, (2, 8)) & (at[:, 1] > 0.075) & side
        if not on.any(): continue
        off = at[on] - at[on].mean(0)
        off[:, 1] = 0
        at[on] -= off * 0.4 * step(at[on, 1], 0.075, 0.105)[:, None]
    return at


def matrices(q):
    x, y, z, w = np.moveaxis(np.asarray(q, float), -1, 0)
    return np.stack([np.stack([1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w)], -1), np.stack([2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w)], -1),
                     np.stack([2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)], -1)], -2)  # fmt: skip


def recorded(folder):
    """Motions as tools/people/stand.py wrote them: (sheet, turns, ways), one row a frame, with our names for the bones."""
    sheet = json.loads((Path(folder) / "standing.json").read_text())
    data = np.frombuffer((Path(folder) / "standing.motion.bin").read_bytes(), "<f2").reshape(-1, len(sheet["bones"]) * 2, 4).astype(float)
    return sheet, data[:, 0::2], data[:, 1::2, :3]


def stance(recipe, sources, tmp):
    """A recording of stand.py tells every turn from the pose in which its people stand about. Heads and clothes are bound with their arms held out. This reads the
    same files again (Blender, half a minute) and says how each bone gets from the one pose to the other: {bone: (turn, where its joint is bound, where it stands)}, along -Z."""
    from people import seat, stand

    recipe = json.loads(Path(recipe).read_text())
    tmp = Path(tmp)
    tmp.mkdir(parents=True, exist_ok=True)
    first = next(iter(recipe["motions"].values()))
    z = seat.read(Path(sources) / Path(recipe["files"]["model"]["path"]).name, recipe["id"], tmp)
    clip = stand.motions([Path(sources) / Path(first["path"]).name], tmp)
    short = lambda row: [str(n).removeprefix("Bip01 ") for n in row]
    names, said, parent = short(z["names"]), short(clip["names"]), z["parent"]
    at, rest = z["at"][:, :3, 3], z["at"][:, :3, :3]
    rest = rest / np.linalg.norm(rest, axis=1, keepdims=True)
    turn = np.array([clip["turn_0"][0][said.index(n)] if n in said else rest[i] for i, n in enumerate(names)])[None]
    top = names.index("Pelvis")
    by, there = stand.carry(rest, at, parent, turn, at[None, top], top)
    flip = np.diag(TURN)
    return {BONES[n]: ((flip @ by[0, i] @ flip).round(6).tolist(), (at[i] * TURN).round(5).tolist(), (there[0, i] * TURN).round(5).tolist()) for i, n in enumerate(names) if n in BONES}


def motion(folder, out, stands, rig, only=None):
    """A recording of stand.py for performers: every bone that they know, in their order, from the pose in which clothes are bound. `stands` is what stance() found
    for the one who was recorded. Writes OUT/motion.bin and motion.json, and returns how far apart two bones carry the joint they share, in the worst frame."""
    from scipy.spatial.transform import Rotation

    sheet, q, way = recorded(folder)
    at = {BONES[n]: i for i, n in enumerate(sheet["bones"]) if n in BONES}
    rows = {k: v for k, v in sheet["motions"].items() if not only or k in only}
    frames = np.concatenate([np.arange(r["first"], r["first"] + r["frames"]) for r in rows.values()])
    R = matrices(q[frames])
    # The soles were set on the ground after the pose was taken: all lies lower by one number, the one with which the joints hold together.
    S, bound, there = ({n: np.array(stands[n][k], float) for n in at} for k in range(3))
    pairs = [(n, up) for n, up in PARENT.items() if n in at and up in at]
    move = lambda n, p: R[:, at[n]] @ p + way[frames, at[n]]
    gap = np.concatenate([move(n, there[n]) - move(up, there[n]) for n, up in pairs]).ravel()
    sink = np.concatenate([(R[:, at[n]] - R[:, at[up]])[:, :, 1] for n, up in pairs]).ravel()
    down = gap @ sink / (sink @ sink)
    full, turns, ways = np.zeros((len(frames), len(NAMES) * 2, 4)), {}, {}
    for i, n in enumerate(NAMES):
        k = n
        while k not in at: k = PARENT[k]
        turns[n] = R[:, at[k]] @ S[k]
        ways[n] = move(k, there[k] - [0, down, 0] - S[k] @ bound[k])
        full[:, i * 2] = Rotation.from_matrix(turns[n]).as_quat()
        full[:, i * 2 + 1, :3] = ways[n]
    # A turn and its opposite are the same, and between frames they must not change over.
    for i in range(len(NAMES)):
        v = full[:, i * 2]
        flip = np.cumprod(np.r_[1, np.where((v[1:] * v[:-1]).sum(1) < 0, -1, 1)])
        full[:, i * 2] = v * flip[:, None]
    apart = {n: float(np.linalg.norm(turns[n] @ rig.to[n] + ways[n] - turns[up] @ rig.to[n] - ways[up], axis=1).max()) for n, up in PARENT.items() if n in at}
    first, told = 0, {}
    for k, r in rows.items():
        told[k] = dict(first=first, frames=r["frames"], rate=r["rate"])
        first += r["frames"]
    Path(out).mkdir(parents=True, exist_ok=True)
    (Path(out) / "motion.bin").write_bytes(full.astype("<f2").tobytes())
    (Path(out) / "motion.json").write_text(json.dumps(dict(version=1, bones=len(NAMES), motions=told), separators=(",", ":")) + "\n")
    return apart
