"""Fetches the two meshes that the horses and oxen are made from into a local
cache outside Git, and checks that they match the SHA-256 digests in sources.json.
  python3 tools/horses/fetch.py [--cache DIR]"""
import argparse
import hashlib
import json
import os
import urllib.request
from pathlib import Path

HERE = Path(__file__).parent
DEFAULT_CACHE = Path(os.environ.get("ATUM_CACHE", Path.home() / ".cache" / "atum-world")) / "horses"


def get(name, cache=None):
	work = Path(cache) if cache else DEFAULT_CACHE
	recipe = json.loads((HERE / "sources.json").read_text())
	of, out = recipe["files"][name], work / (name + ".glb")
	if not out.exists():
		work.mkdir(parents=True, exist_ok=True)
		out.write_bytes(urllib.request.urlopen(recipe["mirror"] + of["path"], timeout=300).read())
	if hashlib.sha256(out.read_bytes()).hexdigest() != of["sha256"]:
		raise SystemExit(f"{out} is not the file that was checked")
	return out


if __name__ == "__main__":
	parser = argparse.ArgumentParser(description=__doc__)
	parser.add_argument("--cache", default=None)
	args = parser.parse_args()
	for n in ("horse", "ox"):
		print(get(n, args.cache))
