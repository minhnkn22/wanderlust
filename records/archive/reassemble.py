"""Reassemble and verify the Bush Street archives from a local Git checkout."""
import hashlib
from pathlib import Path
import sys

base = Path(__file__).resolve().parent
out = Path(sys.argv[1]) if len(sys.argv) == 2 else base / 'recovered'
out.mkdir(exist_ok=True, parents=True)
for line in (base / 'SHA256SUMS').read_text().splitlines():
    digest, name = line.split('  ', 1)
    if Path(name).name != name:
        raise ValueError('Unexpected filename')
    source = base / name
    parts = [source] if source.is_file() else sorted((base / 'parts').glob(name + '.part*'))
    target = out / name
    if not target.exists():
        if not parts:
            raise SystemExit(f'Missing data for {name}. Run the copy on the archive branch.')
        temp = out / (name + '.partial')
        with temp.open('xb') as dest:
            for part in parts:
                with part.open('rb') as src:
                    while block := src.read(1024 * 1024):
                        dest.write(block)
        candidate = temp
    else:
        candidate = target
    actual = hashlib.sha256()
    with candidate.open('rb') as src:
        while block := src.read(1024 * 1024):
            actual.update(block)
    if actual.hexdigest() != digest:
        raise SystemExit(f'Checksum mismatch for {candidate}')
    if candidate != target:
        candidate.rename(target)
    print('Verified', target)
