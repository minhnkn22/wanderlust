"""List archived exports, or reconstruct an export's retained files into a new ZIP."""
import hashlib
import json
from pathlib import Path
import sys
from zipfile import ZipFile, ZIP_DEFLATED

with ZipFile(Path(__file__).resolve().with_name('Wanderlust-history.zip')) as history:
    manifest = json.loads(history.read('manifest.json'))
    if len(sys.argv) == 1:
        for name, files in sorted(manifest.items()):
            print(name, len(files), 'files')
        sys.exit(0)
    if len(sys.argv) != 3 or sys.argv[1] not in manifest:
        sys.exit('Usage: python3 restore-history.py [OLDNAME.zip NEWFILE.zip]')
    files = manifest[sys.argv[1]]
    with ZipFile(sys.argv[2], 'x', compression=ZIP_DEFLATED) as out:
        for name, key in files.items():
            data = history.read('files/' + key)
            if hashlib.sha256(data).hexdigest() != key:
                sys.exit('Digest mismatch for ' + name)
            out.writestr(name, data)
    print('Restored', len(files), 'files')
