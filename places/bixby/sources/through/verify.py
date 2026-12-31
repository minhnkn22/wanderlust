"""Check every profile package, image registration and shared survey offline."""

from collections import Counter
import io

import numpy as np
from PIL import Image

from aerial import DRIVE, HERE, LEGS, PLACE, digest, profile, read, region
from canopy import OUT, survey
import withheld


def missing_ground(road, image):
    """Share of the section with no colour in the profile or in its picture."""
    packed = road["colors"]
    land = road["cover"] != ord("O")
    dark = (packed >> 16 & 255 < withheld.DARK) & (packed >> 8 & 255 < withheld.DARK)
    dark &= packed & 255 < withheld.DARK
    paper = withheld.blank(image) & (np.asarray(image.getchannel("A")) > 24)
    return float((dark & land).mean()), float(paper.mean())


def verify():
    names, packets, lengths, errors, sizes = set(), set(), Counter(), [], []
    source = read(HERE / "imagery.json")
    for leg in LEGS:
        folder = DRIVE / leg
        index = read(folder / "index.json")
        end = 0.0
        for entry in index["segments"]:
            name = entry["id"]
            if name in names or entry["from_m"] != end:
                raise ValueError(("duplicate or gap", name))
            names.add(name)
            end = entry["to_m"]
            for key in ("file", "land", "photo"):
                prefix = "" if key == "file" else key + "_"
                file = folder / entry[key]
                if file.name != entry[key] or file in packets:
                    raise ValueError(("unsafe or duplicate file", name))
                packets.add(file)
                raw = file.read_bytes()
                sha = digest(raw)
                if (
                    sha != entry[prefix + "sha256"]
                    or len(raw) != entry[prefix + "bytes"]
                    or sha[:16] not in file.name
                ):
                    raise ValueError(("stale packet", file))
                lengths[key] += len(raw)
            road = profile.unpack((folder / entry["file"]).read_bytes())
            url, size, box, error = region(road)
            ref = source["sheets"][name]
            if (
                url != ref["url"]
                or list(size) != ref["pixels"]
                or box != entry["photo_frame"]
            ):
                raise ValueError(("wrong geographical frame", name))
            errors.append(error)
            with Image.open(io.BytesIO(raw)) as image:
                if image.size != size or image.mode != "RGBA":
                    raise ValueError(("size or mask", name))
                bare, paper = missing_ground(road, image)
                if bare > 0.01 or paper > 0.001:
                    raise ValueError(("ground without colour", name, bare, paper))
                channel = np.asarray(image.getchannel("A"))
                if (
                    np.max(channel) < 128
                    or np.any(channel[[0, -1]])
                    or np.any(channel[:, [0, -1]])
                ):
                    raise ValueError(("missing cover or hard edge", name))
                positions = (road["points"][:, [0, 2]] - box[:2]) / box[2:] * size
                px, pz = np.floor(positions).astype(int).T
                if np.max(channel[pz, px]) > 0:
                    raise ValueError(("photographed traffic over pavement", name))
            sizes.append(len(raw))
        if abs(index["distance_m"] - end) > 0.01:
            raise ValueError(("length", leg))
        for f in folder.glob("*.rgb"):
            if f not in packets:
                raise ValueError(("unreferenced image", f.name))
    withheld.Colour()
    if set(source["sheets"]) != names:
        raise ValueError("unexpected or missing source")
    print(
        len(names),
        "sections across",
        len(LEGS),
        "profiles",
        len(packets),
        "verified packets",
    )
    print("Packet bytes", dict(lengths))
    print(
        "Image median",
        int(np.median(sizes)),
        "largest",
        max(sizes),
        "maximum projection error in metres",
        round(max(errors), 4),
    )
    book = read(OUT / "cover.json")
    if book["fixed"] != survey(DRIVE / "south"):
        raise ValueError("moved laser crowns")
    pool = read(OUT / "planting.json")["plants"]
    if set(pool) != set(book["kinds"]):
        raise ValueError("wrong grove")
    types = Counter()
    for part, trees in book["fixed"].items():
        if part not in names:
            raise ValueError("no section " + part)
        for kind, x, z, turn, high, wide in trees:
            if (
                kind not in pool
                or not np.all(np.isfinite([x, z, turn, high, wide]))
                or min(high, wide) <= 0
            ):
                raise ValueError("bad tree")
            types[kind] += 1
    print(
        "Surveyed crown candidates before grounding", sum(types.values()), dict(types)
    )
    master = PLACE.parents[1] / "godot/regions/malibu_road"
    for name in ("worn.json", "worn.webp"):
        local = name + ".bin" if name.endswith("webp") else name
        if (master / name).read_bytes() != (
            PLACE / "game/data/story/malibu_road" / local
        ).read_bytes():
            raise ValueError("pavement survey differs from source")
    print("THROUGH INPUTS OK")


if __name__ == "__main__":
    verify()
