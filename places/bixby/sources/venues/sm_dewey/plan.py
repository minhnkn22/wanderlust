"""The bend of Dewey Street, traced over the public aerial photograph (NAIP 2022, 0.6 m, drawn at 0.3 m) in metres:
x to the east and z to the south of 118.45631 W, 34.00969 N. README.md says what is measured and what is not."""
from pathlib import Path

import numpy as np

ORIGIN = (-118.45631, 34.00969)
# The room's own frame: where its zero lies, and its x and z axes. The house stands 32 degrees off the compass.
ZERO, EAST, SOUTH = np.array([2.153, -4.257]), np.array([0.849, -0.528]), np.array([0.528, 0.849])
FLOOR = 13.73  # height of the oak floor over the datum of the survey: 13 cm over the forecourt, 13.60


def to_room(p):
    d = np.asarray(p, float) - ZERO
    return np.stack([d @ EAST, d @ SOUTH], -1)


def to_plan(p):
    p = np.asarray(p, float)
    return ZERO + p[..., :1] * EAST + p[..., 1:2] * SOUTH


# Kerbs, the road always on the left when one follows the points.
KERB_SOUTH = [(-76, 30.8), (-70.5, 26.5), (-66.8, 22.5), (-64, 18), (-62.8, 14.7), (-60.8, 13.0), (-58, 12.9), (-52, 12.4), (-45, 11.2), (-40, 9.6), (-35, 7.2), (-30, 4.5), (-25, 1.7), (-20, -1.0), (-15, -3.6), (-10, -6.0), (-6, -7.8),
              (-3, -8.9), (0, -9.5), (5, -9.8), (10, -9.0), (15, -7.8), (20, -6.0), (25, -3.3), (30, 0.1), (35, 4.1), (40, 8.8), (45, 15.2), (50, 22.8), (55, 30.8), (60, 39.0), (66, 48.6), (71.2, 57.6), (76.5, 66.5)]
BACK_SOUTH = [(-74.6, 33.0), (-69, 28.4), (-65, 24), (-62.2, 19.4), (-60.6, 16.4), (-58, 15.4), (-52, 14.8), (-45, 13.4), (-40, 12.0), (-35, 9.6), (-30, 6.9), (-25, 4.2), (-20, 1.5), (-15, -1.1), (-10, -3.5), (-6, -5.2),
              (-3, -6.2), (0, -6.8), (5, -7.0), (10, -6.3), (15, -5.0), (20, -3.1), (25, -0.4), (30, 3.0), (35, 7.0), (38.8, 11.2), (43, 16.7), (48, 24.2), (53, 32.2), (58, 40.4), (64, 50.0), (69.2, 59.0), (74.5, 68.0)]
KERB_NORTH = [(75.8, -76.0), (70, -72.5), (60, -66.5), (50, -60.5), (40, -54.0), (30, -47.5), (25, -44.0), (22.0, -41.7), (19.0, -38.6), (17.4, -35), (16.2, -31.5), (13.4, -28.2), (9, -26.3), (4, -25.6), (0, -25.4), (-5, -24.9), (-10, -23.8), (-15, -22.0), (-20, -19.6),
              (-25, -16.8), (-30, -13.8), (-35, -11.1), (-40, -8.6), (-45, -6.4), (-50, -5.2), (-55, -4.6), (-60, -4.8), (-65, -5.5), (-70, -6.6), (-75, -7.8)]
BACK_NORTH = [(74.5, -77.8), (70, -75.0), (60, -69.0), (50, -63.0), (40, -56.5), (30, -50.0), (23, -45.6), (17.6, -41.5), (15.2, -36.6), (13.6, -32.6), (11.4, -30.4), (8, -29.3), (4, -28.8), (0, -28.6), (-5, -28.2), (-10, -27.4), (-15, -26.0), (-20, -23.8),
              (-25, -21.0), (-30, -17.8), (-35, -14.8), (-40, -12.1), (-45, -9.7), (-50, -8.1), (-55, -7.4), (-60, -7.6), (-65, -8.3), (-70, -9.6), (-75, -11.2)]
