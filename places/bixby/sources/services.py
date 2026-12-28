#!/usr/bin/env python3
"""Fetch and project Highway 1 service stops along the 15 stretches in road.json.

Source: OpenStreetMap via Overpass API (ODbL 1.0, https://www.openstreetmap.org/copyright).
Covers charging stations, fuel stops, restrooms, restaurants, cafes, fast food, convenience/general
stores, bakeries, hotels/motels/lodges/campgrounds, and drinking water.
Real commercial brand and business names are replaced with invented coastal names; coordinates are
projected into each stretch's local WGS84 tangent frame (matching tools/streets/town.py Plane).
Optional --drop-file filters out stops that fail Parking.turnout() on the real stretch network/ground.
"""
import argparse
import datetime
import hashlib
import json
import math
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ROAD_JSON = ROOT / "game/data/road.json"
DEFAULT_STRETCHES = ROOT / "game/data/stretches"
MAIN_STRETCHES = Path.home() / "wanderlust/places/bixby/game/data/stretches"
RAW_JSON = ROOT / "sources/road/services_overpass.json"
DROPPED_JSON = ROOT / "sources/road/services_dropped.json"
OUT_JSON = ROOT / "game/data/services.json"
OVERPASS = "https://overpass-api.de/api/interpreter"

# Clean invented coastal names per stretch & amenity kind (never real brands or business names).
STRETCH_TITLES = {
    "bixby": "Bixby Creek",
    "little_sur": "Little Sur",
    "point_sur": "Point Sur",
    "molera": "Molera Flats",
    "big_sur": "Big Sur Valley",
    "nepenthe": "Ventana Ridge",
    "partington": "Partington Cove",
    "mcway": "McWay Terrace",
    "esalen": "Hot Springs Point",
    "big_creek": "Big Creek",
    "gamboa": "Gamboa Bluff",
    "lucia": "Lucia Overlook",
    "kirk_creek": "Kirk Creek",
    "pacific_valley": "Pacific Valley",
    "plaskett": "Plaskett Creek",
}

KIND_LABELS = {
    "charge": "Coastline Charge",
    "fuel": "Redwood Fuel",
    "restroom": "Restroom",
    "cafe": "Fogline Cafe",
    "food": "Coastline Kitchen",
    "market": "Highway Market",
    "lodging": "Cypress Lodge",
    "camp": "Pine Camp",
    "water": "Trailhead Water",
}

# Service capabilities and prices (cents) aligned with journey.json trip items and rest room_rate.
KIND_SERVICES = {
    "charge": (["charge"], {}),
    "fuel": (["fuel"], {}),
    "restroom": (["restroom"], {}),
    "cafe": (["cafe", "food", "water"], {"food": 875, "water": 175}),
    "food": (["food", "water"], {"food": 875, "water": 175}),
    "market": (["market", "food", "water"], {"food": 225, "water": 175}),
    "lodging": (["lodging"], {"rest_short": 1800, "rest_long": 5400}),
    "camp": (["lodging"], {"rest_short": 1200, "rest_long": 3200}),
    "water": (["water"], {"water": 0}),
}

PRIO = {
    "charge": 0,
    "fuel": 1,
    "restroom": 2,
    "cafe": 3,
    "food": 4,
    "market": 5,
    "lodging": 6,
    "camp": 7,
    "water": 8,
}


def project(lat0, lon0, lat, lon):
    s = math.sin(math.radians(lat0))
    a, e = 6378137.0, 0.00669437999014
    north = math.radians(a * (1.0 - e) / (1.0 - e * s * s) ** 1.5)
    east = math.radians(a / math.sqrt(1.0 - e * s * s)) * math.cos(math.radians(lat0))
    return ((lon - lon0) * east, (lat0 - lat) * north)


def classify(tags):
    am = tags.get("amenity", "")
    sh = tags.get("shop", "")
    tu = tags.get("tourism", "")
    if am == "charging_station":
        return "charge"
    if am == "fuel":
        return "fuel"
    if am == "toilets":
        return "restroom"
    if am == "cafe":
        return "cafe"
    if am in ("restaurant", "fast_food"):
        return "food"
    if sh in ("convenience", "general", "bakery"):
        return "market"
    if tu in ("hotel", "motel", "lodge"):
        return "lodging"
    if tu == "camp_site":
        return "camp"
    if am == "drinking_water":
        return "water"
    return None


