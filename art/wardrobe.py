"""Fit MakeHuman hair, garments and shoes to the measured figure.

    python3 art/wardrobe.py /path/to/makehuman/makehuman/data /path/to/packs

The first directory is the one art/figure.py takes. The second holds the
asset pack zips named in art/wardrobe-inputs.json. Every file that is read is
checked against the SHA-256 recorded there, and every proxy must state CC0 in
its own header. NumPy and Pillow are required.

A .mhclo proxy stores each vertex as a weighted sum of three hm08 base
vertices plus a scaled offset. The same three vertices give its skin weights,
so a garment is fitted to the figure's shape, skinned with the base weights
and solved into pattern space exactly like the figure's own shirt shell.
Hair is fitted the same way and written in head coordinates in the format
src/identity.js already reads for its cuts.

Outputs: src/assets/wear/*.bin and *.webp, src/data/wardrobe.json. The teeth
and tongue are converted in the same head coordinates but are not wired in.
"""
import sys, json, re, zipfile, io, struct, zlib, hashlib
from pathlib import Path
import numpy as np
from PIL import Image, ImageOps

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE))
import figure as F  # noqa: E402  reads the hm08 directory from argv[1]

INPUTS = json.loads((HERE / 'wardrobe-inputs.json').read_text())
PACKS = Path(sys.argv[2]) if len(sys.argv) > 2 else Path('packs')
OUT = HERE.parent / 'src/assets/wear'
BODY = 13380  # hm08 vertices before the helper geometry
_zips = {}


def pack(name):
    if name not in _zips:
        _zips[name] = zipfile.ZipFile(PACKS / INPUTS['packs'][name]['file'])
    return _zips[name]


def read(entry, suffix):
    """One checked file of an asset, chosen by its recorded name."""
    name = next(n for n in entry['files'] if n.endswith(suffix))
    data = pack(entry['pack']).read(entry['dir'] + '/' + name)
    if hashlib.sha256(data).hexdigest() != entry['files'][name]:
        raise ValueError(f"{entry['dir']}/{name} differs from art/wardrobe-inputs.json")
    return data


def licensed(clo, entry):
    head = clo[:clo.index('verts 0')].lower()
    if not ('released as cc0' in head or re.search(r'license:?\s+cc-?0\b', head)):
        raise ValueError(entry['dir'] + ' does not state CC0 in its own header')
    if 'agpl' in head or 'cc by' in head or 'cc_by' in head:
        raise ValueError(entry['dir'] + ' carries another licence')


def fitted(clo, v, W):
    """Proxy vertices on the shaped base mesh, with interpolated skin weights."""
    scale = []
    for i, axis in enumerate('xyz'):
        a, b, length = re.search(rf'(?m)^{axis}_scale\s+(\d+)\s+(\d+)\s+([\d.]+)', clo).groups()
        scale.append(abs(v[int(a), i] - v[int(b), i]) / float(length))
    pts, ws = [], []
    for row in clo.split('verts 0', 1)[1].splitlines():
        a = row.split()
        if len(a) == 9:
            i = np.array(a[:3], int); b = np.array(a[3:6], float)
            pts.append(b @ v[i] + np.array(a[6:], float) * scale)
            ws.append(np.clip(b, 0, None) @ W[i])
        elif len(a) == 1 and a[0].isdigit():
            pts.append(v[int(a[0])]); ws.append(W[int(a[0])])
        elif pts:
            break
    ws = np.array(ws)
    return np.array(pts), ws / ws.sum(1, keepdims=True)


def wavefront(text):
    vt = np.array([l.split()[1:3] for l in text.splitlines() if l.startswith('vt ')], float)
    faces = [[tuple(int(x) - 1 for x in t.split('/')[:2]) for t in l.split()[1:]]
             for l in text.splitlines() if l.startswith('f ')]
    return vt, faces


def components(n, faces):
    parent = list(range(n))

    def find(a):
        while parent[a] != a:
            parent[a] = parent[parent[a]]; a = parent[a]
        return a
    for face in faces:
        for k, _ in face[1:]:
            parent[find(k)] = find(face[0][0])
    return np.array([find(i) for i in range(n)])