KERB_EAST = [(46.0, -5.4), (43.2, -9.6), (39.6, -15.0), (35.6, -21.4), (31.4, -28.6), (28.4, -33.6), (30.6, -37.6), (35, -41.0), (41, -44.6), (48, -48.8), (56, -53.6), (66, -59.5), (76, -65.8)]
BACK_EAST = [(47.4, -7.6), (45.0, -11.0), (41.4, -16.2), (37.2, -22.8), (33.0, -29.8), (30.6, -33.8), (32.2, -36.6), (36, -39.6), (42, -43.2), (49, -47.3), (57, -52.1), (67, -58.0), (77, -64.3)]
KERB_CROSS_N = [(76, -20.6), (72, -18.5), (66, -14.8), (60, -11.0), (55, -7.6), (50.5, -5.0), (46.0, -5.4)]
BACK_CROSS_N = [(77, -23.1), (73, -21.0), (67, -17.3), (61, -13.5), (56, -10.1), (51, -7.6), (47.4, -7.6)]
KERB_CROSS_S = [(76, -7.5), (68, -3.6), (60, 1.0), (57, 3.0), (54.9, 5.8), (54.8, 9.5), (57, 13.8), (60.6, 19.2), (66.2, 28.4), (71, 35.8), (76, 43.0)]
BACK_CROSS_S = [(77, -5.6), (69, -1.8), (61, 2.7), (58.4, 4.4), (56.9, 6.6), (56.8, 9.0), (58.8, 12.8), (62.3, 18.1), (67.9, 27.3), (72.7, 34.7), (77.7, 41.9)]
# The corner opposite, at the mouth of the street that comes in from the south-west: only its tip lies in the square.
CORNER_WEST = [(-75.5, 14.6), (-75.2, 12.6), (-75.6, 10.6), (-77, 8.7)]
# Raised islands in the junction, and the painted one's tip at the western edge.
ISLAND_LONG = [(20.2, -17.4), (23.6, -17.2), (28.4, -14.2), (33.4, -10.2), (37.4, -6.2), (40.4, -2.6), (38.6, -2.4), (34.2, -5.2), (29.0, -9.4), (24.2, -13.2), (20.6, -15.2)]
ISLAND_CORNER = [(20.6, -21.7), (21.8, -25.2), (24.2, -29.2), (25.8, -28.6), (27.8, -25.0), (27.8, -22.2)]
# Paint: name, points, width, dashes (length, gap) or none.
YELLOW_A = [(-58, -0.2), (-50, -0.9), (-44, -1.9), (-38, -4.0), (-33, -5.6), (-30, -7.0), (-25, -9.9), (-20, -12.8), (-15, -15.2), (-10, -17.2), (-5, -18.5), (0, -19.3), (8, -19.6)]
YELLOW_B = [(-70, 4.2), (-65, 5.4), (-58, 6.0), (-52, 5.6), (-46, 4.3), (-40, 2.4), (-35, 0.0), (-30, -2.6), (-25, -5.2), (-20, -7.9), (-14, -11.0), (-8, -13.6), (-6, -14.4)]
YELLOW_SE = [(49.5, 11.5), (53, 16.8), (57, 23.5), (61.4, 32.0), (66, 38.0), (70, 43.6), (76.5, 53.0)]
YELLOW_NE = [(31, -42.6), (40, -49.4), (50, -56.0), (60, -62.4), (70, -68.4), (76.5, -72.4)]
YELLOW_SW = [(-68.2, 20.4), (-71, 23.4), (-76.5, 27.4)]
YELLOWS = [YELLOW_A, YELLOW_B, YELLOW_SE, YELLOW_NE, YELLOW_SW]
TURN_LANE = [(-7, -14.7), (-3, -15.6), (1, -16.0), (8, -16.1)]
TURN_WEST = [(-58, 2.5), (-52, 2.2), (-46, 1.1)]
# Where the bike lane is painted green because cars cross it: along the kerb, from and to (nearest points on the kerb).
GREEN_SOUTH = [((-57, 12.8), (-52.5, 12.4)), ((-41, 9.9), (-31.5, 5.2)), ((-13.2, -4.5), (-4.4, -8.4))]  # the last ends where the bay begins
GREEN_NORTH = [((-37.8, -9.6), (-45, -6.4))]
DASHED_SOUTH = [((1.5, -9.6), (24, -3.9))]
DASHED_NORTH = [((17, -33), (6.5, -25.9))]
# Kerbs that drop for a driveway.
DROPS_SOUTH = [((-13.4, -4.4), (-3.8, -8.6)), ((-39.6, 9.4), (-32.2, 5.7)), ((46, 16.7), (49.5, 22.0))]
# Concrete and other hard ground in front of the houses.
FORECOURT = [(-13.6, -1.9), (-10, -3.4), (-5.4, -5.4), (-4.38, -5.49), (-0.05, -3.36), (1.61, -0.68), (3.4, 1.2), (2.1, 2.1), (-1.0, 4.8), (-7.7, 9.0), (-11.6, 4.4), (-10.6, 2.0)]
DRIVE_WEST = [(-38.8, 11.4), (-34.6, 9.4), (-30.0, 20.6), (-33.6, 24.6), (-38.2, 21.6)]
PAVING_WEST = [(-34.6, 9.4), (-32.2, 8.0), (-23.6, 14.6), (-24.6, 19.6), (-29.4, 19.0)]
DRIVE_FAR = [(-62, 16), (-55.5, 26.6), (-50.8, 28.4), (-49, 34.6), (-53, 41), (-66, 28)]
DRIVE_EAST = [(53.6, -9.2), (62, -13.9), (59.4, -19.0), (56.6, -18.0)]
# The bed before the house lies half a metre higher than the forecourt: the laser has a step there. That a low wall holds it is inferred.
# It begins where the front of the house is now; behind that the addition stands.
BED_WALL = [(0.07, -3.17), (-0.05, -3.36), (-4.38, -5.49)]
# The drive of the next house up to its walls, on the photograph of 2024.
DRIVE_NEXT = [(-10.6, 2.0), (-7.6, 9.0), (-4.0, 7.0), (-3.0, 12.0), (-10.0, 13.0), (-13.6, 6.5), (-13.2, 3.3)]
CONCRETE = [FORECOURT, DRIVE_NEXT, DRIVE_WEST, DRIVE_FAR, DRIVE_EAST]
# The round reservoir on the slope: middle, radii of the drum on top, of the drum's foot and of the rim, heights over the datum.
TANK = dict(at=(-37.6, -64.0), hub=6.7, hub_top=35.8, inner=31.2, rim=22.6, rim_top=29.6)
# Poles, from the laser: foot, height, direction of the cross-arms, arms (height over the foot, length).
POLES = [
    dict(at=(-38.6, -12.6), tall=20.8, arm=(-0.41, -0.91), arms=((18.6, 2.6), (20.6, 2.4), (16.8, 2.4)), lines=((12.0, 0.0), (11.6, 0.15))),
    dict(at=(11.1, -34.4), tall=19.0, arm=(-0.47, 0.88), arms=((18.6, 2.6), (16.6, 2.4), (15.4, 2.4)), lines=((10.7, 0.0), (11.2, 0.15))),
    dict(at=(31.8, 6.1), tall=18.9, arm=(-0.86, 0.50), arms=((18.6, 2.8), (16.7, 2.4), (15.1, 2.4)), lines=((10.6, 0.0), (9.6, 0.15))),
    dict(at=(60.7, 45.9), tall=17.7, arm=(-0.88, 0.48), arms=((17.2, 2.6), (15.4, 2.4), (13.9, 2.2)), lines=((9.8, 0.0), (9.3, 0.15))),
    dict(at=(30.4, -35.5), tall=13.2, arm=(0.04, 1.0), arms=((12.7, 1.8),), lines=((11.2, 0.0),)),
    dict(at=(60.4, -51.5), tall=14.1, arm=(-0.76, -0.65), arms=((13.7, 1.6),), lines=((7.7, 0.0),)),
]
SPANS = [(0, 1), (1, 2), (2, 3), (1, 4), (4, 5)]
LAMPS = [dict(at=(-67.5, -5.4), tall=9.3, to=(-66.6, -2.6)), dict(at=(45.2, -7.4), tall=8.7, to=(43.4, -4.6)), dict(at=(13.1, -28.9), tall=8.9, to=(11.2, -26.6)), dict(at=(27.3, 0.0), tall=8.7, to=(25.6, -2.2))]

