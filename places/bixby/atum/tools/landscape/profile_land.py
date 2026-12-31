"""Triangulate measured ground in geographic space before a road is streamed.

    python3 -m tools.landscape.profile_land OUT --sea-level 0.0

The road stays in the original profile. A second packet carries bare ground and a shallow-water
mask. A hairpin still has one hillside at each position. See README.md for sampling and limits.
"""
import argparse
import hashlib
import json
import math
import struct
import zlib
from collections import OrderedDict
from pathlib import Path
from tempfile import TemporaryDirectory

import numpy as np
from scipy.spatial import Delaunay, cKDTree
from scipy.ndimage import distance_transform_edt

from .profile import MAX_BYTES, _check, _file, _index, unpack as road

MAGIC = b"AWL1"
HEADER = struct.Struct("<32sIIIHHfffff")  # parent profile, vertex and face counts, bed width, height, frame, level
STEP = 32  # terrain coordinate units per metre
BED = 16  # metres per texel in the wave depth mask


def _layout(sections, with_infill):
    """Taper widths over changes of road category. Index the same stations when adding detail."""
    roads, starts = [], []
    total = 0
    for section in sections:
        points = section["points"][:, [0, 2]].astype(float) + [section["base_x"],section["base_z"]]
        half = .5 * section["width"] + section["shoulder"]
        track = np.column_stack((section["s"], points, np.radians(section["bearing"].astype(float)), half))
        starts.append(total)
        total += len(track) - 1
        roads.append(track[:-1])
    track = np.vstack([*roads,track[-1:]])
    centres = (cKDTree(track[:,1:3]), np.array(starts)) if with_infill else None
    s, x, z, angle, half = track.T
    # A raised-cosine taper. Nothing shifts the surveyed centre or the driving elevation.
    width = np.zeros_like(s)
    for delta in range(-25, 26, 5):
        width += (1 + math.cos(delta * math.pi / 30)) * np.interp(s + delta, s, half) / 12.
    turn = np.maximum(np.abs(np.sin(np.diff(angle))), 1.e-9)
    for start in (0,1):
        j = slice(start,start + len(turn))
        toward = np.diff(x) * np.sin(angle[j]) - np.diff(z) * np.cos(angle[j])
        _check(np.all(toward > 0), "a heading faces away from the next road span")
        # Intersection lengths of the neighbouring normals. Stop short of that turn's centre.
        ends = slice(1 - start, 1 - start + len(turn))
        width[ends] = np.minimum(width[ends], .90 * toward / turn)
    # Approach the short inside verge gradually, too.
    for direction in (1,-1):
        seq = slice(None,None,direction)
        gain = s[seq] * direction * .2
        width[seq] = np.minimum.accumulate(width[seq] - gain) + gain
    _check(np.all(width > .01), "road pinches shut")
    widths = [width[k:k+len(line)+1].astype("<f4") for k,line in zip(starts,roads)]
    return widths, centres


def _samples(section, half, owner, final):
    """Measured samples in the common metre frame. Fewer rows suffice in the distance."""
    p = section
    positions = p["points"][:, [0, 2]].astype(float) + (p["base_x"], p["base_z"])
    bridges = (p["flags"] & 1) != 0
    right = np.radians(p["bearing"].astype(float))
    right = np.column_stack((np.cos(right), np.sin(right)))
    count = len(positions) if final else len(positions) - 1
    ids = np.arange(count)
    lines = np.column_stack((positions, p["points"][:, 1], half, bridges, np.full(len(positions), owner), right, p["shore"]))
    # Working entirely in projected metres avoids turning a fan inside out at every bend.
    chunks = []
    for j, offset in enumerate(p["offsets"]):
        width = abs(offset)
        gap = np.interp(width, [0, 14, 32, 64, 128, 256, 512, 1536], [3, 6, 11, 18, 32, 56, 105, 180])
        row = ids[np.r_[True, np.diff(np.floor(p["s"][:count] / gap)) > 0]]
        if final: row = np.union1d(row, ids[-1])
        coord = positions[row] + offset * right[row]
        chunks.append(np.column_stack((coord, p["heights"][row, j], p["colors"][row, j],
                                       p["cover"][row, j], np.zeros(len(row)))))
    # Pin the ground just below each verge, keeping the actual bed under a bridge.
    row = ids[~bridges[:count]]
    j = np.argmin(abs(p["offsets"]))
    for side in (-1, 0, 1):
        coord = positions[row] + side * half[row, None] * right[row]
        chunks.append(np.column_stack((coord, p["points"][row, 1] - .08, p["colors"][row, j],
                                       np.full(len(row), ord("X")), np.ones(len(row)))))
    return lines[:count], np.vstack(chunks)