def triangles(faces):
    return [[q[0], q[j], q[j + 1]] for q in faces for j in range(1, len(q) - 1)]


def normals(pts, tri):
    n = np.zeros_like(pts)
    fn = np.cross(pts[tri[:, 1]] - pts[tri[:, 0]], pts[tri[:, 2]] - pts[tri[:, 0]])
    for k in range(3):
        np.add.at(n, tri[:, k], fn)
    return n / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-12)


def texture(data, uv, size, tint=False):
    """Crop to the used UV box, resize, and return the image with new UVs."""
    im = Image.open(io.BytesIO(data))
    im = im.convert('RGBA' if tint is True else 'RGB')
    w, h = im.size
    lo = np.clip(uv.min(0) - 6 / w, 0, 1); hi = np.clip(uv.max(0) + 6 / w, 0, 1)
    box = (int(lo[0] * w), int((1 - hi[1]) * h), int(np.ceil(hi[0] * w)), int(np.ceil((1 - lo[1]) * h)))
    im = im.crop(box)
    k = size / max(im.size)
    im = im.resize((max(8, round(im.width * k)), max(8, round(im.height * k))), Image.Resampling.LANCZOS)
    lo = np.array([box[0] / w, 1 - box[3] / h]); hi = np.array([box[2] / w, 1 - box[1] / h])
    out = np.clip((uv - lo) / (hi - lo), 0, 1)   # a few source UVs sit a hair outside the square
    if tint == 'cloth':
        # A light grey weave that takes the wearer's colour in the material.
        grey = im.convert('L'); mean = np.asarray(grey).mean()
        grey = grey.point(lambda x: min(255, x * 200 / mean))
        return Image.merge('RGB', [grey] * 3), out
    if tint:
        # Grey strands that take any hair colour in the material.
        grey = ImageOps.autocontrast(im.convert('L'), cutoff=(.5, 4)).point(lambda x: 64 + .745 * x)
        im = Image.merge('RGBA', [grey, grey, grey, im.getchannel('A')])
    return im, out


def save(im, path, quality):
    im.save(path, 'WEBP', quality=quality, method=6)
    return path.stat().st_size


def hair(entry, f, W):
    clo = read(entry, '.mhclo').decode(); licensed(clo, entry)
    pts, _ = fitted(clo, f['v'], W)
    vt, faces = wavefront(read(entry, '.obj').decode('utf8', 'replace'))
    ids = {}; index = []
    for a, b, c in triangles(faces):
        index += [ids.setdefault(k, len(ids)) for k in (a, b, c)]
    vi = np.array([i for i, _ in ids]); ti = np.array([j for _, j in ids])
    pos = (pts[vi] - F.O) * .103
    # Lengths below the jaw are shortened: the cut is rigid with the head.
    drop, reach = -.12, entry.get('reach', .3)
    low = pos[:, 1].min()
    if low < -reach:
        k = (reach + drop) / (-low + drop)
        pos[:, 1] = np.where(pos[:, 1] < drop, drop + (pos[:, 1] - drop) * k, pos[:, 1])
    im, uv = texture(read(entry, '.png'), vt[ti], entry.get('size', 512), tint=not entry.get('plain'))
    assert np.abs(pos).max() < .327 and len(pos) < 65536
    data = struct.pack('<II', len(pos), len(index)) + np.round(np.c_[pos * 1e5, uv * 30000]).astype('<i2').tobytes() + np.array(index, '<u2').tobytes()
    blob = zlib.compress(data, 9)
    (OUT / f"{entry['id']}.bin").write_bytes(blob)
    size = save(im, OUT / f"{entry['id']}.webp", entry.get('quality', 78))
    r = lambda a: [round(float(x), 4) for x in a]
    return dict(id=entry['id'], label=entry['label'], verts=len(pos), tris=len(index) // 3, bytes=len(blob), image=size,
                min=r(pos.min(0)), max=r(pos.max(0)), shortened=bool(low < -reach))


