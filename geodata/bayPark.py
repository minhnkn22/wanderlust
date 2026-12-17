"""Lovers Point Park. OpenStreetMap contributors, ODbL via OpenFreeMap z14."""

import json

from shapely import get_parts

from baySurvey import OUT, SCALE, TILES, metres, parts


def ring(g):
    return [metres(pt) for pt in g.exterior.coords[:-1]]


def extract():
    tile = TILES[6]  # 2643 / 6398
    center, _ = next(parts(tile, "poi", subclass="park", name="Lover's Point Park"))
    park = next(
        g for g, _ in parts(tile, "landcover", subclass="park") if g.contains(center)
    )
    result = dict(version=1, outline=ring(park), paths=[], steps=[], picnics=[])
    for g, props in parts(tile, "transportation", **{"class": "path"}):
        # Exclude the underground passage at the restaurant.
        if props.get("layer", 0) < 0:
            continue
        key = "steps" if props.get("subclass") == "steps" else "paths"
        for segment in get_parts(g.intersection(park)):
            if segment.length * SCALE >= 1:
                result[key].append([metres(pt) for pt in segment.coords])
    for layer, kind, key in [
        ("water", "swimming_pool", "pool"),
        ("landuse", "pitch", "volleyball"),
    ]:
        result[key] = ring(
            next(
                g
                for g, p in parts(tile, layer)
                if p.get("class") == kind and park.contains(g.centroid)
            )
        )
    for g, p in parts(tile, "poi"):
        if g.distance(park) * SCALE > 5 and p.get("name") != "Lover's Point":
            continue
        subtype = p.get("subclass")
        xy = metres(g.coords[0])
        if subtype == "picnic_site":
            result["picnics"].append(xy)
        elif subtype in ("viewpoint", "restaurant", "toilets"):
            result[subtype] = xy
        elif subtype == "bicycle_rental":
            result["rental"] = xy
        elif subtype == "parking" and p.get("name") == "Lover's Point":
            result["parking"] = xy
    for key in [
        "paths",
        "picnics",
        "viewpoint",
        "restaurant",
        "toilets",
        "parking",
        "rental",
    ]:
        if not result.get(key):
            raise ValueError(f"Missing Lovers Point feature {key}")
    return result


if __name__ == "__main__":
    data = extract()
    for key in ("outline", "paths", "steps", "picnics"):
        print(key, len(data[key]))
    (OUT / "bayPark.json").write_text(json.dumps(data, separators=(",", ":")) + "\n")
