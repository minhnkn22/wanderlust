"""Teeth and tongue for the shared hm08 portrait.

Run `python3 art/mouth.py /path/to/makehuman/makehuman/data /path/to/mpfb2`.
Uses the base mesh's own teeth and tongue helper groups and the MPFB
mouth-open target, so the lower teeth and tongue travel with the jaw unit in
src/assets/express.bin. Inputs are the files hashed in art/figure-inputs.json
(base.obj) and art/expression-inputs.json (mouth-open).

Layout of src/assets/mouth.bin after zlib: uint32 vertex and index counts,
then per vertex int16 x, y, z, jaw dx, dy, dz (portrait units x 100000),
uint8 part per vertex (0 teeth, 1 tongue) padded to 4, uint16 indices.
"""
from pathlib import Path
import gzip, hashlib, json, struct, sys, zlib
import numpy as np

SCALE = 0.103
ORIGIN = np.array([0, 6.24, 0.5])  # portrait origin in MakeHuman decimetres


def main(source, mpfb):
    here = Path(__file__).parent
    raw = (Path(source) / '3dobjs/base.obj').read_bytes()
    assert hashlib.sha256(raw).hexdigest() == json.loads((here / 'figure-inputs.json').read_text())['files']['3dobjs/base.obj']
    v, faces, group = [], {}, None
    for line in raw.decode().splitlines():
        if line.startswith('v '):
            v.append([float(x) for x in line.split()[1:4]])
        elif line.startswith('g '):
            group = line.split()[1]
        elif line.startswith('f '):
            faces.setdefault(group, []).append([int(a.split('/')[0]) - 1 for a in line.split()[1:]])
    v = np.array(v)
    target = Path(mpfb) / 'src/mpfb/data/targets/expression/units/caucasian/mouth-open.target.gz'
    data = target.read_bytes()
    assert hashlib.sha256(data).hexdigest() == json.loads((here / 'expression-inputs.json').read_text())['files']['mouth-open']
    jaw = np.zeros_like(v)
    for line in gzip.decompress(data).decode().splitlines():
        part = line.split()
        if len(part) == 4 and not line.startswith('#'):
            jaw[int(part[0])] = [float(x) for x in part[1:]]
    index, parts, tris = {}, [], []
    for name, part in [('helper-upper-teeth', 0), ('helper-lower-teeth', 0), ('helper-tongue', 1)]:
        for f in faces[name]:
            ids = []
            for i in f:
                if i not in index:
                    index[i] = len(index)
                    parts.append(part)
                ids.append(index[i])
            for k in range(1, len(ids) - 1):
                tris.append([ids[0], ids[k], ids[k + 1]])
    order = list(index)
    pos = np.round((v[order] - ORIGIN) * SCALE * 1e5)
    move = np.round(jaw[order] * SCALE * 1e5)
    assert max(np.abs(pos).max(), np.abs(move).max()) < 32767
    body = struct.pack('<II', len(order), len(tris) * 3)
    body += np.hstack([pos, move]).astype('<i2').tobytes()
    body += bytes(parts) + b'\0' * (-len(parts) % 4)
    body += np.array(tris, '<u2').tobytes()
    out = here.parent / 'src/assets/mouth.bin'
    out.write_bytes(zlib.compress(body, 9))
    print(len(order), 'vertices', len(tris), 'triangles', out.stat().st_size, 'bytes', 'y', pos[:, 1].min() / 1e5, pos[:, 1].max() / 1e5, 'z', pos[:, 2].max() / 1e5)


if __name__ == '__main__':
    main(*sys.argv[1:3])