def covered(points, nrm, verts, tri, reach=.5):
    """Whether a ray along the normal meets the garment within `reach` dm."""
    a = verts[tri[:, 0]]; e1 = verts[tri[:, 1]] - a; e2 = verts[tri[:, 2]] - a
    hit = np.zeros(len(points), bool)
    for s in range(0, len(points), 256):
        o = points[s:s + 256, None, :]; d = nrm[s:s + 256, None, :]
        p = np.cross(d, e2[None]); det = (e1[None] * p).sum(-1)
        ok = np.abs(det) > 1e-9; inv = 1 / np.where(ok, det, 1)
        t = o - a[None]; u = (t * p).sum(-1) * inv
        q = np.cross(t, e1[None]); w = (d * q).sum(-1) * inv
        dist = (e2[None] * q).sum(-1) * inv
        hit[s:s + 256] = (ok & (u >= 0) & (w >= 0) & (u + w <= 1) & (dist > -.05) & (dist < reach)).any(1)
    return hit


def garment(entry, f, W, base):
    clo = read(entry, '.mhclo').decode(); licensed(clo, entry)
    v = f['v']; floor = f['floor']
    pts, ws = fitted(clo, v, W)
    vt, faces = wavefront(read(entry, '.obj').decode('utf8', 'replace'))
    comp = components(len(pts), faces)
    if 'centroid' in entry:
        side, level = entry['centroid']
        keep = {k for k in np.unique(comp) if (pts[comp == k, 1].mean() < level) == (side == 'below')}
        faces = [q for q in faces if comp[q[0][0]] in keep]
    if 'below' in entry:
        # A waistband that every top covers is left out.
        faces = [q for q in faces if min(pts[i, 1] for i, _ in q) < entry['below']]
    tri = np.array([[i for i, _ in t] for t in triangles(faces)])
    if entry.get('ease') or entry.get('flare'):
        # Clearance over the body, with more at the hem so a top hangs
        # outside whatever is worn below it.
        used = np.unique(tri); low = pts[used, 1].min()
        out = entry.get('ease', 0) + entry.get('flare', 0) * (1 - F.smooth(pts[:, 1], low + .3, low + 2.2))
        pts = pts + normals(pts, tri) * out[:, None]
    if entry['slot'] == 'shoes':
        # Stand the sole on the figure's ground, 0.2 dm below the bare foot.
        used = np.unique(tri)
        dy = floor - .2 - pts[used, 1].min()
        pts[:, 1] += dy * (1 - F.smooth(pts[:, 1], floor + 1.1, floor + 1.9))
    true, pat = F.meshes(f, ws, pts)
    nrm = normals(pat, tri)
    ids = {}; index = []
    for t in triangles(faces):
        index += [ids.setdefault(k, len(ids)) for k in t]
    vi = np.array([i for i, _ in ids]); ti = np.array([j for _, j in ids])
    im, uv = texture(read(entry, entry['texture']), vt[ti], entry.get('size', 512), tint='cloth' if entry.get('tint') else False)
    uv = np.c_[uv[:, 0], 1 - uv[:, 1]]
    pos = pat[vi]; nor = nrm[vi]; wt = ws[vi]; bare = np.zeros(len(vi), 'u1')
    # Skin the default figure leaves out and this garment shows.
    shown = 0
    if entry.get('bare'):
        zone = base[entry['bare']]
        cand = np.unique([i for q in zone for i in q])
        hid = dict(zip(cand.tolist(), covered(v[cand], base['normal'][cand], pts, tri)))
        skin = [q for q in zone if not all(hid[i] for i in q)]
        sid = {}; sidx = []
        for q in skin:
            for j in range(1, len(q) - 1):
                sidx += [sid.setdefault(k, len(sid)) for k in (q[0], q[j], q[j + 1])]
        si = np.array(list(sid)); shown = len(skin)
        index += [len(vi) + k for k in sidx]
        pos = np.r_[pos, base['pat'][si]]; nor = np.r_[nor, base['patn'][si]]
        wt = np.r_[wt, W[si]]; uv = np.r_[uv, np.zeros((len(si), 2))]; bare = np.r_[bare, np.ones(len(si), 'u1')]
    order = np.argsort(-wt, 1)[:, :4]; top = np.take_along_axis(wt, order, 1); top /= top.sum(1, keepdims=True)
    assert np.abs(pos).max() < 2.3 and len(pos) < 65536 and 0 <= uv.min() and uv.max() <= 1.0001
    pad = lambda b: b + b'\0' * (-len(b) % 4)
    data = (struct.pack('<II', len(pos), len(index)) + (pos * 14000).round().astype('<i2').tobytes()
            + (nor * 32767).round().astype('<i2').tobytes() + (uv * 30000).round().astype('<i2').tobytes()
            + order.astype('u1').tobytes() + (top * 255).round().astype('u1').tobytes()
            + pad(np.array(index, '<u2').tobytes()) + pad(bare.tobytes()))
    blob = zlib.compress(data, 9)
    (OUT / f"{entry['id']}.bin").write_bytes(blob)
    sizes = {entry['id']: save(im, OUT / f"{entry['id']}.webp", entry.get('quality', 80))}
    cloth = pos[bare == 0]
    r = lambda a: [round(float(x), 4) for x in a]
    return dict(id=entry['id'], label=entry['label'], slot=entry['slot'], hides=entry['hides'], verts=len(pos), tris=len(index) // 3,
                bare=int(bare.sum()), bytes=len(blob), images=sizes, min=r(cloth.min(0)), max=r(cloth.max(0)),
                tint=entry.get('tint', False), ground=round(float(true[np.unique(tri), 1].min()), 4))


