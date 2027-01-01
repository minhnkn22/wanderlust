"""Bring the map of one piece of a town: python3 -m tools.streets.fetch FOLDER SOUTH WEST NORTH EAST

Writes FOLDER/map.osm and FOLDER/map.json, which says where it came from. Keep both with the place:
the map changes every day, and a place must be able to be built again from what it was built from.
Addresses, telephone numbers and parcel numbers are left out. --clean FOLDER takes them out of a map that is there.
"""
import datetime
import hashlib
import json
import math
import re
import sys
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

# Who can be reached where, and the numbers under which a county keeps a parcel. No road or house is drawn from them.
PRIVATE = re.compile(rb'[ \t]*<tag k="(?:addr:|contact:|[a-z_]*county:|(?:[a-z_:]+:)?(?:phone|mobile|fax|email|website|url)\b|(?:ref:|[a-z_]+:)?(?:apn|ain)")[^>]*/>\r?\n?', re.I)

SERVER = "https://overpass-api.de/api/interpreter"
WANTED = ["way[highway]", "node[highway]", "way[building]", "relation[building]", "way[natural]", "relation[natural]",
          "way[leisure]", "relation[leisure]", "way[landuse]", "relation[landuse]", "node[natural=tree]", "way[barrier]", "relation[restriction]",
          *(f"{what}[amenity~\"^(school|kindergarten|college|university|hospital|clinic|place_of_worship|townhall|police)$\"]" for what in ("way", "relation"))]
# Square kilometres, about 6 on a side. The server is shared and free.
LARGEST = 40


def query(box):
    south, west, north, east = box
    if not (-90 <= south < north <= 90 and -180 <= west < east <= 180): raise SystemExit("Give SOUTH WEST NORTH EAST in degrees")
    if (north - south) * (east - west) * 111.2 ** 2 * math.cos(math.radians((south + north) / 2)) > LARGEST: raise SystemExit("That is more than one piece of a town. Ask for less")
    where = f"({south},{west},{north},{east})"
    return f"[out:xml][timeout:90];({''.join(w + where + ';' for w in WANTED)});(._;>;);out;"


def tidy(data):
    """The map without what says who lives or can be reached somewhere."""
    return PRIVATE.sub(b"", data)


def clean(folder):
    """The same for a map that is there already."""
    folder = Path(folder)
    data = tidy((folder / "map.osm").read_bytes())
    (folder / "map.osm").write_bytes(data)
    # Only the one line changes, however the file was laid out.
    told = (folder / "map.json").read_text()
    (folder / "map.json").write_text(told.replace(json.loads(told)["sha256"], hashlib.sha256(data).hexdigest()))
    return len(data)


def fetch(folder, box, server=SERVER, wait=20):
    asked = query(box)
    for go in range(5):
        try:
            request = urllib.request.Request(server, urllib.parse.urlencode({"data": asked}).encode(), {"User-Agent": "Atum World map tool"})
            with urllib.request.urlopen(request, timeout=150) as answer: data = answer.read()
            # A busy server may say so in a page of its own.
            if b"<osm" not in data[:400]: raise OSError("no map in the answer")
            if b"<remark>" in data: raise OSError("the server gave up half way")
            break
        except (urllib.error.URLError, OSError) as problem:
            if go == 4: raise SystemExit(f"{server}: {problem}")
            time.sleep(wait * 2 ** go)
    data = tidy(data)
    folder = Path(folder)
    folder.mkdir(parents=True, exist_ok=True)
    (folder / "map.osm").write_bytes(data)
    (folder / "map.json").write_text(json.dumps({
        "source": server, "query": asked, "box": list(box), "taken": datetime.date.today().isoformat(),
        "sha256": hashlib.sha256(data).hexdigest(), "credit": "© OpenStreetMap contributors",
        "licence": "Open Database License 1.0, https://www.openstreetmap.org/copyright"}, indent=2, ensure_ascii=False) + "\n")
    return len(data)


if __name__ == "__main__":
    if len(sys.argv) == 3 and sys.argv[1] == "--clean":
        print(clean(sys.argv[2]), "bytes")
        raise SystemExit
    if len(sys.argv) != 6: raise SystemExit(__doc__)
    print(fetch(sys.argv[1], [float(v) for v in sys.argv[2:]]), "bytes")
