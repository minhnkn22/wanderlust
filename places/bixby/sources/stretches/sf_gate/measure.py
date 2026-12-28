"""The bridge's measures from the laser points, in the frame that frame.py found. Writes measured.json.

    python3 -I measure.py WORK      # WORK holds pts/s*.npz

Heights are NAVD88 metres. s runs along the bridge from the south tower's middle, t across, east positive.
"""
import glob, json, os, sys
import numpy as np

WORK = sys.argv[1]
HERE = os.path.dirname(os.path.abspath(__file__))
F = json.load(open(os.path.join(HERE, 'frame.json')))
LON, LAT = F['origin']; EAST, NORTH = F['metres']; south = F['south_tower']; ax = F['axis']; SPAN = F['main_span']
S, T, Z, K = [], [], [], []
for name in sorted(glob.glob(os.path.join(WORK, 'pts', 's*.npz'))):
    p = np.load(name)
    dx, dy = (p['lon'] - LON) * EAST - south[0], (p['lat'] - LAT) * NORTH - south[1]
    s, t = dx * ax[0] + dy * ax[1], dx * ax[1] - dy * ax[0]
    m = np.abs(t) < 60
    S.append(s[m].astype('f4')); T.append(t[m].astype('f4')); Z.append(p['z'][m].astype('f4')); K.append(p['kind'][m])
s, t, z, k = (np.concatenate(v) for v in (S, T, Z, K))
r = lambda v, n=2: round(float(v), n)
out = {'frame': {'main_span': SPAN, 'bearing': F['bearing']}}

deck = []
for at in range(-560, 1921, 40):
    m = (np.abs(s - at) < 3) & (k == 17) & (np.abs(t) < 8)
    if m.sum() > 50: deck.append([at, r(np.median(z[m]))])
out['deck'] = deck                                    # the roadway's surface along the bridge
m = (np.abs(s - 400) < 20) & (k == 17)
zd = np.median(z[m & (np.abs(t) < 8)])
m = (np.abs(s - 400) < 20) & (np.abs(z - zd) < 1.0)
out['deck_edges'] = [r(np.percentile(t[m], 0.5)), r(np.percentile(t[m], 99.5))]

cable = []
for at in list(range(-340, 1621, 20)):
    row = [at]
    for side in (1, -1):
        m = (np.abs(s - at) < 1.5) & (np.abs(t - side * 13.7) < 1.5)
        row.append(r(np.percentile(z[m], 99.8)) if m.sum() > 20 else None)
    cable.append(row)
out['cable_top'] = cable                              # the cable's upper side, east and west
m = (np.abs(s - SPAN / 2) < 150) & (z > 84) & (z < 100) & (np.abs(np.abs(t) - 13.7) < 3)
out['cable_planes'] = [r(np.median(t[m & (t < 0)])), r(np.median(t[m & (t > 0)]))]

m = (np.abs(np.abs(t) - 13.7) < 1.0) & (z > 95) & (z < 110) & (s > 40) & (s < 300)
h, e = np.histogram(s[m], bins=np.arange(40, 300, 0.5))
peaks = [float(e[i]) for i in range(1, len(h) - 1) if h[i] > h[i - 1] and h[i] >= h[i + 1] and h[i] > 0.3 * h.max()]
out['hangers'] = {'first': peaks[0], 'step': r(np.median(np.diff(peaks))), 'mean_step': r((peaks[-1] - peaks[0]) / (len(peaks) - 1), 3)}

m = (np.abs(s - 400) < 60) & (np.abs(np.abs(t) - 13.7) < 2.5)
h, e = np.histogram(z[m] - zd, bins=np.arange(-12, 0, 0.25))
out['truss_bottom_below_road'] = r(-e[np.argmax(h[:40])])    # the lower chord, from the road's surface at s 400

for name, at in (('south', 0.0), ('north', SPAN)):
    rows = []
    for z0 in range(16, 232, 3):
        m = (np.abs(z - z0) < 1.0) & (np.abs(s - at) < 14) & (t > 6.5) & (t < 24)
        if m.sum() < 40: continue
        rows.append([z0, r(np.percentile(t[m], 2)), r(np.percentile(t[m], 98)), r(np.percentile(s[m] - at, 2)), r(np.percentile(s[m] - at, 98))])
    m = (np.abs(t) < 5) & (np.abs(s - at) < 4)
    h, e = np.histogram(z[m], bins=np.arange(60, 236, 1))
    m = (np.abs(s - at) < 10) & (np.abs(t) < 25) & (z > 215)
    hh, ee = np.histogram(z[m], bins=np.arange(215, 236, 0.5))
    out['tower_' + name] = {'east_leg': rows, 'struts': [int(e[i]) for i in range(len(h)) if h[i] > 300],
                            'top_solid': r(ee[np.where(hh > 0.1 * hh.max())[0][-1]] + 0.5), 'top_any': r(z[m].max())}

south_end = []
for at in range(-700, -300, 4):
    m = (np.abs(s - at) < 2) & (np.abs(t) < 30)
    if m.sum() < 100: continue
    d = m & (k == 17)
    south_end.append([at, r(np.percentile(z[m], 99.9)), r(np.median(z[d])) if d.sum() > 20 else None, r(np.percentile(z[m], 0.5))])
out['south_end'] = south_end                          # highest, road, lowest per 4 m: pylons, arch, viaduct
arch = []
for at in range(-456, -344, 4):
    m = (np.abs(s - at) < 1.0) & (np.abs(t) < 20) & (z > 22) & (z < 58)
    if m.sum() > 30: arch.append([at, r(np.percentile(z[m], 99.5))])
out['arch_top'] = arch
pier = []
for z0 in (1, 3, 6, 10, 13):
    m = (np.abs(z - z0) < 0.5) & (np.abs(s) < 40) & (np.abs(t) < 50)
    pier.append([z0] + [r(v) for v in np.percentile(s[m], [1, 99])] + [r(v) for v in np.percentile(t[m], [1, 99])])
out['pier_south'] = pier

from PIL import Image
def picture(name, u, v, m, u0, u1, v0, v1, px):
    w, h = int((u1 - u0) / px), int((v1 - v0) / px)
    img, _, _ = np.histogram2d(v[m], u[m], bins=[h, w], range=[[v0, v1], [u0, u1]])
    img = np.clip(np.log1p(img) / np.log1p(np.percentile(img[img > 0], 95)), 0, 1)
    os.makedirs(os.path.join(HERE, 'views'), exist_ok=True)
    Image.fromarray((255 - img[::-1] * 255).astype('u1')).save(os.path.join(HERE, 'views', name), optimize=True)
near = np.abs(t) < 20
picture('laser_side.png', s, z, near, -700, 1700, -10, 240, 1.0)
picture('laser_south.png', s, z, near, -480, 60, -10, 240, 0.3)
picture('laser_tower.png', t, z, np.abs(s - SPAN) < 9, -30, 30, -10, 240, 0.25)
json.dump(out, open(os.path.join(HERE, 'measured.json'), 'w'), indent=None, separators=(',', ':'))
for key in ('frame', 'deck_edges', 'cable_planes', 'hangers', 'truss_bottom_below_road', 'pier_south', 'arch_top'): print(key, out[key])
for n in ('south', 'north'): print(n, out['tower_' + n]['struts'], out['tower_' + n]['top_solid'], out['tower_' + n]['top_any']); 
for row in out['tower_south']['east_leg']: print(row)
print([c for c in cable if c[0] in (-340, 0, 20, 640, 1280, 1620)], [d for d in deck if d[0] in (0, 640, 1280)])