def figure_base(f, W):
    """What the default figure leaves out, for garments that show skin."""
    v = f['v']; J = f['J']; floor = f['floor']
    true, pat = F.meshes(f, W)
    body = [[i for i, _ in q] for q in f['groups']['body']]
    tri = np.array(triangles(body))
    arm = F.groupw(f, W, F.ARMS)
    hipy = J['LeftUpLeg'][1]; waist = hipy + 1.25; hem = floor + .72
    # src/outfit.js `attire` discards skin here because a top is assumed.
    zone = (pat[:, 1] > .93) & (pat[:, 1] < 1.338 + .03 * F.smooth(np.abs(pat[:, 0]), .04, .075)) & (np.abs(pat[:, 0]) < .483)
    arms = [q for q in body if zone[q].any() and min(v[q, 1]) < 5.77]
    # art/figure.py drops these faces because trousers are assumed.
    legs = [q for q in body if max(arm[q]) < .05 and max(v[q, 1]) < waist - .35 and max(v[q, 1]) > floor + .45
            and not (min(v[q, 1]) > floor + .5 and max(v[q, 1]) < hem + .45)]
    return dict(pat=pat, patn=normals(pat, tri), normal=normals(v, tri), arms=arms, legs=legs)


if __name__ == '__main__':
    OUT.mkdir(parents=True, exist_ok=True)
    for name, p in INPUTS['packs'].items():
        if hashlib.sha256((PACKS / p['file']).read_bytes()).hexdigest() != p['sha256']:
            raise ValueError(p['file'] + ' differs from art/wardrobe-inputs.json')
    f = F.solve(); W = F.weights_of(f); base = figure_base(f, W)
    only = set(sys.argv[3:])
    meta = dict(version=1, joints=len(f['names']), hair=[], garments=[])
    for e in INPUTS['hair']:
        meta['hair'].append(hair(e, f, W)); print(meta['hair'][-1])
    # Converted for the face work; nothing in src/ loads these yet.
    meta['mouth'] = [hair(e, f, W) for e in INPUTS['mouth']]; print(meta['mouth'])
    for e in INPUTS['garments']:
        meta['garments'].append(garment(e, f, W, base)); print(meta['garments'][-1])
    meta['outfits'] = INPUTS['outfits']
    (HERE.parent / 'src/data/wardrobe.json').write_text(json.dumps(meta, separators=(',', ':')) + '\n')
    total = sum(p.stat().st_size for p in OUT.iterdir())
    print('wear total', total, 'bytes in', len(list(OUT.iterdir())), 'files')
