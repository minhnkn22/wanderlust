"""Real ground for places that current public photographs leave blank.

The National Map draws one military reservation as plain white. USDA flew it for
NAIP in May 2012 and released those pictures into the public domain. The game
uses them at the same three metres per pixel as the rest of the coast.

  python3 sources/through/withheld.py CACHE SHEETS --fetch   # rebuild the inset
"""

import argparse
import hashlib
import io
import json
from pathlib import Path
import sys
import urllib.parse
import urllib.request

import numpy as np
from PIL import Image
from scipy.ndimage import binary_dilation, binary_opening, distance_transform_edt
from scipy.ndimage import label, map_coordinates

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parents[1] / "atum"))
from tools.measuring.network import patiently  # noqa: E402

ROOT = HERE / "withheld"
SERVICE = "https://planetarycomputer.microsoft.com/api/data/v1/item/bbox/"
# Atlas pixels this dark are missing photographs. Real scrub is never so black.
DARK = 24
FEATHER_M = 45.0


def digest(data):
    return hashlib.sha256(data).hexdigest()


def record():
    return json.loads((ROOT / "record.json").read_text())


def blank(image):
    """Large pure white or black areas, the two ways the service draws a gap.
    Roofs, surf, salt and shade are smaller or less even."""
    rgb = np.asarray(image.convert("RGB"))
    empty = np.zeros(rgb.shape[:2], bool)
    for plain in (rgb.min(axis=2) >= 250, rgb.max(axis=2) <= 5):
        parts, count = label(binary_opening(plain, np.ones((9, 9))))
        if count:
            areas = np.bincount(parts.ravel())
            areas[0] = 0
            empty |= (areas > 0.005 * empty.size)[parts]
    # The compressed edge of a gap is neither plain nor a photograph.
    return binary_dilation(empty, iterations=5) if empty.any() else empty


def addresses(facts, box, size):
    """One exact crop of every flight sheet that touches this box."""
    west, south, east, north = box
    query = dict(collection="naip", assets="image", asset_bidx="image|1,2,3")
    area = ",".join(f"{x:.12f}" for x in box)
    return [
        f"{SERVICE}{area}/{size[0]}x{size[1]}.png?"
        + urllib.parse.urlencode(dict(query, item=name))
        for name, (a, b, c, d) in sorted(facts["items"].items())
        if a < east and c > west and b < north and d > south
    ]


def crop(cache, url, size, fetch):
    target = cache / (digest(url.encode()) + ".png")

    def check(data):
        with Image.open(io.BytesIO(data)) as image:
            image.load()
            if image.size != tuple(size) or image.mode != "RGBA":
                raise OSError("unexpected flight crop")
            return np.asarray(image)

    def download():
        head = {"User-Agent": "Atum World terrain build"}
        with urllib.request.urlopen(
            urllib.request.Request(url, headers=head), timeout=90
        ) as r:
            data = r.read(24 * 1024 * 1024)
        check(data)
        return data

    if not target.exists():
        if not fetch:
            raise FileNotFoundError(target)
        cache.mkdir(parents=True, exist_ok=True)
        target.write_bytes(patiently(download, url, 3))
    data = target.read_bytes()
    return check(data), digest(data)


def flight(facts, cache, box, size, fetch):
    """The mosaic for one box, where it has a picture, and its sources."""
    rgb = np.zeros((size[1], size[0], 3), "u1")
    seen = np.zeros(rgb.shape[:2], bool)
    used = []
    for url in addresses(facts, box, size):
        data, sha = crop(cache, url, size, fetch)
        real = data[..., 3] > 0
        take = real & ~seen
        rgb[take] = data[take][:, :3]
        seen |= real
        used.append(dict(url=url, sha256=sha))
    return rgb, seen, used


def tone(rgb, fit):
    gain, offset = np.array(fit["gain"]), np.array(fit["offset"])
    return np.clip(np.rint(rgb * gain + offset), 0, 255).astype("u1")


def match(old, new):
    """Spread and level of each channel where both pictures show the ground."""
    gain = new.std(axis=0) / old.std(axis=0)
    offset = new.mean(axis=0) - gain * old.mean(axis=0)
    return dict(gain=gain.round(4).tolist(), offset=offset.round(2).tolist())


def mend(image, box, metres, cache, fetch):
    """Complete one sheet. Returns the picture, its real ground and the sources."""
    empty = blank(image)
    if not empty.any():
        return image, ~empty, []
    facts = record()
    west, south, east, north = facts["box"]
    if box[0] > east or box[2] < west or box[1] > north or box[3] < south:
        return image, ~empty, []
    rgb, seen, used = flight(facts, cache, box, image.size, fetch)
    now = np.asarray(image.convert("RGB")).astype(float)
    far = distance_transform_edt(~empty, sampling=metres)
    mix = np.where(seen, np.clip(1 - far / FEATHER_M, 0, 1), 0)[..., None]
    now += mix * (tone(rgb, facts["photo_tone"]) - now)
    return (
        Image.fromarray(np.rint(now).astype("u1")),
        ~empty | seen,
        used,
    )


