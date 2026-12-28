"""The Golden Gate Bridge's sheet of measures for Atum World's tools/streets/suspension.py, and how well it keeps to its sources.

    python3 -I sheet.py            # writes bridge.json from measured.json and the numbers below, and checks it

M measured in the laser points (measure.py, views/laser_*.png), D the District's printed number, I inferred, V invented.
"""
import json, os
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
m = json.load(open(os.path.join(HERE, 'measured.json')))
SPAN = m['frame']['main_span']                                              # M 1280.44; D 1280.16
deck = [[-640.0, 58.5]] + [[float(s), y] for s, y in m['deck'] if s <= 1900]  # M every 40 m; the first from the south end's row
tower = dict(
    top=227.0,                                                              # M; D 227.4 above the water
    stages=[[13.0, 13.8, 7.6], [121.0, 11.4, 7.6], [160.0, 9.6, 5.5], [192.0, 7.6, 3.3]],      # M along and across, from each height
    flare=[8.0, 16.5, 10.1],                                                # D 33 x 54 ft at the base; M that it widens in the lowest metres
    notch=0.8,                                                              # I: the legs' stepped corners, from HAER CA-31-11
    struts=[[110.0, 121.0], [149.0, 160.0], [183.0, 192.0], [214.0, 222.0]],                    # M
    under=[[67.0, 74.3]], braces=[[15.0, 41.0], [41.0, 67.0]])              # M two crossed panels under the road
sheet = dict(
    version=1, name='Golden Gate Bridge',
    # I: the District prints C0 M69 Y100 K6 for print only. This is the paint as it reads in daylight photographs; set beside them in Chrome.
    # A little darker and redder after the lead looked at step 2; the concrete weathered grey as in the photographs, its pours in two tones.
    finishes=dict(steel='#8a3d2e', seam='#6b3024', concrete='#a39b8c', concrete_b='#9d9585', road='#3b3b3d', walk='#8b8985'),
    deck=dict(line=deck, ends=[-640.0, 1900.0],
              edge=14.35, road=9.45, kerb=0.25, slab=0.5, rail=1.25,       # M edge; D 62 ft between kerbs; I kerb, slab, rail
              truss=dict(half=13.72, deep=7.62, low=6.9, panel=7.62, chord=1.0, web=0.55)),    # M half, low; D-like 25 ft deep (I); M panels of half a hanger's step
    cable=dict(apart=27.43, radius=0.46,                                    # D 90 ft, 36 3/8 in; M 27.43
               saddles=[[-343.0, 69.3], [0.0, 229.0], [SPAN, 229.0], [SPAN + 343.0, 69.4]],     # M (upper side less the radius); D side span 343 m
               sags=[10.0, 143.5, 10.0],                                    # M fitted: 0.16 m rms in the main span
               tails=[[-480.0, 25.0], [SPAN + 480.0, 40.0]]),               # M south: it runs down through the arch's span into the housing; I north
    hangers=dict(step=15.24, radius=0.048, pair=0.6),                       # D 50 ft, ropes of 2 11/16 in, four at a place: drawn as two of double breadth
    towers=[dict(s=0.0, foot=13.0, **tower, cells=dict(wide=1.07, high=10.7),      # D cells of 42 in; I plates of 35 ft
                  pier=dict(top=13.0, foot=-12.0, along=19.7, across=40.7,      # M above the water; I below it
                                                       fender=dict(along=47.0, across=90.0, top=6.0, wall=3.0))),       # M but the wall's thickness (I)
            dict(s=SPAN, foot=13.0, **tower, pier=dict(top=13.0, foot=-4.0, along=19.7, across=40.7))],  # I: it stands on the shore's rock
    pylons=[dict(s=[-351.0, -341.5], foot=-2.0, top=76.0, half=17.4, gate=10.5, steps=[[4.5, 1.0], [2.0, 2.0]]),       # M; I the gate's breadth
            dict(s=[-461.0, -451.0], foot=2.0, top=72.8, half=17.4, gate=10.5, steps=[[4.0, 1.0], [1.8, 2.0]]),         # M
            dict(s=[SPAN + 341.5, SPAN + 351.0], foot=40.0, top=76.0, half=17.4, gate=10.5, steps=[[4.5, 1.0], [2.0, 2.0]])],  # I: as its southern twin
    arches=[dict(s=[-451.0, -351.0], spring=34.5, crown=49.5, deep=[5.0, 23.5], panels=13)],             # M from laser_south.png
    bents=[dict(s=-560.0, foot=6.0), dict(s=-600.0, foot=10.0), dict(s=-628.0, foot=26.0),               # I where; M the ground under them
           dict(s=SPAN + 420.0, foot=45.0), dict(s=SPAN + 480.0, foot=45.0), dict(s=SPAN + 540.0, foot=45.0)],  # V: the far end, 2 km off
    # M: concrete to 54.5 m on the east side from s -519 to -465, right under the truss, as both photographs show it; 28.5 m on the west. I: one block
    # M its box; I the steps of its top, the bands of its pours, faint, from the two photographs: plain concrete with no strips or panels
    anchorages=[dict(s=[-520.0, -461.0], foot=4.0, top=54.5, half=17.4, steps=[[7.0, 1.2], [3.0, 2.4]], lifts=3.0)],
    lamps={'step': 45.72, 'high': 8.5, 'from': -617.0},                    # M about 150 ft apart and 7.5 to 9.5 m high; D 128 posts in all
    near=[-640.0, -150.0])
json.dump(sheet, open(os.path.join(HERE, 'bridge.json'), 'w'), indent=1)

# ---- how well it keeps to its sources
def road(s): return np.interp(s, *np.array(deck).T)
def cable(s):
    for (s0, y0), (s1, y1), sag in zip(sheet['cable']['saddles'], sheet['cable']['saddles'][1:], sheet['cable']['sags']):
        if s0 <= s <= s1:
            x = (s - s0) / (s1 - s0)
            return y0 + (y1 - y0) * x - 4 * sag * x * (1 - x)
rows = [
    ('main span', SPAN, 4200 * 0.3048),
    ('side span', 343.0, 1125 * 0.3048),
    ('width between the cables', sheet['cable']['apart'], 90 * 0.3048),
    ('tower above the water (MLLW 0.02 m under NAVD88, I)', tower['top'] - 0.02, 746 * 0.3048),
    ('tower above the roadway', tower['top'] - road(0.0), 500 * 0.3048),
    ('roadway at midspan above MLLW', road(SPAN / 2) - 0.02, 270.9 * 0.3048),
    ('hangers apart', sheet['hangers']['step'], 50 * 0.3048),
    ('cable thick', 2 * sheet['cable']['radius'], 36.375 * 0.0254),
    ('lower chord at midspan above MHHW (1.80 m, I): a clearance of 220 ft is promised', road(SPAN / 2) - 6.9 - 0.5 - 1.80, 220 * 0.3048),
]
for name, mine, theirs in rows: print(f'{name:86s} {mine:9.2f} {theirs:9.2f} {100 * (mine - theirs) / theirs:+6.2f} %')
worst = max(abs((r[1] + r[2]) / 2 - 0.46 - cable(r[0])) for r in m['cable_top'] if r[1] and r[2] and -330 < r[0] < SPAN + 330 and min(abs(r[0]), abs(r[0] - SPAN)) > 25)
print(f'cable against the laser, at most {worst:.2f} m off; road against the laser: the same points, straight between them (0.00 m at the samples)')