# My own house, read off the laser by hand in the room's frame (heights over its floor): the wing with the room, the main house behind it and what lies
# behind that. The last is NOT in the survey, where the forecourt lies there: an addition west of the wing, as far to the front as the wing and as far west
# as the main house, so that the shared area lies behind the bedroom's door, which the pictures of the room have in its west wall.
HOUSE = dict(at=ZERO.tolist(), yaw=0.55633, parts=[
    dict(box=[-1.93, -0.18, 5.10, 5.70], roof="gable", way=1, eave=2.45, rise=0.90),
    dict(box=[-7.69, 5.65, 5.30, 16.5], roof="gable", way=0, eave=2.50, rise=1.62),
    dict(box=[-7.20, 16.5, -1.60, 19.2], roof="gable", way=1, eave=2.70, rise=0.80),
    dict(box=[-0.50, 16.5, 5.30, 18.5], roof="gable", way=1, eave=2.45, rise=0.75),
    dict(box=[-7.69, -0.18, -1.93, 7.35], roof="gable", way=1, eave=2.45, rise=0.70),
])  # fmt: skip
WALKED = (0, 1, 4)  # the parts one can walk about in
# Openings of the shared area (hall.py): living room, the window beside the host, front door, sink. PANES are only windows, far back.
OPENINGS = dict(living=(4, 2, -4.95, -2.55, 0.95, 2.05), side=(4, 2, -6.95, -5.85, 0.95, 2.05), door=(4, 3, 4.35, 5.25, -0.02, 2.08), sink=(1, 3, 6.75, 8.15, 1.08, 2.05))
PANES = [(1, 3, 11.9, 13.2, 0.95, 2.05), (1, 1, 6.9, 8.1, 0.95, 2.05), (1, 1, 11.6, 12.9, 0.95, 2.05)]
HOUSE_LOOK = dict(holes=[[0, 2, 0.0, 2.09, 0.80, 2.10], *(list(v) for v in OPENINGS.values()), *(list(v) for v in PANES)], no=[[0, 2], [0, 3], [1, 1], [1, 2], [1, 3], [4, 0], [4, 1], [4, 2], [4, 3]], overhang=0.5, step=0.5, seed=5)
# Sun panels on its roof, as the photograph shows them: middle x, z in the room's frame, breadth, depth along the slope.
PANELS = [(-3.9, 8.9, 2.6, 2.4), (-0.6, 8.6, 3.0, 1.6), (3.4, 8.9, 2.6, 2.6)]
# What the survey shows of the other houses round the bend: row in the county's outlines, colours of walls and doors (invented), where cars go in.
HOUSES = {
    23: dict(wall=(0.62, 0.60, 0.55), garages=[[0, 0, 0.5]], doors=[[3, 1, 0.3]], seed=2), 38: dict(wall=(0.50, 0.42, 0.33), garages=[[0, 2, 0.5]], doors=[[1, 2, 0.4]], seed=3),
    8: dict(wall=(0.55, 0.57, 0.55), garages=[[3, 2, 0.5]], seed=4), 39: dict(wall=(0.60, 0.52, 0.42), seed=6), 2: dict(wall=(0.62, 0.60, 0.55), seed=7),
    28: dict(wall=(0.66, 0.58, 0.44), doors=[[1, 2, 0.6]], seed=8), 37: dict(wall=(0.64, 0.63, 0.60), doors=[[5, 3, 0.6]], seed=9), 3: dict(wall=(0.52, 0.40, 0.30), seed=10),
    34: dict(wall=(0.60, 0.55, 0.46), seed=11), 24: dict(wall=(0.58, 0.60, 0.60), seed=12), 48: dict(wall=(0.55, 0.52, 0.45), seed=13), 13: dict(wall=(0.52, 0.55, 0.50), seed=14),
    0: dict(wall=(0.42, 0.42, 0.40), seed=15), 50: dict(wall=(0.66, 0.62, 0.55), seed=16),
}
# Cars that stand there: place, way they look (degrees from east, against the clock), model, paint. That cars stand there is on the photographs, which ones is invented.
CARS = [((-34.9, 15.0), -62, "volvo_s90", "#7d8288"), ((-57.0, 30.0), -50, "wrangler_jk", "#2c3a33"), ((-55.0, 33.5), -50, "volvo_s90", "#1e2226"), ((57.3, -14.2), 120, "wrangler_jk", "#b9b6ac"),
        ((55.6, 27.4), 131, "volvo_s90", "#c9ccce"),
        ((61.6, 37.6), 122, "model_y", "#8f2a26"), ((66.2, 45.2), 122, "defender_110", "#1f2427"), ((64.4, -11.4), 32, "volvo_s90", "#2a3b57"), ((70.8, -15.5), 32, "model_y", "#d9dbda"), ((66.6, -1.4), 212, "wrangler_jk", "#5c6166")]
