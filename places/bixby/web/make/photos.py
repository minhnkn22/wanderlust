"""Fetches the photographs of places.py from Wikimedia Commons and writes data/places.json, guide/*.webp and guide/SOURCES.md.

    python3 photos.py [CACHE] [--fetch-only] [--only=ID]     --only leaves the other places as they are

Asks Commons for the maker, licence and page of each file and refuses whatever is neither free nor in the public
domain. A photo that is no file of Commons says itself what it is, and is put together from the tiles of a map in the public
domain, which needs Pillow. Needs cwebp and sips. One request at a time, and what lies in CACHE is not fetched again.
"""
import hashlib
import html
import io
import json
import math
import re
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from places import PLACES

HERE = Path(__file__).resolve().parent
WEB = HERE.parent
AGENT = {"User-Agent": "Atum World terrain build"}
FREE = re.compile(r"^(CC0|CC BY(-SA)? [1-4]\.\d( [a-z]{2})?|Public domain)$", re.I)
MOST = 90_000


def fetch(url):
    for _ in range(8):
        try:
            return urllib.request.urlopen(urllib.request.Request(url, headers=AGENT), timeout=40).read()
        except urllib.error.HTTPError as error:
            if error.code not in (429, 503):
                raise
            said = error.headers.get("Retry-After") or "15"
            time.sleep((int(said) if said.isdigit() else 15) + 3)
        except (urllib.error.URLError, TimeoutError, ConnectionError):
            time.sleep(10)
    raise SystemExit("no answer: " + url)


def commons(files, cache):
    kept = cache / "commons.json"
    known = json.loads(kept.read_text()) if kept.is_file() else {}
    todo = [f for f in files if f not in known]
    for i in range(0, len(todo), 40):
        query = {"action": "query", "format": "json", "formatversion": 2, "prop": "imageinfo", "iiprop": "url|size|extmetadata", "iiurlwidth": 960,
                 "iiextmetadatafilter": "Artist|LicenseShortName|LicenseUrl", "titles": "|".join("File:" + f for f in todo[i:i + 40])}
        for page in json.loads(fetch("https://commons.wikimedia.org/w/api.php?" + urllib.parse.urlencode(query)))["query"]["pages"]:
            name = page["title"][5:]
            if "imageinfo" not in page:
                raise SystemExit("Commons has no " + name)
            one = page["imageinfo"][0]
            says = {k: re.sub(r"\s+", " ", html.unescape(re.sub(r"<[^>]+>", " ", v.get("value", "")))).strip() for k, v in one.get("extmetadata", {}).items()}
            known[name] = {"author": says.get("Artist", ""), "license": says.get("LicenseShortName", ""), "licenseUrl": says.get("LicenseUrl", ""),
                           "page": one["descriptionurl"], "thumb": one.get("thumburl") or one["url"], "original": one["url"], "size": [one["width"], one["height"]]}
        time.sleep(3)
    kept.write_text(json.dumps(known, ensure_ascii=False, indent=1))
    return known


