"""Register USGS orthoimagery to the California profiles, one local frame per section.

The delivery image is an optional ground colour layer. The distance to the highway
sets its coverage near the lane. Heading and elevation still come from the survey.
"""

import argparse
import datetime
from functools import lru_cache
import hashlib
import io
import json
from pathlib import Path
import sys
import urllib.parse
import urllib.request

import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import distance_transform_edt

HERE = Path(__file__).resolve().parent
PLACE = HERE.parents[1]
sys.path.insert(0, str(PLACE / "atum"))
from tools.landscape import profile  # noqa: E402
from tools.measuring.network import patiently  # noqa: E402
import withheld  # noqa: E402

SERVICE = "https://basemap.nationalmap.gov/arcgis/rest/services/USGSImageryOnly/MapServer/export"
DRIVE = PLACE / "game/data/through"
LEGS = ("south", "north", "central", "city")
MAX_AXIS = 2048
PAD = 1200
STEP = 3.0
CREDIT = "Map services and data available from U.S. Geological Survey, National Geospatial Program."
TERMS = "https://www.usgs.gov/faqs/what-are-terms-uselicensing-map-services-and-data-national-map"


def read(path):
    return json.loads(path.read_text())


def digest(data):
    return hashlib.sha256(data).hexdigest()


@lru_cache(maxsize=1)
def sources():
    records = HERE / "imagery.json"
    return read(records)["sheets"] if records.is_file() else {}


def region(road):
    """An exact angular box in WGS84 and its metric rect in this section's local plane."""
    xy = road["points"][:, [0, 2]].astype(float)
    lon, lat = road["lon"].mean(), road["lat"].mean()
    east, north = profile._axes(lat)
    centre = 0.5 * (xy.max(0) + xy.min(0))
    x0, z0 = centre - xy.mean(0)
    u, v = lon + x0 / east, lat - z0 / north
    sx, sz = np.ptp(xy, axis=0) + 2 * PAD
    degrees = max(STEP / north, sx / east / MAX_AXIS, sz / north / MAX_AXIS)
    width, height = (round(sx / (east * degrees)), round(sz / (north * degrees)))
    a, b = width * degrees / 2, height * degrees / 2
    rect = [centre[0] - east * a, centre[1] - north * b, 2 * east * a, 2 * north * b]
    box = [u - a, v - b, u + a, v + b]
    # Check the approximation at every lane sample against the double-precision route.
    georef = (
        np.column_stack(((road["lon"] - u) * east, (v - road["lat"]) * north)) + centre
    )
    error = float(np.max(np.linalg.norm(xy - georef, axis=1)))
    if error > 1.8:
        raise ValueError(("registration residual (m)", road["id"], error))
    # A later road fit can move a vertex without changing the coverage.
    # Reuse the geographic crop, recomputing its local frame, instead of
    # requesting the same public map again for a rounding difference.
    saved = sources().get(road["id"])
    if saved:
        query = urllib.parse.parse_qs(urllib.parse.urlsplit(saved["url"]).query)
        original = np.array([float(n) for n in query["bbox"][0].split(",")])
        pixels = tuple(int(n) for n in query["size"][0].split(","))
        if (
            len(original) == 4
            and len(pixels) == 2
            and min(pixels) > 0
            and max(pixels) <= MAX_AXIS
            and np.max(np.abs((original - box) * [east, north, east, north])) < 10.0
        ):
            west, south, right, top = original
            mean_x, mean_z = xy.mean(0)
            rect = [
                mean_x + (west - lon) * east,
                mean_z + (lat - top) * north,
                (right - west) * east,
                (top - south) * north,
            ]
            box = original
            width, height = pixels
    query = dict(
        bbox=",".join(f"{x:.12f}" for x in box),
        bboxSR=4326,
        imageSR=4326,
        size=f"{width},{height}",
        format="jpg",
        f="image",
    )
    return (
        SERVICE + "?" + urllib.parse.urlencode(query),
        (width, height),
        [round(float(x), 5) for x in rect],
        error,
    )


def source(cache, url, size, fetch):
    cache.mkdir(parents=True, exist_ok=True)
    target = cache / (digest(url.encode()) + ".jpg")

    def check(data):
        if not data.startswith(b"\xff\xd8") or not data.endswith(b"\xff\xd9"):
            raise OSError("incomplete map service response")
        image = Image.open(io.BytesIO(data))
        if image.size != size:
            raise OSError("unexpected raster size")
        image.load()
        if image.convert("L").getextrema()[1] < 35:
            raise OSError("empty orthoimage")
        return image

    def download():
        req = urllib.request.Request(
            url, headers={"User-Agent": "Atum World terrain build"}
        )
        with urllib.request.urlopen(req, timeout=70) as r:
            data = r.read(12 * 1024 * 1024)
        check(data)
        return data

    if not target.exists():
        if not fetch:
            raise FileNotFoundError(target)
        data = patiently(download, url, 3)
        target.write_bytes(data)
    data = target.read_bytes()
    return check(data), digest(data)


