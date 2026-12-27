"""Content checks for a vehicle's own work directory. One builder per directory."""
import hashlib
import json
import os
from pathlib import Path


def digest(path):
    with Path(path).open("rb") as src:
        return hashlib.file_digest(src, "sha256").hexdigest()


def write_json(path, value):
    draft = path.with_name(path.name + ".new")
    draft.write_text(json.dumps(value, indent=2, sort_keys=True) + "\n")
    os.replace(draft, path)


def run_step(stamp, inputs, outputs, settings, action):
    """Return True if work ran. An interrupted step has no valid completion record."""
    def hashes(files):
        return {str(p): digest(p) for p in files}

    key = dict(inputs=hashes(inputs), settings=settings)
    if stamp.exists():
        try:
            old = json.loads(stamp.read_text())
            if (isinstance(old, dict) and old.get("key") == key and
                    all(p.is_file() for p in outputs) and old.get("outputs") == hashes(outputs)):
                return False
        except (ValueError, UnicodeError):
            pass
        stamp.unlink()
    action()
    if hashes(inputs) != key["inputs"]:
        raise RuntimeError(f"Inputs changed while building {stamp.stem}. Run again.")
    write_json(stamp, dict(key=key, outputs=hashes(outputs)))
    return True
