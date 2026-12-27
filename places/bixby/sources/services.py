#!/usr/bin/env python3
"""Fetch and project charging, fuel, and restroom service stops along the 15 stretches in road.json.

Source: OpenStreetMap via Overpass API (ODbL 1.0, https://www.openstreetmap.org/copyright).
Real commercial brand names are replaced with invented coastal names; coordinates are projected
into each stretch's local WGS84 tangent frame (matching tools/streets/town.py Plane).
"""
import datetime
import hashlib
import json
import math
import sys
import urllib.parse
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
ROAD_JSON = ROOT / "game/data/road.json"
STRETCHES_DIR = ROOT / "game/data/stretches"
OUT_JSON = ROOT / "game/data/services.json"
OVERPASS = "https://overpass-api.de/api/interpreter"

# Clean invented coastal names per stretch & amenity kind (never real brands).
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
    "charge": ("Coastline Charge", "EV fast charger"),
    "fuel": ("Redwood Fuel", "Roadside fuel"),
    "restroom": ("Coastal Restroom", "Public restroom"),
}


def project(lat0, lon0, lat, lon):
    s = math.sin(math.radians(lat0))
    a, e = 6378137.0, 0.00669437999014
    north = math.radians(a * (1.0 - e) / (1.0 - e * s * s) ** 1.5)
    east = math.radians(a / math.sqrt(1.0 - e * s * s)) * math.cos(math.radians(lat0))
    return ((lon - lon0) * east, (lat0 - lat) * north)


def load_stretches():
    road = json.loads(ROAD_JSON.read_text())
    stretches = []
    for row in road:
        sid = row["id"]
        tpath = STRETCHES_DIR / sid / "town/town.json"
        if tpath.is_file():
            # Read only header fields without parsing giant slope arrays unnecessarily.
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


def main():
    stretches = load_stretches()
    south = min(s["box"][0] for s in stretches)
    west = min(s["box"][1] for s in stretches)
    north = max(s["box"][2] for s in stretches)
    east = max(s["box"][3] for s in stretches)
    bbox = f"{south:.6f},{west:.6f},{north:.6f},{east:.6f}"
    query = f'[out:json][timeout:45];(nwr[amenity~"^(charging_station|fuel|toilets)$"]({bbox}););out center;'

    req = urllib.request.Request(
        OVERPASS,
        data=("data=" + urllib.parse.quote(query)).encode("utf-8"),
        headers={"User-Agent": "wanderlust-services/1.0"},
    )
    with urllib.request.urlopen(req, timeout=45) as resp:
        raw_bytes = resp.read()
    digest = hashlib.sha256(raw_bytes).hexdigest()
    elements = json.loads(raw_bytes.decode("utf-8")).get("elements", [])

    # Assign each OSM amenity to the stretch whose `own` rectangle contains its projected point.
    candidates = []
    for el in elements:
        tags = el.get("tags", {})
        am = tags.get("amenity", "")
        if am == "charging_station":
            kind = "charge"
        elif am == "fuel":
            kind = "fuel"
        elif am == "toilets":
            kind = "restroom"
        else:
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
                # Prefer closer to stretch centre if own boxes touch.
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
    prio = {"charge": 0, "fuel": 1, "restroom": 2}
    candidates.sort(key=lambda r: (order[r["stretch"]], prio[r["kind"]], r["osm"]))

    # Cluster nearby stops (< 45 m in the same stretch) so a plaza with fuel + restroom or multi-stall bathhouse is one stop.
    stops = []
    per_stretch_kind = {}
    for c in candidates:
        merged = False
        for existing in stops:
            if existing["stretch"] != c["stretch"]:
                continue
            dx = existing["at"][0] - c["at"][0]
            dz = existing["at"][1] - c["at"][1]
            if math.hypot(dx, dz) < 45.0:
                if c["kind"] not in existing["services"]:
                    existing["services"].append(c["kind"])
                if c["osm"] not in existing["osm"]:
                    existing["osm"].append(c["osm"])
                merged = True
                break
        if merged:
            continue
        sid = c["stretch"]
        kind = c["kind"]
        key = (sid, kind)
        idx = per_stretch_kind.get(key, 0) + 1
        per_stretch_kind[key] = idx
        place_title = STRETCH_TITLES.get(sid, sid.replace("_", " ").title())
        brand_prefix = KIND_LABELS[kind][0]
        suffix = f" {idx}" if idx > 1 else ""
        if kind == "charge":
            name = f"{place_title} · {brand_prefix}{suffix}"
        elif kind == "fuel":
            name = f"{place_title} · {brand_prefix}{suffix}"
        else:
            name = f"{place_title} Restroom{suffix}"
        stops.append({
            "id": f"{sid}_{kind}_{idx}",
            "name": name,
            "stretch": sid,
            "at": c["at"],
            "lat": c["lat"],
            "lon": c["lon"],
            "services": [kind],
            "radius": 28.0,
            "osm": [c["osm"]],
        })

    out = {
        "version": 1,
        "source": OVERPASS,
        "query": query,
        "taken": datetime.date.today().isoformat(),
        "sha256": digest,
        "credit": "© OpenStreetMap contributors",
        "licence": "Open Database License 1.0, https://www.openstreetmap.org/copyright",
        "about": "Charging stations, fuel stops, and public restrooms projected into the 15 Highway 1 stretches from OpenStreetMap; commercial brand names replaced with invented coastal names.",
        "stops": stops,
    }
    OUT_JSON.write_text(json.dumps(out, indent=2) + "\n")
    print(f"Wrote {len(stops)} service stops across {len(set(s['stretch'] for s in stops))} stretches to {OUT_JSON}")
    for s in stops:
        print(f"  {s['stretch']:15s} {str(s['services']):26s} {s['name']:36s} at={s['at']} osm={s['osm']}")


if __name__ == "__main__":
    main()
