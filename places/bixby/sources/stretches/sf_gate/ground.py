"""The ground of Fort Point, dry and under water, for tools/streets: python3 -I ground.py WORK map

Dry land is the laser's own (WORK/place.npz of grid.py, USGS 3DEP CA_SanFrancisco_1_B23, flown at a tide of about
-0.3 m NAVD88, so the shore is seen nearly to mean lower low water). Below roofs and the bridge's approach it is laid
smoothly through the ground around. The bed is CoNED of the USGS (2017, 1 m, read every 4 m once into WORK/bed.npz)
where it knows any, 62 % of the box; the rest, mostly the deep channel that nobody sees the floor of, deepens from
the nearest known bed or shore by 0.15 m a metre down to -22 m (inferred).

Writes map/deck.png, where the bridge's road lies over the ground, and map/heights.npz as tools/measuring/ground.py would, every 2 m in the town's own frame (metres east and south of
the middle of the map's box, rows from north to south), and WORK/fine.npz, the same every 0.5 m in the place's frame
for what is built by hand. Needs numpy, scipy, and rasterio for the bed.
"""
import json, math, os, sys
import numpy as np
from scipy import ndimage

WORK, MAP = sys.argv[1], sys.argv[2]
CONED = "/vsicurl/https://noaa-nos-coastal-lidar-pds.s3.amazonaws.com/dem/CA_Central_CoNED_DEM_2017_8657/CA_Central_CoNED_DEM_2017_m8657_EPSG-3717.vrt"
got = np.load(os.path.join(WORK, "place.npz"))
LON, LAT, EAST, NORTH, X0, N0, CELL = got["frame"].tolist()
ground, top, kind = got["ground"].astype(float), got["top"], got["kind"]
H, W = ground.shape


def bed_model():
    """CoNED on a grid of 4 m over the place, NaN where it knows nothing."""
    path = os.path.join(WORK, "bed.npz")
    if os.path.exists(path): return np.load(path)["bed"]
    import rasterio
    from rasterio.warp import transform
    from rasterio.windows import from_bounds
    gx, gn = np.meshgrid(np.arange(X0, X0 + W * CELL + 1, 4.0), np.arange(N0, N0 + H * CELL + 1, 4.0))
    with rasterio.open(CONED) as src:
        px, py = transform("EPSG:4326", src.crs, (LON + gx / EAST).ravel().tolist(), (LAT + gn / NORTH).ravel().tolist())
        px, py = np.array(px), np.array(py)
        w = from_bounds(px.min() - 5, py.min() - 5, px.max() + 5, py.max() + 5, src.transform)
        a, t = src.read(1, window=w, boundless=True, fill_value=-9999), src.window_transform(w)
        v = a[((py - t.f) / t.e).astype(int), ((px - t.c) / t.a).astype(int)].astype("f4")
        v[(v < -1000) | (v > 9000)] = np.nan
    np.savez_compressed(path, bed=v.reshape(gx.shape))
    return v.reshape(gx.shape)


def laid(values, known, where, reaches):
    """Values laid smoothly from where they are known into `where`, widening until each cell has some."""
    out, has = np.where(known, values, 0.0), known.copy()
    for reach in reaches:
        a = ndimage.gaussian_filter(np.where(has, out, 0.0), reach / CELL, mode="nearest")
        b = ndimage.gaussian_filter(has.astype(float), reach / CELL, mode="nearest")
        more = where & ~has & (b > 0.02)
        out[more] = a[more] / b[more]; has |= more
    return out, has


# Land is the one body of ground that the survey called so, closed over 3 m and with its roofs filled in. All else is sea:
# open water, surf that nobody classed, and the bridge's pier, which the bridge brings itself.
dry = np.isfinite(ground) & (kind != 9) & (ground > 0.0)
body = ndimage.binary_fill_holes(ndimage.binary_closing(np.pad(dry, 8), np.ones((7, 7), bool), iterations=2))[8:-8, 8:-8]
names, count = ndimage.label(body)
sea = names != np.bincount(names.ravel())[1:].argmax() + 1
dry &= ~sea
land, has = laid(ground, dry, ~sea, (1, 3, 9, 27, 81))
if (~sea & ~has).any(): raise SystemExit("land is still open somewhere")