# Invented, in the room's frame: the bins of a household (x, z, turn, finish, size), and low plants in the beds (kind, size, places).
BINS = [(-10.14, 0.20, 1.62, "bin.black", {}), (-10.12, 1.00, 1.52, "bin.blue", {}), (-10.13, 1.78, 1.60, "bin.green", dict(high=1.0, wide=0.58, deep=0.62))]
BED = [(0.42, -3.6), (6.1, -7.3), (0, -6.9), (-3.2, -6.3), (-4.1, -5.6), (0.0, -3.55)]
BEDS = [
    ("garden", 0.30, [(-0.35, -0.72), (2.85, -0.70), (3.6, -0.78), (4.4, -0.75), (5.55, -0.55)]),
    ("garden", 0.22, [(0.35, -0.75), (1.0, -0.82), (1.65, -0.74), (2.25, -0.85), (-1.1, -0.72)]),
    ("garden", 0.42, [(-8.35, 6.9), (-8.4, 8.0), (-8.3, 9.2), (-8.4, 10.4)]),
]
# The bay at the kerb where the car stands, invented: the photographs show a cycle lane there and nobody parked. Its middle on the kerb in the room's frame,
# metres from the kerb to the middle of the car, and how long it is. Cars on this side go with the points of KERB_SOUTH.
BAY = dict(kerb=(0.75, -5.66), out=1.19, long=6.4)
# The passage from the front door to the pavement, along the addition: in the room's frame, invented. ``landing`` and ``step`` lie before the door.
PASSAGE = dict(fence=-9.61, wall=-7.69, landing=(-9.55, -7.69, 3.95, 5.55, -0.04), step=-0.16, back=5.62, gate=(1.55, 2.50), roof=(2.75, 5.00), ends=-5.20)
CORRIDOR = (-8.60, 1.0)
STREET = (-1.3, -5.0)  # where one stands on the pavement, beside the car


