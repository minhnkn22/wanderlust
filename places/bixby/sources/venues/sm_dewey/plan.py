"""The bend of Dewey Street, traced over the public aerial photograph (NAIP 2022, 0.3 m) in metres:
x to the east and z to the south of 118.45631 W, 34.00969 N. README.md says what is measured and what is not."""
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
KERB_SOUTH = [(-62, 12.9), (-58, 12.9), (-52, 12.4), (-45, 11.2), (-40, 9.6), (-35, 7.2), (-30, 4.5), (-25, 1.7), (-20, -1.0), (-15, -3.6), (-10, -6.0), (-6, -7.8),
              (-3, -8.9), (0, -9.5), (5, -9.8), (10, -9.0), (15, -7.8), (20, -6.0), (25, -3.3), (30, 0.1), (35, 4.1), (40, 8.8), (45, 14.0), (52, 21.5), (60, 30.5), (70, 42.0)]
BACK_SOUTH = [(-62, 15.6), (-58, 15.4), (-52, 14.8), (-45, 13.4), (-40, 12.0), (-35, 9.6), (-30, 6.9), (-25, 4.2), (-20, 1.5), (-15, -1.1), (-10, -3.5), (-6, -5.2),
              (-3, -6.2), (0, -6.8), (5, -7.0), (10, -6.3), (15, -5.0), (20, -3.1), (25, -0.4), (30, 3.0), (35, 7.0), (40, 11.6), (45, 16.8), (52, 24.2), (60, 33.0), (70, 44.5)]
KERB_NORTH = [(28, -46.0), (22.8, -42.3), (19.0, -38.6), (17.4, -35), (16.2, -31.5), (13.4, -28.2), (9, -26.3), (4, -25.6), (0, -25.4), (-5, -24.9), (-10, -23.8), (-15, -22.0), (-20, -19.6),
              (-25, -16.8), (-30, -13.8), (-35, -11.1), (-40, -8.6), (-45, -6.4), (-50, -5.2), (-55, -4.6), (-60, -4.8), (-65, -5.5), (-70, -6.6), (-75, -7.8)]
BACK_NORTH = [(29.5, -49.5), (23, -45.6), (17.6, -41.5), (15.2, -36.6), (13.6, -32.6), (11.4, -30.4), (8, -29.3), (4, -28.8), (0, -28.6), (-5, -28.2), (-10, -27.4), (-15, -26.0), (-20, -23.8),
              (-25, -21.0), (-30, -17.8), (-35, -14.8), (-40, -12.1), (-45, -9.7), (-50, -8.1), (-55, -7.4), (-60, -7.6), (-65, -8.3), (-70, -9.6), (-75, -11.2)]
