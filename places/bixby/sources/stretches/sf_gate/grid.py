"""The ground of the place from the laser points, on a grid of half a metre: python3 -I grid.py WORK FILE.npz ...

The place's own frame: metres east (x) and north (n) of 37.8105 N, -122.4770 E, where the fort stands; heights NAVD88.
Each file of points (lon, lat, z, kind) is laid into WORK/place.npz and may then be deleted: `ground` the lowest
ground or water return of a cell, `top` the highest return that is not the bridge's deck or its steel above 30 m,
`kind` the class of that highest return, `deck` where the bridge's road lies over it.
"""
import json, math, os, sys
import numpy as np

WORK = sys.argv[1]
LAT, LON = 37.8105, -122.4770
a, e = 6378137.0, 0.00669437999014
q = math.sin(math.radians(LAT))
EAST = math.radians(a / math.sqrt(1 - e * q * q)) * math.cos(math.radians(LAT))
NORTH = math.radians(a * (1 - e) / (1 - e * q * q) ** 1.5)
X0, X1, N0, N1, CELL = -380.0, 780.0, -520.0, 300.0, 0.5
W, H = int((X1 - X0) / CELL), int((N1 - N0) / CELL)
path = os.path.join(WORK, 'place.npz')
if os.path.exists(path):
    g = np.load(path); ground, top, kind, deck, done = g['ground'].copy(), g['top'].copy(), g['kind'].copy(), g['deck'].copy(), list(g['done'])
else:
    ground = np.full((H, W), np.nan, 'f4'); top = np.full((H, W), np.nan, 'f4'); kind = np.zeros((H, W), 'u1'); deck = np.zeros((H, W), bool); done = []
for name in sys.argv[2:]:
    if os.path.basename(name) in done: continue
    p = np.load(name)
    x, n, z, k = (p['lon'] - LON) * EAST, (p['lat'] - LAT) * NORTH, p['z'].astype('f4'), p['kind']
    m = (x >= X0) & (x < X1) & (n >= N0) & (n < N1)
    x, n, z, k = x[m], n[m], z[m], k[m]
    flat = ((n - N0) / CELL).astype(int) * W + ((x - X0) / CELL).astype(int)
    deck.ravel()[np.unique(flat[k == 17])] = True
    order = np.argsort(z); flat, z, k = flat[order], z[order], k[order]
    low = (k == 2) | (k == 9)
    cell, first = np.unique(flat[low], return_index=True)
    was = ground.ravel()[cell]; new = z[low][first]
    ground.ravel()[cell] = np.where(np.isnan(was), new, np.minimum(was, new))
    # The bridge hides what lies under it from above: its deck, and its steel, which nobody classed.
    under = (k != 17) & ~((k == 1) & (z > 30.0) & deck.ravel()[flat])
    f2, z2, k2 = flat[under][::-1], z[under][::-1], k[under][::-1]
    cell, first = np.unique(f2, return_index=True)
    was = top.ravel()[cell]; new = z2[first]
    better = np.isnan(was) | (new > was)
    top.ravel()[cell[better]] = new[better]; kind.ravel()[cell[better]] = k2[first][better]
    done.append(os.path.basename(name))
    print(name, int(m.sum()), 'points')
np.savez_compressed(path, ground=ground, top=top, kind=kind, deck=deck, done=np.array(done), frame=np.array([LON, LAT, EAST, NORTH, X0, N0, CELL]))
print('cells with ground', int(np.isfinite(ground).sum()), 'with anything', int(np.isfinite(top).sum()), 'of', W * H)