def bay():
    """Where the car stands in the room's frame: (x, z, turn). Its front looks along -z turned by that."""
    line, k = np.array(KERB_SOUTH, float), to_plan(np.array(BAY["kerb"], float))
    a, b = line[:-1], line[1:]
    t = np.clip(((k - a) * (b - a)).sum(1) / ((b - a) ** 2).sum(1), 0, 1)[:, None]
    i = int(np.linalg.norm(a + (b - a) * t - k, axis=1).argmin())
    way = (b[i] - a[i]) / np.linalg.norm(b[i] - a[i])
    at = a[i] + (b[i] - a[i]) * t[i] + np.array([way[1], -way[0]]) * BAY["out"]
    q, ahead = to_room(at), np.array([way @ EAST, way @ SOUTH])
    return float(q[0]), float(q[1]), float(np.arctan2(-ahead[0], -ahead[1]))


def feet(x, z, folder=Path(__file__).resolve().parents[3] / "game/data/story/sm_dewey"):
    """The height of the shipped ground there, over the room's floor."""
    f = np.fromfile(f"{folder}/ground.bin", "<i2")
    n = int(round(len(f) ** 0.5))
    f = f.reshape(n, n) / 1000
    p = (to_plan(np.array([x, z], float)) + 75.0) / 150.0 * n
    i, j = int(p[0]), int(p[1])
    u, v = p - (i, j)
    return float((f[j, i] * (1 - u) + f[j, i + 1] * u) * (1 - v) + (f[j + 1, i] * (1 - u) + f[j + 1, i + 1] * u) * v)
