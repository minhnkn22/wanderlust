"""How far a place is inside the asphalt of the town that is drawn, and where somebody steps back to who stands in it. The laser and the map of the kerbs differ by a metre here and there: a pole,
a mast or a trunk that was measured keeps its place, unless the drawn asphalt runs over it. Used by street.py and plants.py; WORK/lanes.npz comes from plants.py (`lanes`)."""
import numpy as np
from scipy import ndimage


def edges(file):
    with np.load(file) as d: road, at = d["road"], d["at"]
    far = np.where(road, ndimage.distance_transform_edt(road) - .5, .5 - ndimage.distance_transform_edt(~road))

    def edge(p):
        p = np.asarray(p, float)
        v = ndimage.map_coordinates(far, [np.atleast_1d(p[..., 1] - at[1]), np.atleast_1d(p[..., 0] - at[0])], order=1, mode="nearest")
        return v if p.ndim > 1 else float(v[0])
    return edge


def aside(p, edge, behind=.35, most=3.4):
    """The nearest place that far behind the kerb. Where that is further than `most`, as on an island nobody drew, the place itself."""
    p = np.asarray(p, float)
    if edge(p) <= -behind + .1: return p
    turn = np.arange(0, 2 * np.pi, np.pi / 24)
    for d in np.arange(.1, most, .1):
        ring = p + d * np.c_[np.cos(turn), np.sin(turn)]
        e = edge(ring)
        if e.min() <= -behind: return ring[e.argmin()]
    return p