def load_stretches(stretches_dir: Path):
    road = json.loads(ROAD_JSON.read_text())
    stretches = []
    for row in road:
        sid = row["id"]
        tpath = stretches_dir / sid / "town/town.json"
        if not tpath.is_file() and MAIN_STRETCHES.is_dir():
            tpath = MAIN_STRETCHES / sid / "town/town.json"
        if tpath.is_file():
            td = json.loads(tpath.read_text())
            lat0, lon0 = float(td["latitude"]), float(td["longitude"])
        else:
            b = row["box"]
            lat0, lon0 = (b[0] + b[2]) * 0.5, (b[1] + b[3]) * 0.5
        stretches.append({
            "id": sid,
            "lat0": lat0,
            "lon0": lon0,
            "own": row["own"],
            "box": row["box"],
        })
    return stretches


def build_query(stretches):
    south = min(s["box"][0] for s in stretches)
    west = min(s["box"][1] for s in stretches)
    north = max(s["box"][2] for s in stretches)
    east = max(s["box"][3] for s in stretches)
    bbox = f"{south:.6f},{west:.6f},{north:.6f},{east:.6f}"
    return (
        f"[out:json][timeout:45];("
        f'nwr[amenity~"^(charging_station|fuel|toilets|restaurant|cafe|fast_food|drinking_water)$"]({bbox});'
        f'nwr[shop~"^(convenience|general|bakery)$"]({bbox});'
        f'nwr[tourism~"^(hotel|motel|lodge|camp_site)$"]({bbox});'
        f");out center;"
    )


def merge_prices(dst: dict, src: dict) -> None:
    for k, v in src.items():
        if k not in dst or v < dst[k]:
            dst[k] = v