def layer(image, road, rect, real=None):
    w, h = image.size
    # Belt with fading edges along the two shoulders. Keep the actual road,
    # moving cars and cast shadows free of their counterparts in the photograph.
    metres = np.array(rect[2:]) / np.array([w, h])
    path = np.rint((road["points"][:, [0, 2]] - rect[:2]) / metres - 0.5).astype(int)
    mask = Image.new("L", (w, h), 1)
    ImageDraw.Draw(mask).line([tuple(point) for point in path], 0)
    distance = distance_transform_edt(np.asarray(mask), sampling=metres[::-1])
    alpha = np.clip((distance - 13.0) / 38.0, 0.0, 1.0)
    x, z = (
        np.minimum(np.arange(w), np.arange(w)[::-1]),
        np.minimum(np.arange(h), np.arange(h)[::-1]),
    )
    alpha *= np.minimum(
        np.clip(x * metres[0] / 190, 0.0, 1.0),
        np.clip(z[:, None] * metres[1] / 190, 0.0, 1.0),
    )
    # The renderer owns the ocean. Avoid blue colour bleeding into small
    # headlands where a three-metre photo meets the sparser terrain profile.
    red, green, blue = np.asarray(image.convert("RGB"), dtype=np.float32).transpose(
        2, 0, 1
    )
    water = (blue > green * 1.035) & (blue > red * 1.27)
    alpha[water] = 0
    # A gap in the photograph shows the ground's own colour, never white paper.
    if real is not None and not real.all():
        alpha *= np.clip(distance_transform_edt(real, sampling=metres[::-1]) / 45, 0, 1)
    image.putalpha(Image.fromarray(np.rint(255 * alpha).astype("uint8")))
    out = io.BytesIO()
    image.save(out, "WEBP", quality=78, method=4)
    return out.getvalue()


def prepare(folder, entry, cache, out, fetch):
    road = profile.unpack((folder / entry["file"]).read_bytes())
    url, size, rect, error = region(road)
    photo, master = source(cache, url, size, fetch)
    query = urllib.parse.parse_qs(urllib.parse.urlsplit(url).query)
    box = [float(n) for n in query["bbox"][0].split(",")]
    metres = [rect[3] / size[1], rect[2] / size[0]]
    photo, real, extra = withheld.mend(photo, box, metres, cache, fetch)
    packet = layer(photo, road, rect, real)
    sha = digest(packet)
    name = entry["id"] + "-" + sha[:16] + ".rgb"
    (out / name).write_bytes(packet)
    row = dict(photo=name, photo_bytes=len(packet), photo_sha256=sha, photo_frame=rect)
    record = dict(url=url, sha256=master, pixels=size, residual_m=round(error, 3))
    if extra:
        record["withheld"] = extra
    return row, record


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("cache", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument(
        "--fetch",
        action="store_true",
        help="Fetch any missing sheets from The National Map",
    )
    parser.add_argument("--only", nargs="*", help="Small trial, by section id")
    parser.add_argument(
        "--plan", action="store_true", help="Check all registration errors offline"
    )
    cfg = parser.parse_args()
    refs = dict(
        credit=CREDIT,
        terms=TERMS,
        provider="USGSImageryOnly, including USDA NAIP",
        retrieved=str(datetime.date.today()),
        sheets={},
    )
    errors, failed = [], []
    for leg in LEGS:
        out = cfg.output / leg
        folder = DRIVE / leg
        index = read(folder / "index.json")
        if not cfg.plan:
            out.mkdir(parents=True, exist_ok=True)
        for row in index["segments"]:
            name = row["id"]
            if cfg.only and name not in cfg.only:
                continue
            if cfg.plan:
                errors.append(
                    region(profile.unpack((folder / row["file"]).read_bytes()))[-1]
                )
                continue
            try:
                data, record = prepare(folder, row, cfg.cache, out, cfg.fetch)
            except OSError as exc:
                print("Error", name, exc, flush=True)
                failed.append(name)
                continue
            refs["sheets"][name] = record
            row.update(data)
            print(name, data["photo_bytes"], record["residual_m"], flush=True)
        if not cfg.plan:
            (out / "index.json").write_text(
                json.dumps(index, sort_keys=True, separators=(",", ":")) + "\n"
            )
    if cfg.plan:
        print(len(errors), "frames, maximum error in metres", max(errors))
    else:
        (cfg.output / "imagery.json").write_text(json.dumps(refs, indent=1) + "\n")
    if failed:
        raise SystemExit("Incomplete sheets: " + ", ".join(failed))


if __name__ == "__main__":
    main()