KERB_EAST = [(46.0, -5.4), (43.2, -9.6), (39.6, -15.0), (35.6, -21.4), (31.4, -28.6), (28.4, -33.6), (30.6, -37.6), (35, -41.0), (41, -44.6), (48, -48.8), (56, -53.6), (66, -59.5)]
BACK_EAST = [(47.4, -7.6), (45.0, -11.0), (41.4, -16.2), (37.2, -22.8), (33.0, -29.8), (30.6, -33.8), (32.2, -36.6), (36, -39.6), (42, -43.2), (49, -47.3), (57, -52.1), (67, -58.0)]
KERB_CROSS_N = [(72, -18.5), (66, -14.8), (60, -11.0), (55, -7.6), (50.5, -5.0), (46.0, -5.4)]
BACK_CROSS_N = [(73, -21.0), (67, -17.3), (61, -13.5), (56, -10.1), (51, -7.6), (47.4, -7.6)]
KERB_CROSS_S = [(75, 14), (68, 7.0), (62.5, 1.0), (57.5, 3.6), (54.2, 6.4), (55.6, 11.0), (60, 17.0), (68, 27.0)]
# Raised islands in the junction, and the painted one's tip at the western edge.
ISLAND_LONG = [(20.2, -17.4), (23.6, -17.2), (28.4, -14.2), (33.4, -10.2), (37.4, -6.2), (40.4, -2.6), (38.6, -2.4), (34.2, -5.2), (29.0, -9.4), (24.2, -13.2), (20.6, -15.2)]
ISLAND_CORNER = [(20.6, -21.7), (21.8, -25.2), (24.2, -29.2), (25.8, -28.6), (27.8, -25.0), (27.8, -22.2)]
# Paint: name, points, width, dashes (length, gap) or none.
YELLOW_A = [(-58, -0.2), (-50, -0.9), (-44, -1.9), (-38, -4.0), (-33, -5.6), (-30, -7.0), (-25, -9.9), (-20, -12.8), (-15, -15.2), (-10, -17.2), (-5, -18.5), (0, -19.3), (8, -19.6)]
YELLOW_B = [(-70, 4.2), (-65, 5.4), (-58, 6.0), (-52, 5.6), (-46, 4.3), (-40, 2.4), (-35, 0.0), (-30, -2.6), (-25, -5.2), (-20, -7.9), (-14, -11.0), (-8, -13.6), (-6, -14.4)]
TURN_LANE = [(-7, -14.7), (-3, -15.6), (1, -16.0), (8, -16.1)]
TURN_WEST = [(-58, 2.5), (-52, 2.2), (-46, 1.1)]
# Where the bike lane is painted green because cars cross it: along the kerb, from and to (nearest points on the kerb).
GREEN_SOUTH = [((-57, 12.8), (-52.5, 12.4)), ((-41, 9.9), (-31.5, 5.2)), ((-13.2, -4.5), (-4.4, -8.4))]
GREEN_NORTH = [((-37.8, -9.6), (-45, -6.4))]
DASHED_SOUTH = [((1.5, -9.6), (24, -3.9))]
DASHED_NORTH = [((17, -33), (6.5, -25.9))]
# Kerbs that drop for a driveway.
DROPS_SOUTH = [((-13.4, -4.4), (-3.8, -8.6)), ((-39.6, 9.4), (-32.2, 5.7)), ((45, 14), (49, 18.3))]
# Concrete and other hard ground in front of the houses.
FORECOURT = [(-13.6, -1.9), (-10, -3.4), (-5.4, -5.4), (-4.4, -3.3), (0.2, -3.4), (3.4, 1.2), (2.1, 2.1), (-1.0, 4.8), (-7.7, 9.0), (-11.6, 4.4), (-10.6, 2.0)]
DRIVE_WEST = [(-38.8, 11.4), (-34.6, 9.4), (-30.0, 20.6), (-33.6, 24.6), (-38.2, 21.6)]
PAVING_WEST = [(-34.6, 9.4), (-32.2, 8.0), (-23.6, 14.6), (-24.6, 19.6), (-29.4, 19.0)]
DRIVE_FAR = [(-62, 16), (-55.5, 26.6), (-50.8, 28.4), (-49, 34.6), (-53, 41), (-66, 28)]
DRIVE_EAST = [(53.6, -9.2), (62, -13.9), (59.4, -19.0), (56.6, -18.0)]
CONCRETE = [FORECOURT, DRIVE_WEST, DRIVE_FAR, DRIVE_EAST]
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
LAMPS = [dict(at=(-67.5, -5.4), tall=9.3, to=(-66.6, -2.6)), dict(at=(45.2, -7.4), tall=8.7, to=(43.4, -4.6))]


def curve(points, step=0.5):
    """A smooth way through traced points, resampled evenly."""
    from scipy.interpolate import PchipInterpolator

    p = np.array(points, float)
    t = np.r_[0, np.cumsum(np.linalg.norm(np.diff(p, axis=0), axis=1))]
    fine = np.linspace(0, t[-1], max(2, int(t[-1] / 0.1)))
    q = np.stack([PchipInterpolator(t, p[:, k])(fine) for k in (0, 1)], -1)
    s = np.r_[0, np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))]
    at = np.linspace(0, s[-1], max(2, int(round(s[-1] / step)) + 1))
    return np.stack([np.interp(at, s, q[:, k]) for k in (0, 1)], -1)


def beside(line, off):
    """The line moved to its left, seen from above with z to the south."""
    t = np.gradient(line, axis=0)
    t /= np.linalg.norm(t, axis=1, keepdims=True)
    return line + np.stack([t[:, 1], -t[:, 0]], -1) * off


def stretch(line, a, b):
    """The part of a line between the points nearest to a and b."""
    i, j = (int(np.linalg.norm(line - np.array(p), axis=1).argmin()) for p in (a, b))
    return line[min(i, j) : max(i, j) + 1]
