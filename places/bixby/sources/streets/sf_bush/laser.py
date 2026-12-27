"""The laser survey of the blocks round 775 Bush Street as two sheets of 0.5 m: bare ground, and the top of what stands.

    python3 laser.py ATUM WORK        # ATUM is a checkout of Atum World, WORK a scratch folder: writes WORK/laser.npz

USGS 3DEP, CA_SanFrancisco_1_B23 (2023, public domain), read by Atum World's tools/measuring/lidar.py in four parts so
that no part holds more than a few million points. Metres east (x) and south (z) of 37.79025 N, 122.4098 W, the middle
of the map's box, as tools/streets has them. Heights in metres over NAVD88.
`ground` is the mean of the points that the survey calls ground (class 2), `low` their lowest, `top` the highest first
return that is no noise, `count` how many ground points a cell has. Cells without any are NaN.
"""
import math, subprocess, sys
from pathlib import Path
import numpy as np

SURVEY = "https://s3-us-west-2.amazonaws.com/usgs-lidar-public/CA_SanFrancisco_1_B23"
SOUTH, WEST, NORTH, EAST = 37.7883, -122.4122, 37.7922, -122.4074
LAT, LON = (SOUTH + NORTH) / 2, (WEST + EAST) / 2
STEP = 0.5


def plane():
    s = math.sin(math.radians(LAT)); a, e = 6378137.0, 0.00669437999014
    return math.radians(a / math.sqrt(1 - e * s * s)) * math.cos(math.radians(LAT)), math.radians(a * (1 - e) / (1 - e * s * s) ** 1.5)


def main(atum, work):
    work = Path(work); work.mkdir(parents=True, exist_ok=True)
    east, north = plane()
    x0, z0 = (WEST - LON) * east, (LAT - NORTH) * north
    w, h = int(math.ceil((EAST - WEST) * east / STEP)), int(math.ceil((NORTH - SOUTH) * north / STEP))
    total, count = np.zeros((h, w)), np.zeros((h, w), "i4")
    low, top = np.full((h, w), np.inf), np.full((h, w), -np.inf)
    mid_lon, mid_lat = LON, LAT
    for i, (a, b, c, d) in enumerate(((WEST, SOUTH, mid_lon, mid_lat), (mid_lon, SOUTH, EAST, mid_lat), (WEST, mid_lat, mid_lon, NORTH), (mid_lon, mid_lat, EAST, NORTH))):
        part = work / f"part{i}.npz"
        if not part.exists():
            subprocess.run([sys.executable, str(Path(atum) / "tools/measuring/lidar.py"), SURVEY, str(part), "--box", str(a), str(b), str(c), str(d)], check=True)
        p = np.load(part)
        col = np.floor(((p["lon"] - LON) * east - x0) / STEP).astype(int); row = np.floor(((LAT - p["lat"]) * north - z0) / STEP).astype(int)
        ok = (col >= 0) & (col < w) & (row >= 0) & (row < h)
        z, kind, nth = p["z"], p["kind"], p["nth"]
        g = ok & (kind == 2)
        np.add.at(total, (row[g], col[g]), z[g]); np.add.at(count, (row[g], col[g]), 1); np.minimum.at(low, (row[g], col[g]), z[g])
        t = ok & (nth == 1) & (kind != 7) & (kind != 18)
        np.maximum.at(top, (row[t], col[t]), z[t])
        print(part.name, len(z), "points,", int(g.sum()), "ground", flush=True)
    ground = np.where(count > 0, total / np.maximum(count, 1), np.nan)
    np.savez_compressed(work / "laser.npz", ground=ground.astype("f4"), low=np.where(np.isfinite(low), low, np.nan).astype("f4"), top=np.where(np.isfinite(top), top, np.nan).astype("f4"), count=count.astype("u2"),
                        at=np.array([x0, z0]), step=STEP, origin=np.array([LON, LAT]), metres=np.array([east, north]))
    print("ground in", round(float((count > 0).mean()) * 100), "% of", w, "by", h, "cells")


if __name__ == "__main__": main(*sys.argv[1:3])