def _ground(lines, samples):
    """Keep the measured slope except where the built road has cut into it."""
    tree = cKDTree(lines[:, :2])
    near, index = tree.query(samples[:, :2])
    # At a bend a sample from one arm can lie on the pavement of the other.
    delta = near - lines[index, 3]
    chosen = np.flatnonzero((delta < 12) & (samples[:, 5] == 0))
    best = np.full(len(chosen), np.inf)
    gap, grade, bridge = np.empty((3, len(chosen)))
    for shift in (-1, 0):
        i = np.clip(index[chosen] + shift, 0, len(lines) - 2)
        a, b = lines[i], lines[i + 1]
        v = b[:, :2] - a[:, :2]
        q = samples[chosen, :2] - a[:, :2]
        step = np.sum(v * v, axis=1)
        t = np.clip(np.sum(q * v, axis=1) / np.maximum(step, 1.e-12), 0, 1)
        d = np.linalg.norm(q - t[:, None] * v, axis=1)
        take = d < best
        best[take] = d[take]
        along = a + (b - a) * t[:, None]
        gap[take] = (d - along[:, 3])[take]
        grade[take] = along[take, 2]
        # A bridge flag applies to the whole outgoing span, as on the deck mesh.
        # Interpolating it would place the approach half a span too early.
        bridge[take] = a[take, 4]
    # At a grade separation the nearest centre in plan may belong to the bridge.
    # Check the lower carriageway independently before accepting the terrain below it.
    elevated = np.flatnonzero(bridge >= .5)
    exposed = np.flatnonzero(lines[:,4] == 0)
    if len(elevated) and len(exposed):
        other = cKDTree(lines[exposed,:2])
        d, at = other.query(samples[chosen[elevated],:2])
        lower = lines[exposed[at]]
        clear = (d <= lower[:,3] + 1.6) & (lower[:,2] < grade[elevated] - 2.5)
        gap[elevated[clear]] = d[clear] - lower[clear,3]
        bridge[elevated[clear]] = 0.
    keep = np.ones(len(samples), dtype=bool)
    paved = bridge < .5
    keep[chosen[paved & (gap <= 1.6)]] = False
    # The shoulder tapers into the measured bank over the first few metres.
    taper = np.where(paved, np.clip(1 - gap / 6., 0., 1.), 0.)
    samples[chosen, 2] += (grade - .08 - samples[chosen, 2]) * taper
    samples = samples[keep]
    samples[:, :3] = np.rint(samples[:, :3] * STEP) / STEP
    # A synthetic verge wins exact coincidences. Ignore duplicate soundings.
    order = np.argsort(-samples[:, 5], kind="stable")
    xy = samples[order, :2]
    _, unique = np.unique(xy, return_index=True, axis=0)
    samples = samples[np.sort(order[unique])]
    return tree, samples