def main():
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--fetch", action="store_true", help="Re-fetch raw OSM data from Overpass API")
    ap.add_argument("--raw", type=Path, default=RAW_JSON, help="Path to cached raw Overpass JSON")
    ap.add_argument("--stretches", type=Path, default=DEFAULT_STRETCHES, help="Folder of Highway 1 stretches")
    ap.add_argument("--drop-file", type=Path, default=None, help="JSON list/dict of unreachable stop IDs to drop")
    ap.add_argument("--out", type=Path, default=OUT_JSON, help="Output services.json path")
    args = ap.parse_args()

    stretches = load_stretches(args.stretches)
    query = build_query(stretches)

    if args.fetch or not args.raw.is_file():
        req = urllib.request.Request(
            OVERPASS,
            data=("data=" + urllib.parse.quote(query)).encode("utf-8"),
            headers={"User-Agent": "wanderlust-services/1.0"},
        )
        with urllib.request.urlopen(req, timeout=45) as resp:
            raw_bytes = resp.read()
        args.raw.parent.mkdir(parents=True, exist_ok=True)
        args.raw.write_bytes(raw_bytes)
    else:
        raw_bytes = args.raw.read_bytes()

    digest = hashlib.sha256(raw_bytes).hexdigest()
    elements = json.loads(raw_bytes.decode("utf-8")).get("elements", [])

    # Assign each OSM amenity to the stretch whose `own` rectangle contains its projected point.
    candidates = []
    for el in elements:
        tags = el.get("tags", {})
        kind = classify(tags)
        if not kind:
            continue
        lat = el.get("lat") if "lat" in el else el.get("center", {}).get("lat")
        lon = el.get("lon") if "lon" in el else el.get("center", {}).get("lon")
        if lat is None or lon is None:
            continue
        best = None
        for st in stretches:
            x, z = project(st["lat0"], st["lon0"], float(lat), float(lon))
            ox0, oz0, ox1, oz1 = st["own"]
            if ox0 <= x <= ox1 and oz0 <= z <= oz1:
                d2 = x * x + z * z
                if best is None or d2 < best[0]:
                    best = (d2, st["id"], x, z)
        if best is None:
            continue
        _, sid, x, z = best
        candidates.append({
            "stretch": sid,
            "kind": kind,
            "osm": f"{el['type']}/{el['id']}",
            "lat": round(float(lat), 6),
            "lon": round(float(lon), 6),
            "at": [round(x, 2), round(z, 2)],
        })

    # Sort deterministically north-to-south by stretch order, then kind priority, then OSM id.
    order = {s["id"]: i for i, s in enumerate(stretches)}
    candidates.sort(key=lambda r: (order[r["stretch"]], PRIO[r["kind"]], r["osm"]))

    # Cluster nearby stops: 45 m for general amenities/plazas, 120 m for adjacent camp_site pitches.
    stops = []
    per_stretch_kind = {}
    for c in candidates:
        kind = c["kind"]
        svcs, prices = KIND_SERVICES[kind]
        merged = False
        for existing in stops:
            if existing["stretch"] != c["stretch"]:
                continue
            dx = existing["at"][0] - c["at"][0]
            dz = existing["at"][1] - c["at"][1]
            dist = math.hypot(dx, dz)
            cluster_r = 120.0 if (kind == "camp" and existing["_kind"] == "camp") else 45.0
            if dist < cluster_r:
                for sv in svcs:
                    if sv not in existing["services"]:
                        existing["services"].append(sv)
                if prices:
                    merge_prices(existing["prices"], prices)
                if c["osm"] not in existing["osm"]:
                    existing["osm"].append(c["osm"])
                merged = True
                break
        if merged:
            continue
        sid = c["stretch"]
        key = (sid, kind)
        idx = per_stretch_kind.get(key, 0) + 1
        per_stretch_kind[key] = idx
        place_title = STRETCH_TITLES.get(sid, sid.replace("_", " ").title())
        label = KIND_LABELS[kind]
        suffix = f" {idx}" if idx > 1 else ""
        if kind == "restroom":
            name = f"{place_title} Restroom{suffix}"
        else:
            name = f"{place_title} · {label}{suffix}"
        entry = {
            "id": f"{sid}_{kind}_{idx}",
            "name": name,
            "stretch": sid,
            "at": c["at"],
            "lat": c["lat"],
            "lon": c["lon"],
            "services": list(svcs),
            "radius": 28.0,
            "osm": [c["osm"]],
            "_kind": kind,
            "prices": dict(prices),
        }
        stops.append(entry)

    # Apply optional pull-up reachability drop list (produced by Parking.turnout validation).
    dropped_ids = set()
    if args.drop_file and args.drop_file.is_file():
        drop_data = json.loads(args.drop_file.read_text())
        if isinstance(drop_data, dict):
            dropped_ids = {row["id"] for row in drop_data.get("dropped", [])}
        elif isinstance(drop_data, list):
            dropped_ids = {row["id"] if isinstance(row, dict) else str(row) for row in drop_data}

    final_stops = []
    for s in stops:
        if s["id"] in dropped_ids:
            continue
        s.pop("_kind", None)
        if not s["prices"]:
            s.pop("prices", None)
        final_stops.append(s)

    out = {
        "version": 1,
        "source": OVERPASS,
        "query": query,
        "taken": datetime.date.today().isoformat(),
        "sha256": digest,
        "credit": "© OpenStreetMap contributors",
        "licence": "Open Database License 1.0, https://www.openstreetmap.org/copyright",
        "about": (
            "Charging stations, fuel stops, restrooms, cafes, restaurants, markets, lodging/camps, "
            "and drinking water projected into the 15 Highway 1 stretches from OpenStreetMap and "
            "filtered for drivable pull-up access; real commercial brand and business names replaced "
            "with invented coastal names."
        ),
        "stops": final_stops,
    }
    args.out.write_text(json.dumps(out, indent=2) + "\n")
    print(f"Wrote {len(final_stops)} service stops ({len(stops) - len(final_stops)} dropped) across {len(set(s['stretch'] for s in final_stops))} stretches to {args.out}")
    for s in final_stops:
        print(f"  {s['stretch']:15s} {s['id']:26s} {str(s['services']):32s} {s['name']:36s} at={s['at']}")


if __name__ == "__main__":
    main()