coarse = bed_model()
j, i = np.mgrid[0:H, 0:W]
model = ndimage.map_coordinates(np.where(np.isfinite(coarse), coarse, 0.0), [j * CELL / 4.0, i * CELL / 4.0], order=1, mode="nearest")
knows = ndimage.map_coordinates(np.isfinite(coarse).astype(float), [j * CELL / 4.0, i * CELL / 4.0], order=1, mode="nearest") > 0.99
measured = sea & knows & (model < -0.4)
far = ndimage.distance_transform_edt(~(measured | ~sea)) * CELL
near_j, near_i = ndimage.distance_transform_edt(~(measured | ~sea), return_distances=False, return_indices=True)
start = np.where(measured, model, np.minimum(land, -0.4))[near_j, near_i]
bed = np.where(measured, model, np.maximum(start - 0.15 * far, -22.0))
bed = np.minimum(bed, -0.4)
height = np.where(sea, bed, land)
# Evened over half a metre, and the bed over three: it was read coarsely, and a step in it breaks the swell.
height = np.where(sea, ndimage.gaussian_filter(height, 3.0 / CELL, mode="nearest"), ndimage.gaussian_filter(height, 0.5 / CELL, mode="nearest"))
height = np.where(sea, np.minimum(height, -0.3), height)
np.savez_compressed(os.path.join(WORK, "fine.npz"), height=height.astype("f4"), sea=sea, frame=got["frame"])

# The town's frame: the middle of the map's box, z to the south.
box = json.load(open(os.path.join(MAP, "map.json")))["box"]
lat, lon = (box[0] + box[2]) / 2, (box[1] + box[3]) / 2
s = math.sin(math.radians(lat)); a, e = 6378137.0, 0.00669437999014
north, east = math.radians(a * (1 - e) / (1 - e * s * s) ** 1.5), math.radians(a / math.sqrt(1 - e * s * s)) * math.cos(math.radians(lat))
STEP = 2.0
x0, x1 = math.floor((box[1] - lon) * east / STEP) * STEP, math.ceil((box[3] - lon) * east / STEP) * STEP
z0, z1 = math.floor((lat - box[2]) * north / STEP) * STEP, math.ceil((lat - box[0]) * north / STEP) * STEP
tx, tz = np.meshgrid(np.arange(x0, x1 + 0.1, STEP), np.arange(z0, z1 + 0.1, STEP))
px, pn = (lon + tx / east - LON) * EAST, (lat - tz / north - LAT) * NORTH
out = ndimage.map_coordinates(height, [(pn - N0) / CELL - 0.5, (px - X0) / CELL - 0.5], order=1, mode="nearest")
# Where the bridge's road lies over the ground, on the same grid: paint.py takes its picture and its shadow off the photograph there.
from PIL import Image
over = ndimage.map_coordinates(got["deck"].astype(float), [(pn - N0) / CELL - 0.5, (px - X0) / CELL - 0.5], order=1, mode="constant") > 0.3
Image.fromarray((over * 255).astype("u1")).save(os.path.join(MAP, "deck.png"))
# How high plants stand, a metre a point on the same frame, for tools/landscape/growth.py: the highest return over the ground where the
# survey calls it a plant (classes 3 to 5) or nothing in particular (1), and nothing where it calls it a house, the bridge or water.
grows = np.isin(got["kind"], (1, 3, 4, 5, 2)) & ~sea & ~ndimage.binary_dilation(got["deck"], iterations=int(10 / CELL))
stand = np.where(grows & np.isfinite(got["top"]), np.clip(got["top"] - land, 0, 45), 0)
stand = ndimage.maximum_filter(np.where(stand > 0.6, stand, 0), 2)
hx, hz = np.meshgrid(np.arange(x0, x1 + 0.1, 1.0), np.arange(z0, z1 + 0.1, 1.0))
qx, qn = (lon + hx / east - LON) * EAST, (lat - hz / north - LAT) * NORTH
np.savez_compressed(os.path.join(MAP, "high.npz"), height=ndimage.map_coordinates(stand, [(qn - N0) / CELL - 0.5, (qx - X0) / CELL - 0.5], order=1, mode="constant").astype("f2"), at=np.array([x0, z0]), step=1.0)
np.savez_compressed(os.path.join(MAP, "heights.npz"), height=out.astype("f4"), at=np.array([x0, z0]), step=STEP)
json.dump({"about": "Where the place's frame (grid.py: metres east and north of the fort) lies in the town's, whose middle is that of the map's box, z to the south",
           "town": [lon, lat], "metres": [east, north], "place_in_town": [round((LON - lon) * east, 3), round((lat - LAT) * north, 3)]}, open(os.path.join(MAP, "frame.json"), "w"), indent=1)
print("heights", out.shape, "from", round(float(out.min()), 1), "to", round(float(out.max()), 1), "m; sea", round(float(sea.mean()) * 100), "% of it, bed measured in", round(float(measured.sum() / sea.sum()) * 100), "%")