def _clear(lines, samples, tri, origin):
    """Cut the occasional high face left by a hairpin or an underpass below the lower deck."""
    # A buried bank can be left on the wrong side of an edge in the triangulation.
    # Include the shoulder and the joint halfway through each span. A bridge leaves
    # the bed under the deck alone.
    spans = np.flatnonzero(lines[:-1,4] == 0)
    if not len(spans): return
    right = lines[:,6:8] * lines[:,3,None]
    across = lines[:,None,:2] + right[:,None,:] * np.linspace(-1.,1.,9)[None,:,None]
    # Both ends of a ground span need clearance, even the shared abutment.
    ends = np.union1d(spans, spans + 1)
    where = np.concatenate([across[ends], .5 * (across[spans] + across[spans + 1])])
    height = np.r_[lines[ends,2], .5 * (lines[spans,2] + lines[spans + 1,2])]
    where = where.reshape(-1,2) - origin
    face = tri.find_simplex(where)
    valid = np.flatnonzero(face >= 0)
    face = face[valid]
    transform = tri.transform[face]
    bary = np.einsum("ijk,ik->ij", transform[:,:2], where[valid] - transform[:,2])
    vertices = tri.simplices[face]
    a,b,c = samples[vertices,2].T
    floor = c + (a-c) * bary[:,0] + (b-c) * bary[:,1]
    grade = height[valid // 9]
    high = floor > grade - .025
    cap = np.floor((grade[high] - .08) * STEP) / STEP
    np.minimum.at(samples[:,2], vertices[high], cap[:,None])


def _surface(lines, samples):
    tree, samples = _ground(lines, samples)
    xy = samples[:, :2]
    # A minute, deterministic perturbation breaks a tie between two diagonals of the same
    # rectangle the same way in both windows. Keep the original grid positions in the file.
    # A linear perturbation can preserve right angles. A new local origin also
    # avoids losing precision when a survey is far from the journey's start.
    jitter = np.sin(xy @ [[31., -77.], [67., 9.]] * STEP) * 1.e-4
    origin = xy[0]
    tri = Delaunay((xy - origin) + jitter)
    _clear(lines, samples, tri, origin)
    faces = tri.simplices
    a, b, c = samples[faces, :3].transpose(1, 0, 2)
    up = np.cross(c - a, b - a)
    centre = (a[:, [0, 1]] + b[:, [0, 1]] + c[:, [0, 1]]) / 3
    distance, nearest = tree.query(centre)
    # The convex hull could link the tips of distant promontories across unseen ground.
    long = np.maximum.reduce([np.linalg.norm((u - v)[:, :2], axis=1) for u, v in ((a,b),(b,c),(c,a))])
    valid = (up[:, 2] < -1.e-8) & (long < np.maximum(90., np.minimum(1250., 2 * distance + 90.)))
    faces = faces[valid]
    owner = lines[nearest[valid], 5].astype(int)
    # XYZ here is east, south, up. Convert to the engine's east, up, south before taking normals.
    points = samples[:, [0, 2, 1]]
    a, b, c = points[faces].transpose(1, 0, 2)
    area = np.cross(c - a, b - a)
    normals = np.zeros_like(points)
    for corner in faces.T: np.add.at(normals, corner, area)
    normals /= np.maximum(np.linalg.norm(normals, axis=1, keepdims=True), 1.e-10)
    return samples, faces, normals, owner


def _bed(lines, points, cover, ocean, level, shore=None):
    # Waves are drawn only where a survey sees open water. At a submerged deck the bed still governs.
    if not np.any(cover == ocean):
        return np.empty((0, 0), dtype="<f2"), (0., 0., 1., 1.)
    origin = np.floor((lines[:, :2].min(0) - 1700) / BED) * BED
    width, height = np.ceil((lines[:, :2].max(0) + 1700 - origin) / BED).astype(int)
    _check(width * height < 2_000_000, "bed too large, split this section")
    # Never clamp a distant neighbour's sea onto the edge of a dry section.
    at = np.floor((points[:, [0, 2]] - origin) / BED).astype(int)
    inside = ((at >= 0) & (at < [width,height])).all(axis=1)
    sea = cover[inside] == ocean
    if not sea.any():
        return np.empty((0, 0), dtype="<f2"), (0., 0., 1., 1.)
    at = at[inside]
    # In the open sea only the broad depth matters. Near a beach the terrain hides water.
    depth = np.where(sea, np.minimum(level - .1, points[inside, 1]), level + 3.)
    depth = np.maximum(level - 40., np.rint(depth * 4.) / 4.)
    bed = np.full((height, width), np.inf, dtype="<f2")
    np.minimum.at(bed, (at[:, 1],at[:, 0]), depth)
    indices = distance_transform_edt(np.isinf(bed), return_distances=False, return_indices=True)
    bed = bed[tuple(indices)]
    if shore is not None and len(shore):
        # The first visible water can be between sparse elevation samples.
        # Keep all four taps of the bilinear filter wet at the mapped shore.
        # Do this after filling the open sea, retaining deeper surveyed cells.
        anchors = np.floor((shore - origin) / BED - .5).astype(int)
        for direction in ((0,0),(1,0),(0,1),(1,1)):
            taps = anchors + direction
            taps = taps[((taps >= 0) & (taps < [width,height])).all(axis=1)]
            np.minimum.at(bed, (taps[:,1],taps[:,0]), level - .15)
    return bed, (*origin, float(width * BED), float(height * BED))


def _packet(digest, base, lines, surface, section, widths, ocean, level):
    samples, faces, normals, owner = surface
    used, reverse = np.unique(faces[owner == section], return_inverse=True)
    faces = reverse.reshape(-1, 3)
    n, m = len(used), len(faces)
    _check(3 <= n < 65536 and m, "empty or very large terrain section")
    # Small, positive index differences compress well. Rotating a face preserves its winding.
    first = np.argmin(faces, axis=1)
    faces = np.take_along_axis(faces, (first[:, None] + np.arange(3)) % 3, axis=1)
    faces = faces[np.lexsort(faces.T[::-1])]
    faces[:, 1:] -= faces[:, :1]
    pts = samples[:, [0, 2, 1]] - [base[0], 0., base[1]]
    near = lines[lines[:, 5] == section, :2] - base
    observed = lines[np.isfinite(lines[:,8])]
    shore = observed[:,:2] - base + observed[:,6:8] * observed[:,8,None]
    bed, frame = _bed(near, pts, samples[:, 4], ocean, level, shore)
    points = np.rint(pts[used] * STEP).astype("<i4")
    colours = samples[used, 3].astype("<u4")
    codes = samples[used, 4].astype("u1")
    # Keep bytes of like significance together. Position differences fit in 24 signed bits.
    delta = np.diff(points, axis=0, prepend=np.zeros((1,3), dtype="<i4"))
    _check(np.all(np.abs(delta) < 2**23), "ground position too large")
    coords = delta.astype("<i4").view("u1").reshape(n,3,4)[:, :, :3].transpose(2,1,0)
    rgb = ((colours >> 8) & 0xf800) | ((colours >> 5) & 0x7e0) | ((colours >> 3) & 0x1f)
    # The upper hemisphere maps to a diamond. Up is what remains of the two components.
    norm = normals[used]
    normal = np.rint(norm[:, [0,2]] / np.abs(norm).sum(axis=1, keepdims=True) * 127.).astype("i1")
    faces[1:, 0] -= faces[:-1, 0].copy()
    indices = faces.astype("<u2").view("u1").reshape(m,3,2).transpose(2,1,0)
    raw = HEADER.pack(digest, n, m, len(widths), bed.shape[1], bed.shape[0], *frame, level) + widths.tobytes()
    raw += coords.tobytes() + rgb.astype("<u2").view("u1").reshape(n,2).T.tobytes()
    raw += codes.tobytes() + normal.T.tobytes() + indices.tobytes() + bed.tobytes()
    _check(len(raw) <= MAX_BYTES, "terrain too large, split this section")
    payload = struct.pack("<I",len(raw)) + zlib.compress(raw, 6)
    return MAGIC + hashlib.sha256(payload).digest() + payload


def unpack(packet):
    """Read a terrain packet for offline checks."""
    _check(40 < len(packet) <= MAX_BYTES + 65536 and packet[:4] == MAGIC, "terrain header")
    _check(hashlib.sha256(packet[36:]).digest() == packet[4:36], "terrain digest")
    size, = struct.unpack_from("<I",packet,36)
    _check(HEADER.size <= size <= MAX_BYTES, "terrain size")
    stream = zlib.decompressobj()
    try: raw = stream.decompress(packet[40:], size + 1)
    except zlib.error as e: raise ValueError("cannot inflate terrain") from e
    _check(stream.eof and not stream.unused_data and size == len(raw), "truncated terrain")
    digest, n, m, count, w, h, *frame, level = HEADER.unpack_from(raw)
    _check(size == HEADER.size + 4 * count + n * 14 + m * 6 + w * h * 2, "terrain dimensions")
    at = HEADER.size

    def read(kind, *shape):
        nonlocal at
        a = np.frombuffer(raw, "<" + kind, math.prod(shape), at).reshape(shape)
        at += a.nbytes
        return a

    widths = read("f4", count)
    a, b, c = read("u1", 3, 3, n).astype("i4")
    displacement = a + (b << 8) + ((c << 24) >> 8)
    points = np.cumsum(displacement.T, axis=0) / STEP
    low, high = read("u1", 2, n).astype("i4")
    rgb = low + (high << 8)
    colors = np.column_stack((rgb >> 11, (rgb >> 5) & 63, rgb & 31)) / (31.,63.,31.)
    cover = read("u1", n)
    x, z = read("i1", 2, n).astype(float)
    normals = np.column_stack((x,np.maximum(1.,127 - abs(x) - abs(z)),z))
    normals /= np.linalg.norm(normals, axis=1, keepdims=True)
    lo, hi = read("u1", 2, 3, m).astype("i4")
    triangles = (lo + (hi << 8)).T
    triangles[:, 0] = np.cumsum(triangles[:, 0])
    triangles[:, 1:] += triangles[:, :1]
    return dict(points=points, widths=widths, colors=colors, cover=cover, normals=normals, triangles=triangles,
                frame=frame, level=level, bed=read("f2",h,w), digest=digest)


def _infill(section, points, centres, owner):
    """Move local X/Y/Z survey readings into the plane of the shared triangulation."""
    p = np.asarray(points)
    if p.shape == (0,): return np.empty((0, 6))
    _check(p.dtype.kind in "iuf", "need numeric infill observations")
    p = p.astype(float, copy=False)
    _check(p.ndim == 2 and p.shape[1] == 5 and np.isfinite(p).all(), "expected finite X Y Z RGB cover rows")
    _check(np.all(np.abs(p[:, :3]) < 100000), "infill coordinates outside local range")
    rgb, cover = p[:, 3], p[:, 4]
    _check(np.all((rgb >= 0) & (rgb <= 0xffffff) & (rgb == np.floor(rgb))), "invalid infill RGB")
    _check(np.all((cover >= 32) & (cover <= 126) & (cover != ord("X")) & (cover == np.floor(cover))),
           "invalid infill cover")
    xy = p[:,[0,2]] + [section["base_x"], section["base_z"]]
    # Non-neighbouring sections may never be in the same triangulation window.
    # A sample for the wrong arm of a folded road can bury the other one.
    tree, starts = centres
    distance, nearest = tree.query(xy)
    owners = np.searchsorted(starts, nearest, side="right") - 1
    _check(np.all(np.abs(owners - owner) <= 1), "infill closer to a non-adjacent section")
    _check(np.all(distance <= np.max(np.abs(section["offsets"]))), "infill outside survey width")
    return np.column_stack((xy, p[:, 1], rgb, cover, np.zeros(len(p))))


def prepare(folder, sea_level=0., ocean="O", *, infill=None):
    """Build beside a packed road. Optional infill(section) returns local X Y Z RGB cover rows or None.

    Extra readings go through the same verge cut, bridge approaches, joins and water
    masks as the cross sections. The previous catalogue stays valid until the end.
    """
    folder = Path(folder)
    index = _index(folder)
    entries = index["segments"]
    _check(len(ocean) == 1 and ocean.isascii() and math.isfinite(sea_level), "ocean or sea level")
    sections = (road(_file(folder, entry["file"]).read_bytes()) for entry in entries)
    widths, centres = _layout(sections, infill is not None)
    cache = OrderedDict()

    def fetch(k):
        if k not in cache:
            entry = entries[k]
            data = _file(folder, entry["file"]).read_bytes()
            _check(hashlib.sha256(data).hexdigest() == entry["sha256"], "different road from catalogue")
            section = road(data)
            line, points = _samples(section, widths[k], k, k == len(entries) - 1)
            readings = None
            if infill is not None:
                extra = infill(section)
                if extra is not None:
                    readings = _infill(section, extra, centres, k)
            cache[k] = line, points, data[4:36], readings
        return cache[k]

    with TemporaryDirectory(dir=folder) as staging:
        # Work on a short run and its neighbours, never on the whole world at once.
        for start in range(0, len(entries), 3):
            stop = min(start + 3, len(entries))
            span = range(max(0, start - 1), min(len(entries), stop + 1))
            for old in list(cache):
                if old not in span: del cache[old]
            lines, chunks, _, extra = zip(*(fetch(k) for k in span))
            lines = np.vstack(lines)
            # Resolve coincident samples in favour of the profile even if the
            # extra observation belongs to an earlier section in this window.
            samples = np.vstack([*chunks, *(a for a in extra if a is not None)])
            surface = _surface(lines, samples)
            for i in range(start,stop):
                entry = entries[i]
                base = np.array([entry["base_x"],entry["base_z"]])
                data = _packet(fetch(i)[2], base, lines, surface, i, widths[i], ord(ocean), sea_level)
                digest = hashlib.sha256(data).hexdigest()
                filename = entry["id"] + "-" + digest[:16] + ".land"
                entry.update(land=filename, land_bytes=len(data), land_sha256=digest)
                (Path(staging) / filename).write_bytes(data)
        fresh = Path(staging) / "index.json"
        fresh.write_text(json.dumps(index,ensure_ascii=False,allow_nan=False,separators=(",",":")) + "\n")
        for file in Path(staging).glob("*.land"): file.replace(folder/file.name)
        fresh.replace(folder/"index.json")
    return index


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("folder", type=Path)
    parser.add_argument("--sea-level", type=float, default=0.0)
    parser.add_argument("--ocean", default="O")
    args = parser.parse_args()
    index = prepare(args.folder, args.sea_level, args.ocean)
    print(len(index["segments"]), "sections,", sum(e["land_bytes"] for e in index["segments"]), "terrain bytes")


if __name__ == "__main__":
    main()