def from_above(photo, to):
    """A piece of an aerial survey, `size` points of its own round a place, drawn twice as large."""
    from PIL import Image

    n, side = 2 ** photo["zoom"], 256
    lat, lon = photo["at"]
    x = (lon + 180) / 360 * n * side
    y = (1 - math.asinh(math.tan(math.radians(lat))) / math.pi) / 2 * n * side
    wide, high = photo["size"]
    left, top = round(x - wide / 2), round(y - high / 2)
    out = Image.new("RGB", (wide, high))
    for i in range(left // side, (left + wide - 1) // side + 1):
        for j in range(top // side, (top + high - 1) // side + 1):
            out.paste(Image.open(io.BytesIO(fetch(photo["tiles"].format(x=i, y=j)))).convert("RGB"), (i * side - left, j * side - top))
    out.resize((wide * 2, high * 2), Image.LANCZOS).save(to)


# Commons writes some makers' names with links, years and addresses that say nothing here.
def maker(name):
    name = re.sub(r"\s*\( ?talk ?\).*|\s*Original uploader.*|\s+at (en\.|English )?[Ww]ikipedia.*|\s+on English Wikipedia.*", "", name)
    name = re.sub(r"^(Photographer|User|Photo(graph)? by|Taken by)[: ]+", "", name).strip(" .,")
    return NAMES.get(name, name)


NAMES = {
    "Tim (Timothy) Pearce from Los Gatos, California, USA. Cropped and color-corrected prior to upload by Daniel Case": "Tim Pearce, cropped by Daniel Case",
    "John Wiley User:Jw4nvc - Santa Barbara, California": "John Wiley",
    "No machine-readable author provided. Matt314 assumed (based on copyright claims)": "Matt314",
}


def small(raw, to):
    """960 wide at most, as many points as 960 by 640 have, and under 90 kB."""
    told = subprocess.run(["sips", "-g", "pixelWidth", "-g", "pixelHeight", str(raw)], capture_output=True, text=True, check=True).stdout
    wide, high = (int(n) for n in re.findall(r"pixel\w+: (\d+)", told))
    less = min(1, 960 / wide, (960 * 640 / wide / high) ** 0.5)
    wide, high = int(wide * less), int(high * less)
    how = ["cwebp", "-quiet", "-metadata", "none", "-m", "6", "-sharp_yuv", "-resize", str(wide), str(high), str(raw), "-o", str(to)]
    subprocess.run([*how, "-q", "76"], check=True)
    if to.stat().st_size > MOST:
        subprocess.run([*how, "-size", str(MOST - 4000), "-pass", "6"], check=True)
    return wide, high


def main():
    only = "--fetch-only" in sys.argv
    alone = next((a[7:] for a in sys.argv if a.startswith("--only=")), "")
    book, at = WEB / "data/places.json", WEB / "guide/SOURCES.md"
    was = {row["id"]: row for row in json.loads(book.read_text())} if alone else {}
    told_before = {line.split(" | ")[0][2:]: line for line in at.read_text().split("## Facts")[0].splitlines() if line.startswith("| ")} if alone else {}
    given = [a for a in sys.argv[1:] if not a.startswith("--")]
    cache = Path(given[0] if given else tempfile.mkdtemp())
    cache.mkdir(parents=True, exist_ok=True)
    mine = [p for p in PLACES if p["photo"] and alone in ("", p["id"])]
    known = commons([p["photo"] for p in mine if isinstance(p["photo"], str)], cache)
    about, raws = {}, {}
    for p in mine:
        own = isinstance(p["photo"], dict)
        told = about[p["id"]] = dict(p["photo"]) if own else dict(known[p["photo"]], name=p["photo"])
        if not FREE.match(told["license"]) or not told["author"]:
            raise SystemExit(f"{p['id']}: {told['license']!r} by {told['author']!r}")
        raw = raws[p["id"]] = cache / (p["id"] + (".png" if own else Path(urllib.parse.urlparse(told["thumb"]).path).suffix.lower()))
        if own:
            from_above(told, raw)
        elif not raw.is_file():
            raw.write_bytes(fetch(told["thumb"]))
            time.sleep(1.2)
        print(p["id"], flush=True)
    if only:
        return
    with ThreadPoolExecutor(4) as pool:
        sizes = dict(zip(raws, pool.map(lambda one: small(raws[one], WEB / f"guide/{one}.webp"), raws)))
    rows, lines = [], []
    for p in PLACES:
        row = dict(p)
        if p["photo"] and p["id"] not in raws:
            row["photo"] = was[p["id"]]["photo"]
            lines.append(told_before[p["title"]])
        elif p["photo"]:
            told, raw = about[p["id"]], raws[p["id"]]
            to = WEB / f"guide/{p['id']}.webp"
            wide, high = sizes[p["id"]]
            row["photo"] = {"file": f"guide/{p['id']}.webp", "w": wide, "h": high, "author": maker(told["author"]), "license": told["license"],
                            "licenseUrl": told["licenseUrl"].replace("http://", "https://") or None, "page": told["page"]}
            lines.append(f"| {p['title']} | [{told['name']}]({told['page']}) | {row['photo']['author']} | "
                         + (f"[{told['license']}]({row['photo']['licenseUrl']})" if row["photo"]["licenseUrl"] else told["license"])
                         + f" | {to.stat().st_size // 1000} kB | `{hashlib.sha256(raw.read_bytes()).hexdigest()[:16]}` |")
        else:
            row["photo"] = None
        rows.append(row)
    book.write_text(json.dumps(rows, ensure_ascii=False, separators=(",", ":")) + "\n")
    facts = [f"| {p['title']} | " + ", ".join(f"[{name}]({url})" for name, url in p["links"]) + f" | {p['lat']}, {p['lon']} | {p['radius_m']} m |" for p in PLACES]
    at.write_text("\n".join([
        "# Sources of the trip guide", "",
        "Written by `make/photos.py`. Change `make/places.py` and run it again.", "",
        "## Photographs", "",
        "All but one from Wikimedia Commons, where maker and licence were read on 1 January 2027. Each is the 960 pixel copy of Commons, or the original where that is smaller, packed again as WebP. Nothing was cropped or retouched. The card shows a part of a picture and names its maker and licence beside it. The mark is the start of the SHA-256 of the copy that was fetched.", "",
        "| Place | File | Maker | Licence | Size | Mark |", "| --- | --- | --- | --- | --- | --- |", *lines, "",
        "Pictures under CC BY-SA stay under that licence, in this smaller form too. The café’s own gallery is not ours, so the guide links to it and shows none of it. Its card has a piece of the aerial survey that NOAA flew after the fires of January 2025 and gave to the public, cut out and drawn twice as large. NOAA has nothing to do with this game.", "",
        "## Facts and positions", "",
        "Each story says only what the page linked with it says. All were read on 1 January 2027. The positions are those of the same pages, moved to the nearest stretch of the highway where the place lies away from it, and how near one must come is our own choice.", "",
        "| Place | Read | Latitude, longitude | Within |", "| --- | --- | --- | --- |", *facts, ""]))


if __name__ == "__main__":
    main()
