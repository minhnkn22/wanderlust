"""The bridge's own frame from the laser strip, and the south shore on a grid in it.

Reads the slices that `fetch.sh` cut from CA_SanFrancisco_1_B23 (lon, lat, z NAVD88, kind) and writes
`frame.json` (where the south tower stands, which way the bridge runs) and, in the work folder,
`shore.npz`: per metre the ground, the highest return and the class, s along the bridge from the south
tower's middle (north positive), t across (east positive).

    python3 -I frame.py WORK        # WORK holds pts/s*.npz
"""
import glob, json, math, os, sys
import numpy as np

WORK = sys.argv[1]
HERE = os.path.dirname(os.path.abspath(__file__))
LAT, LON = 37.8200, -122.4785
a, e = 6378137.0, 0.00669437999014
q = math.sin(math.radians(LAT))
EAST = math.radians(a / math.sqrt(1 - e * q * q)) * math.cos(math.radians(LAT))
NORTH = math.radians(a * (1 - e) / (1 - e * q * q) ** 1.5)


def slices():
    for name in sorted(glob.glob(os.path.join(WORK, 'pts', 's*.npz'))):
        p = np.load(name)
        yield (p['lon'] - LON) * EAST, (p['lat'] - LAT) * NORTH, p['z'], p['kind']


# The legs between the second and the third strut above the road stand alone, 166 to 178 m up (lower down the south
# tower carried a painters' housing on its south face when the laser flew).
legs = []
for x, y, z, k in slices():
    m = (z > 166) & (z < 178)
    legs.append(np.stack([x[m], y[m]], 1))
legs = np.concatenate(legs)
towers = [np.array([50.0, -675.0]), np.array([-73.0, 598.0])]      # a first guess, read from the points' plan
for turn in range(3):
    ax = (towers[1] - towers[0]) / np.hypot(*(towers[1] - towers[0]))
    found = []
    for c in towers:
        d = legs - c
        s, t = d @ ax, d[:, 0] * ax[1] - d[:, 1] * ax[0]
        m = (np.abs(s) < 16) & (np.abs(t) < 30)
        # A leg's faces stand as two sharp heaps of returns; between these struts they are 9.6 m apart along the
        # bridge and the outer faces 33.0 m apart across. The middle is where a pair of that width fits best,
        # which a ladder, a lift or a housing on one side does not move.
        def mid(v, width):
            h, e = np.histogram(v, bins=np.arange(-30, 30.01, 0.1))
            h = np.convolve(h, np.ones(5), 'same')
            half = int(round(width / 2 / 0.1))
            score = [h[i - half] + h[i + half] for i in range(half, len(h) - half)]
            return e[half + int(np.argmax(score))] + 0.05
        ds, dt = mid(s[m], 9.6), mid(t[m], 33.0)
        found.append(c + ds * ax + dt * np.array([ax[1], -ax[0]]))
    towers = found
south, north = towers
span = float(np.hypot(*(north - south)))
ax = (north - south) / span
frame = {'origin': [LON, LAT], 'metres': [EAST, NORTH], 'south_tower': [float(v) for v in south], 'axis': [float(v) for v in ax],
         'main_span': round(span, 2), 'bearing': round(math.degrees(math.atan2(ax[0], ax[1])), 3),
         'south_tower_lonlat': [LON + south[0] / EAST, LAT + south[1] / NORTH]}
json.dump(frame, open(os.path.join(HERE, 'frame.json'), 'w'), indent=1)
print(frame)

S0, S1, T0, T1 = -900, -150, -330, 330
ground = np.full((S1 - S0, T1 - T0), np.nan, 'f4'); top = np.full_like(ground, np.nan); kind = np.zeros(ground.shape, 'u1')
for x, y, z, k in slices():
    dx, dy = x - south[0], y - south[1]
    s = dx * ax[0] + dy * ax[1]; t = dx * ax[1] - dy * ax[0]
    m = (s >= S0) & (s < S1) & (t >= T0) & (t < T1)
    i, j, z, k = (s[m] - S0).astype(int), (t[m] - T0).astype(int), z[m].astype('f4'), k[m]
    flat = i * ground.shape[1] + j
    order = np.argsort(z); flat, z, k = flat[order], z[order], k[order]
    g = (k == 2) | (k == 9)
    first = np.unique(flat[g], return_index=True)
    cur = ground.ravel()[first[0]]; new = z[g][first[1]]
    ground.ravel()[first[0]] = np.where(np.isnan(cur), new, np.minimum(cur, new))
    last = np.unique(flat[::-1], return_index=True)
    cur = top.ravel()[last[0]]; new = z[::-1][last[1]]
    better = np.isnan(cur) | (new > cur)
    top.ravel()[last[0][better]] = new[better]; kind.ravel()[last[0][better]] = k[::-1][last[1]][better]
np.savez_compressed(os.path.join(WORK, 'shore.npz'), ground=ground, top=top, kind=kind, s0=S0, t0=T0)
print('shore', ground.shape, int(np.isfinite(top).sum()))
