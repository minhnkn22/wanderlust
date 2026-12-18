"""Pack facial movement for the shared hm08 portrait.

Run `python3 art/expressions.py /path/to/makehuman/makehuman/data /path/to/mpfb2`.
Each unit is an MPFB expression target, or a symmetric pair, resampled in the
portrait's vertex order (the same order art/sculpt.py uses). Offsets are stored
as signed 16-bit values in portrait units x 100000, one block per unit.
"""
from pathlib import Path
import gzip, hashlib, json, sys, zlib
import numpy as np

UNITS = {
    'blink': ['eye-left-closure', 'eye-right-closure'],
    'smile': ['mouth-corner-puller'],
    'jaw': ['mouth-open'],
    'browUp': ['eyebrows-left-up', 'eyebrows-right-up'],
    'browDown': ['eyebrows-left-down', 'eyebrows-right-down'],
    'browInner': ['eyebrows-left-inner-up', 'eyebrows-right-inner-up'],
    'squint': ['eye-left-slit', 'eye-right-slit'],
    'press': ['mouth-compression'],
}
SCALE = 0.103  # portrait units per MakeHuman decimetre, as in art/sculpt.py


def main(source, mpfb):
    here = Path(__file__).parent
    register = json.loads((here / 'expression-inputs.json').read_text())
    data = (Path(source) / '3dobjs/base.obj').read_text()
    v = np.array([l.split()[1:] for l in data.splitlines() if l.startswith('v ')], float)
    points = {}
    for l in data.split('g body\n')[1].split('g helper-tights')[0].splitlines():
        if not l.startswith('f '):
            continue
        f = [tuple(int(x) - 1 for x in a.split('/')) for a in l.split()[1:]]
        if min(v[x][1] for x, _ in f) < 5.77:
            continue
        for k in f:
            points.setdefault(k, len(points))
    order = [i for i, _ in points]
    root = Path(mpfb) / 'src/mpfb/data/targets/expression/units/caucasian'
    bank = []
    for name, targets in UNITS.items():
        d = np.zeros_like(v)
        for target in targets:
            raw = (root / f'{target}.target.gz').read_bytes()
            assert hashlib.sha256(raw).hexdigest() == register['files'][target], target
            for line in gzip.decompress(raw).decode().splitlines():
                part = line.split()
                if len(part) == 4 and not line.startswith('#'):
                    d[int(part[0])] += [float(x) for x in part[1:]]
        bank.append(d[order] * SCALE)
    bank = np.array(bank)
    packed = np.round(bank * 1e5)
    assert np.abs(packed).max() < 32767
    out = here.parent / 'src/assets/express.bin'
    out.write_bytes(zlib.compress(packed.astype('<i2').tobytes(), 9))
    (here.parent / 'src/data/express.json').write_text(json.dumps({'units': list(UNITS), 'vertices': len(order)}) + '\n')
    print(len(order), 'vertices', len(UNITS), 'units', out.stat().st_size, 'bytes')
    return bank, v[order]


if __name__ == '__main__':
    main(*sys.argv[1:3])