class Colour:
    """The same flight at the spacing of the statewide colour atlas."""

    def __init__(self):
        facts = record()
        data = (ROOT / facts["file"]).read_bytes()
        if digest(data) != facts["sha256"]:
            raise ValueError("Wrong withheld ground picture")
        self.box = facts["box"]
        with Image.open(io.BytesIO(data)) as image:
            self.rgb = np.asarray(image.convert("RGB")).astype(float)

    def sample(self, lon, lat):
        west, south, east, north = self.box
        h, w = self.rgb.shape[:2]
        x = (lon - west) / (east - west) * w - 0.5
        y = (north - lat) / (north - south) * h - 0.5
        rgb = [
            map_coordinates(c, [y, x], order=1, mode="nearest")
            for c in self.rgb.transpose(2, 0, 1)
        ]
        inside = (lon > west) & (lon < east) & (lat > south) & (lat < north)
        return np.stack(rgb, -1), inside

    def apply(self, lon, lat, rgb, known):
        """Replace the atlas only where its own photograph is missing."""
        gap = known & (rgb.max(axis=-1) < DARK)
        if not gap.any():
            return
        colour, inside = self.sample(lon, lat)
        gap &= inside
        rgb[gap] = np.rint(colour[gap]).astype(rgb.dtype)


def main():
    # aerial and coast import this module, so only the command needs them.
    import aerial

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("cache", type=Path, help="Flight crops")
    parser.add_argument("sheets", type=Path, help="The aerial.py input cache")
    parser.add_argument("--fetch", action="store_true")
    parser.add_argument("--out", type=Path, default=ROOT)
    args = parser.parse_args()
    facts = record()
    # Two overlapping sheets with ground on both sides of the boundary set the tone.
    old, new = [], []
    for name in facts["photo_tone"]["sheets"]:
        ref = aerial.sources()[name]
        size = ref["pixels"]
        photo, _ = aerial.source(args.sheets, ref["url"], tuple(size), args.fetch)
        query = urllib.parse.parse_qs(urllib.parse.urlsplit(ref["url"]).query)
        box = [float(x) for x in query["bbox"][0].split(",")]
        rgb, seen, _ = flight(facts, args.cache, box, size, args.fetch)
        both = seen & ~blank(photo)
        old.append(rgb[both].astype(float))
        new.append(np.asarray(photo.convert("RGB"))[both].astype(float))
    facts["photo_tone"].update(match(np.concatenate(old), np.concatenate(new)))
    # Then match the statewide atlas at the road profiles' own samples.
    west, south, east, north = facts["box"]
    unit = aerial.profile._axes((south + north) / 2)
    size = [
        round((east - west) * unit[0] / facts["spacing_m"]),
        round((north - south) * unit[1] / facts["spacing_m"]),
    ]
    rgb, seen, used = flight(facts, args.cache, facts["box"], size, args.fetch)
    if not seen.all():
        raise ValueError(("flight does not cover the box", float(seen.mean())))
    plain = Colour.__new__(Colour)
    plain.box, plain.rgb = facts["box"], rgb.astype(float)
    old, new = [], []
    folder = aerial.DRIVE / "south"
    rows = {r["id"]: r for r in aerial.read(folder / "index.json")["segments"]}
    for name in facts["atlas_tone"]["sections"]:
        road = aerial.profile.unpack((folder / rows[name]["file"]).read_bytes())
        lon, lat = positions(road, aerial.profile._axes)
        colour, inside = plain.sample(lon, lat)
        packed = road["colors"]
        atlas = np.stack([packed >> 16 & 255, packed >> 8 & 255, packed & 255], -1)
        use = inside & (atlas.max(-1) >= DARK) & (road["cover"] != ord("O"))
        old.append(colour[use])
        new.append(atlas[use].astype(float))
    facts["atlas_tone"].update(match(np.concatenate(old), np.concatenate(new)))
    out = io.BytesIO()
    Image.fromarray(tone(rgb, facts["atlas_tone"])).save(
        out, "WEBP", quality=88, method=6
    )
    args.out.mkdir(parents=True, exist_ok=True)
    (args.out / facts["file"]).write_bytes(out.getvalue())
    facts.update(sha256=digest(out.getvalue()), pixels=size, sources=used)
    (args.out / "record.json").write_text(json.dumps(facts, indent=1) + "\n")
    print(size, len(out.getvalue()), facts["photo_tone"], facts["atlas_tone"])


def positions(road, axes):
    """Every profile sample in degrees. Neighbouring sections share a row, so
    each one uses its own latitude instead of a section's average."""
    a = np.radians(road["bearing"])[:, None]
    east, north = np.array([axes(float(x)) for x in road["lat"]]).T
    offsets = np.asarray(road["offsets"])[None, :]
    return (
        np.asarray(road["lon"])[:, None] + offsets * np.cos(a) / east[:, None],
        np.asarray(road["lat"])[:, None] - offsets * np.sin(a) / north[:, None],
    )


if __name__ == "__main__":
    main()
